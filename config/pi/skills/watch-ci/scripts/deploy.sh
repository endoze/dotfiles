#!/usr/bin/env bash
# Watch one deploy: a GitHub Actions run, then optionally its Kubernetes
# rollouts.
#
# Finds the run by id, or by workflow plus commit, waiting for the run on
# that commit that does work (a workflow_run trigger starts only after the
# upstream workflow ends).
# Prints a line per job change, then a verdict. A failed run ends with each
# failed job's failed steps and the tail of the failed logs.

set -euo pipefail

INTERVAL=30
TIMEOUT=3600
WAIT_TIMEOUT=3600
ROLLOUT_TIMEOUT=300
LOG_LINES=40
RUN=""
WORKFLOW=""
SHA=""
PR=""
BRANCH=""
JOB=""
CONTEXT=""
ROLLOUTS=()

die() {
  printf 'error: %s\n' "$1" >&2
  exit 2
}

usage() {
  cat >&2 <<'USAGE'
usage: deploy.sh [-R OWNER/REPO] TARGET [--job NAME]
                 [--rollout NAMESPACE/DEPLOYMENT]...
                 [--context KUBE_CONTEXT] [--interval SECONDS]
                 [--wait-timeout SECONDS] [--timeout SECONDS]
                 [--rollout-timeout SECONDS] [--log-lines N]

TARGET is one of:
  --run ID|URL
  --workflow FILE|NAME --pr N           the run on the PR's merge commit
  --workflow FILE|NAME --sha SHA        the run on that commit
  --workflow FILE|NAME --branch BRANCH  the run on the branch's head

  With --workflow, the run is the one on the commit that does work: a run
  whose every job is gated off (one a pull request's CI triggered, say) is
  ignored.

  --job              with --workflow, the job that deploys, as GitHub names
                     it ("deploy / deploy" for a reusable workflow); a run
                     where it did not run is ignored, and a failed push
                     run on the commit then ends the watch red
  --rollout          after a green run, wait on `kubectl rollout status`
                     for this deployment; repeatable
  --context          kubectl context for --rollout
  --interval         seconds between polls (default 30)
  --wait-timeout     seconds to wait for the run to appear (default 3600)
  --timeout          seconds to wait for the run to finish, counted from
                     when it is found (default 3600)
  --rollout-timeout  seconds per rollout (default 300)
  --log-lines        failed-log lines to print on red (default 40)

exit: 0 green, 1 red, 2 usage or bad target, 3 timed out
USAGE
  exit 2
}

need_value() {
  [ $# -ge 2 ] || usage
}

while [ $# -gt 0 ]; do
  case "$1" in
    -R | --repo)
      need_value "$@"
      export GH_REPO="$2"
      ;;
    --run)
      need_value "$@"
      RUN="$2"
      ;;
    --workflow)
      need_value "$@"
      WORKFLOW="$2"
      ;;
    --sha)
      need_value "$@"
      SHA="$2"
      ;;
    --pr)
      need_value "$@"
      PR="$2"
      ;;
    --branch)
      need_value "$@"
      BRANCH="$2"
      ;;
    --job)
      need_value "$@"
      JOB="$2"
      ;;
    --rollout)
      need_value "$@"
      ROLLOUTS+=("$2")
      ;;
    --context)
      need_value "$@"
      CONTEXT="$2"
      ;;
    --interval)
      need_value "$@"
      INTERVAL="$2"
      ;;
    --timeout)
      need_value "$@"
      TIMEOUT="$2"
      ;;
    --wait-timeout)
      need_value "$@"
      WAIT_TIMEOUT="$2"
      ;;
    --rollout-timeout)
      need_value "$@"
      ROLLOUT_TIMEOUT="$2"
      ;;
    --log-lines)
      need_value "$@"
      LOG_LINES="$2"
      ;;
    -h | --help) usage ;;
    *) die "unknown argument: $1" ;;
  esac
  shift 2
done

for n in "$INTERVAL" "$TIMEOUT" "$WAIT_TIMEOUT" "$ROLLOUT_TIMEOUT" "$LOG_LINES"; do
  [[ "$n" =~ ^[0-9]+$ ]] || die "durations and counts must be whole numbers"
done
for r in ${ROLLOUTS[@]+"${ROLLOUTS[@]}"}; do
  [[ "$r" =~ ^[^/]+/[^/]+$ ]] || die "--rollout must be NAMESPACE/DEPLOYMENT: $r"
done

targets=0
[ -n "$RUN" ] && targets=$((targets + 1))
[ -n "$SHA" ] && targets=$((targets + 1))
[ -n "$PR" ] && targets=$((targets + 1))
[ -n "$BRANCH" ] && targets=$((targets + 1))
[ "$targets" = 1 ] || die "give exactly one of --run, --sha, --pr, --branch"
if [ -n "$RUN" ]; then
  [ -z "$WORKFLOW" ] || die "--run takes no --workflow"
  [ -z "$JOB" ] || die "--run takes no --job"
else
  [ -n "$WORKFLOW" ] || die "--sha, --pr and --branch need --workflow"
fi

command -v gh >/dev/null 2>&1 || die "gh not on PATH"
command -v jq >/dev/null 2>&1 || die "jq not on PATH"
if [ ${#ROLLOUTS[@]} -gt 0 ]; then
  command -v kubectl >/dev/null 2>&1 || die "kubectl not on PATH"
fi

if [ -n "$RUN" ]; then
  RUN=$(sed -E 's|.*/runs/([0-9]+).*|\1|' <<<"$RUN")
  [[ "$RUN" =~ ^[0-9]+$ ]] || die "not a run id or run URL: $RUN"
  gh run view "$RUN" --json status >/dev/null || die "no such run: $RUN"
elif ! gh run list --workflow "$WORKFLOW" -L 1 --json databaseId >/dev/null; then
  die "no such workflow: $WORKFLOW"
fi
if [ -n "$PR" ]; then
  merged=$(gh pr view "$PR" --json state,mergeCommit -q '[.state, .mergeCommit.oid // ""] | @tsv') \
    || die "no such PR: $PR"
  [ "${merged%%$'\t'*}" = MERGED ] || die "PR $PR is not merged"
  SHA=${merged#*$'\t'}
fi
if [ -n "$BRANCH" ]; then
  SHA=$(gh api "repos/{owner}/{repo}/commits/$BRANCH" --jq .sha 2>/dev/null) \
    || die "no such branch: $BRANCH"
elif [ -n "$SHA" ]; then
  full=$(gh api "repos/{owner}/{repo}/commits/$SHA" --jq .sha 2>/dev/null) \
    || die "no such commit: $SHA"
  SHA=$full
fi

start=$(date +%s)
out_of_time() {
  [ $(($(date +%s) - start + INTERVAL)) -ge "$1" ]
}

# A run did work once a step other than runner setup and teardown started
# or finished unskipped, in job $job when one is named. A run whose every
# job was gated off still reports success, and a pull request's CI can
# trigger one on the same commit as the real deploy.
DID_WORK='[.jobs[] | select($job == "" or .name == $job) | .steps[]?
  | select(.name != "Set up job" and .name != "Complete job" and (.name | startswith("Post ") | not))
  | select(.status == "in_progress" or (.status == "completed" and .conclusion != "skipped" and .conclusion != ""))]
  | length > 0'

# Ids of WORKFLOW runs triggered by workflow_run: for each push run on SHA
# that finished, the earliest one created within TRIGGER_WINDOW seconds
# after it. GitHub stamps a workflow_run run with the default branch's head
# commit, not the commit that triggered it, so a deploy from any other
# branch never matches SHA directly.
TRIGGER_WINDOW=120
triggered_ids() {
  local finished
  finished=$(gh run list --commit "$SHA" -L 50 --json event,status,updatedAt 2>/dev/null |
    jq -c '[.[] | select(.event == "push" and .status == "completed") | .updatedAt | fromdateiso8601]') ||
    return 0
  [ "$finished" != "[]" ] || return 0
  gh run list --workflow "$WORKFLOW" --event workflow_run -L 20 --json databaseId,createdAt 2>/dev/null |
    jq -r --argjson finished "$finished" --argjson window "$TRIGGER_WINDOW" '
      [.[] | {id: .databaseId, c: (.createdAt | fromdateiso8601)}] as $runs
      | $finished[] as $f
      | [$runs[] | select(.c - $f >= 0 and .c - $f <= $window)]
      | (min_by(.c) // empty) | .id' || true
}

# Prints one line per push run on SHA that failed, was cancelled, or timed
# out: the upstream CI a workflow_run deploy waits on.
ci_failures() {
  gh run list --commit "$SHA" -L 50 --json event,status,conclusion,workflowName,url 2>/dev/null |
    jq -r '.[] | select(.event == "push" and .status == "completed")
      | select(.conclusion == "failure" or .conclusion == "cancelled" or .conclusion == "timed_out")
      | "  \(.workflowName) \(.conclusion)  \(.url)"'
}

if [ -z "$RUN" ]; then
  echo "waiting for a $WORKFLOW run on ${SHA:0:7}"
  ignored=$'\n'
  gated=0
  while :; do
    ids=$(
      {
        gh run list --workflow "$WORKFLOW" --commit "$SHA" -L 20 --json databaseId,event \
          -q '.[] | select(.event != "workflow_run") | .databaseId' 2>/dev/null || true
        triggered_ids
      } | awk 'NF && !seen[$0]++'
    )
    for id in $ids; do
      grep -qxF -- "$id" <<<"$ignored" && continue
      view=$(gh run view "$id" --json status,conclusion,jobs 2>/dev/null) || continue
      if jq -e --arg job "$JOB" "$DID_WORK" <<<"$view" >/dev/null; then
        RUN=$id
        break 2
      fi
      [ "$(jq -r .status <<<"$view")" = completed ] || continue
      case "$(jq -r .conclusion <<<"$view")" in
        success | skipped)
          if [ -n "$JOB" ]; then
            echo "ignoring run $id: job $JOB did not run"
          else
            echo "ignoring run $id: every job was gated off"
          fi
          ignored+="$id"$'\n'
          gated=1
          ;;
        *)
          RUN=$id
          break 2
          ;;
      esac
    done
    if [ "$gated" = 1 ]; then
      failed=$(ci_failures) || failed=""
      if [ -n "$failed" ]; then
        echo '---'
        echo "red: CI failed on ${SHA:0:7}, not deployed"
        echo "$failed"
        exit 1
      fi
    fi
    if out_of_time "$WAIT_TIMEOUT"; then
      echo '---'
      echo "no $WORKFLOW run did work on ${SHA:0:7} after ${WAIT_TIMEOUT}s"
      exit 3
    fi
    sleep "$INTERVAL"
  done
fi
start=$(date +%s)

seen=""
info=""
while :; do
  if info=$(gh run view "$RUN" --json status,conclusion,url,workflowName,event,headSha,jobs 2>/dev/null); then
    if [ -z "$seen" ]; then
      jq -r '"run \(.workflowName) (\(.event)) \(.headSha[0:7]) \(.url)"' <<<"$info"
      seen=$'\n'
    fi
    jobs=$(jq -r '.jobs[] | "job \(.name) \(if .status == "completed" then .conclusion else .status end)"' <<<"$info")
    while IFS= read -r line; do
      [ -n "$line" ] || continue
      grep -qxF -- "$line" <<<"$seen" && continue
      echo "$line"
      seen+="$line"$'\n'
    done <<<"$jobs"
    [ "$(jq -r .status <<<"$info")" = completed ] && break
  fi
  if out_of_time "$TIMEOUT"; then
    echo '---'
    echo "run $RUN still running after ${TIMEOUT}s"
    exit 3
  fi
  sleep "$INTERVAL"
done

echo '---'
conclusion=$(jq -r .conclusion <<<"$info")
head_sha=${SHA:0:7}
[ -n "$head_sha" ] || head_sha=$(jq -r '.headSha[0:7]' <<<"$info")
url=$(jq -r .url <<<"$info")
if [ "$conclusion" != success ]; then
  echo "red: run $conclusion  $url"
  jq -r '.jobs[]
    | select(.conclusion as $c | ["failure", "cancelled", "timed_out", "action_required"] | index($c))
    | "  failed  \(.name)  steps: \([.steps[] | select(.conclusion == "failure") | .name] | join(", ") | if . == "" then "-" else . end)  \(.url)"' <<<"$info"
  if [ "$LOG_LINES" -gt 0 ] && [ "$conclusion" = failure ]; then
    echo "failed log tail:"
    gh run view "$RUN" --log-failed 2>/dev/null | tail -n "$LOG_LINES" | cut -c1-400
  fi
  exit 1
fi
echo "run green  $url"

KUBE=(kubectl)
[ -n "$CONTEXT" ] && KUBE+=(--context "$CONTEXT")
rc=0
for r in ${ROLLOUTS[@]+"${ROLLOUTS[@]}"}; do
  ns=${r%%/*}
  name=${r#*/}
  if "${KUBE[@]}" -n "$ns" rollout status "deploy/$name" --timeout="${ROLLOUT_TIMEOUT}s" >/dev/null 2>&1; then
    images=$("${KUBE[@]}" -n "$ns" get deploy "$name" \
      -o jsonpath='{range .spec.template.spec.containers[*]}{.image}{" "}{end}' 2>/dev/null || true)
    match=""
    [[ "$images" == *"$head_sha"* ]] && match="  (image matches $head_sha)"
    echo "rollout $r green  ${images% }$match"
  else
    echo "rollout $r red  (kubectl -n $ns rollout status deploy/$name)"
    rc=1
  fi
done
exit "$rc"
