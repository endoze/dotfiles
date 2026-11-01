#!/usr/bin/env bash
# Checks checks.sh and deploy.sh against stub gh and kubectl. Prints one line
# per check and exits non-zero if any check fails.
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export PATH="$here/../tests/bin:$PATH"
fails=0

check() {
  local name=$1 pattern=$2 text=$3
  if grep -qE -- "$pattern" <<<"$text"; then
    printf 'ok    %s\n' "$name"
  else
    printf 'FAIL  %s\n      wanted /%s/\n%s\n' "$name" "$pattern" "$(sed 's/^/      | /' <<<"$text")"
    fails=$((fails + 1))
  fi
}

refute() {
  local name=$1 pattern=$2 text=$3
  if grep -qE -- "$pattern" <<<"$text"; then
    printf 'FAIL  %s\n      unwanted /%s/\n' "$name" "$pattern"
    fails=$((fails + 1))
  else
    printf 'ok    %s\n' "$name"
  fi
}

fresh() {
  export STUB="$tmp/$1"
  mkdir -p "$STUB"
}

fx() {
  printf '%s\n' "$3" >"$STUB/$1.$2"
}

check_json() {
  local out="[" sep=""
  for spec in "$@"; do
    out+="$sep{\"name\":\"${spec%%=*}\",\"bucket\":\"${spec#*=}\",\"link\":\"https://ci/${spec%%=*}\"}"
    sep=","
  done
  echo "$out]"
}

run() {
  rc=0
  out=$("$@" 2>&1) || rc=$?
}

checks() { run "$here/checks.sh" --interval 0 "$@"; }
deploy() { run "$here/deploy.sh" --interval 0 "$@"; }

# checks.sh

fresh unknown-pr
touch "$STUB/missing-9"
checks 9
check 'unknown PR exits 2' '^2$' "$rc"

fresh green
fx head-1 1 abc1234
fx checks-1 1 "$(check_json build=pending test=pass)"
fx checks-1 2 "$(check_json build=pass test=pass)"
checks 1
check 'green exits 0' '^0$' "$rc"
check 'green prints the change' '^app#1 abc1234 pending 1 pass, 1 pending$' "$out"
check 'green verdict' '^app#1 green$' "$out"

fresh ignore
fx head-1 1 abc1234
fx checks-1 1 "$(check_json test=pass 'SonarCloud Code Analysis=pending')"
checks 1
check 'sonar ignored by default' '^app#1 green$' "$out"
checks 1 --ignore '' --timeout 0
check '--ignore empty watches sonar' '^3$' "$rc"

fresh no-checks
fx head-1 1 abc1234
fx checks-1 1 "ERR:no checks reported on the 'feat' branch"
fx checks-1 2 "$(check_json test=pass)"
checks 1
check 'no checks yet is pending' 'app#1 abc1234 pending no checks yet' "$out"
check 'no checks yet then green' '^0$' "$rc"

fresh stack
fx head-1 1 aaa1111
fx head-2 1 bbb2222
fx checks-1 1 "$(check_json test=pass)"
fx checks-2 1 "$(check_json test=fail lint=pass)"
checks 1 2
check 'any red exits 1' '^1$' "$rc"
check 'stack reports each PR' '^app#1 green$' "$out"
check 'red PR named' '^app#2 red$' "$out"
check 'failed check with link' '^  failed  test  https://ci/test$' "$out"

fresh fail-fast
fx head-1 1 abc1234
fx checks-1 1 "$(check_json test=fail slow=pending)"
checks 1 --fail-fast
check 'fail-fast exits 1 at once' '^1$' "$rc"
check 'fail-fast verdict red' '^app#1 red$' "$out"
checks 1 --timeout 0
check 'without fail-fast a pending check keeps it waiting' 'app#1 red' "$out"
check 'red outranks timeout' '^1$' "$rc"

fresh timeout
fx head-1 1 abc1234
fx checks-1 1 "$(check_json test=pending)"
checks 1 --timeout 0
check 'pending at timeout exits 3' '^3$' "$rc"
check 'timeout says so' '^timed out after 0s$' "$out"

fresh new-push
fx head-1 1 aaa1111
fx head-1 2 bbb2222
fx checks-1 1 "$(check_json test=pass)"
checks 1
check 'new push prints the new head' '^app#1 bbb2222 green 1 pass$' "$out"
check 'settles after the new head repeats' '^0$' "$rc"

fresh cancel
fx head-1 1 abc1234
fx checks-1 1 "$(check_json test=cancel)"
checks 1
check 'cancelled check is red' '^app#1 red$' "$out"

fresh stderr-noise
echo 'A new release of gh is available' >"$STUB/stderr"
fx head-1 1 abc1234
fx checks-1 1 "$(check_json test=pass)"
checks 1
check 'stderr on a good call is not parsed' '^0$' "$rc"

fresh bad-ignore
checks 1 --ignore '('
check 'invalid --ignore regex exits 2' '^2$' "$rc"
check 'invalid --ignore regex says so' 'not a valid regex' "$out"

fresh only-ignored
fx head-1 1 abc1234
fx checks-1 1 "$(check_json 'SonarCloud Code Analysis=pass')"
checks 1
check 'only ignored checks exits 2' '^2$' "$rc"
check 'only ignored checks says so' '^app#1 no checks to watch' "$out"

fresh push-after-settle
fx head-1 1 aaa1111
fx head-1 3 ccc3333
fx checks-1 1 "$(check_json test=pass)"
fx checks-1 3 "$(check_json test=fail)"
fx head-2 1 bbb2222
fx checks-2 1 "$(check_json test=pending)"
fx checks-2 4 "$(check_json test=pass)"
checks 1 2
check 'push to a settled PR is followed' '^app#1 ccc3333 red 1 fail$' "$out"
check 'its new verdict wins' '^app#1 red$' "$out"
check 'push after settle exits 1' '^1$' "$rc"

# deploy.sh

fresh deploy-args
deploy --run 5 --sha abc
check 'two targets exit 2' '^2$' "$rc"
deploy --sha abc
check 'sha without workflow exits 2' '^2$' "$rc"
deploy --run 5 --rollout nope
check 'bad rollout exits 2' '^2$' "$rc"

fresh not-merged
fx merge-7 1 "OPEN	"
deploy --workflow deploy.yml --pr 7
check 'unmerged PR exits 2' '^2$' "$rc"
check 'unmerged PR says so' 'PR 7 is not merged' "$out"

run_json() {
  local status=$1 conclusion=$2 jobs=$3
  echo "{\"status\":\"$status\",\"conclusion\":\"$conclusion\",\"url\":\"https://run/42\",\"workflowName\":\"Deploy\",\"event\":\"push\",\"headSha\":\"abc1234def\",\"jobs\":[$jobs]}"
}
job() {
  echo "{\"name\":\"$1\",\"status\":\"$2\",\"conclusion\":\"$3\",\"url\":\"https://job/$1\",\"steps\":[{\"name\":\"helm upgrade\",\"status\":\"$2\",\"conclusion\":\"$3\"}]}"
}
gated_job() {
  echo "{\"name\":\"$1\",\"status\":\"completed\",\"conclusion\":\"success\",\"url\":\"https://job/$1\",\"steps\":[{\"name\":\"Set up job\",\"status\":\"completed\",\"conclusion\":\"success\"},{\"name\":\"Notify\",\"status\":\"completed\",\"conclusion\":\"skipped\"},{\"name\":\"Complete job\",\"status\":\"completed\",\"conclusion\":\"success\"}]}"
}

fresh deploy-green
fx merge-7 1 "MERGED	abc1234def"
fx runlist 1 ""
fx runlist 2 42
fx run-42 1 "$(run_json in_progress '' "$(job build in_progress '')")"
fx run-42 2 "$(run_json in_progress '' "$(job build in_progress '')")"
fx run-42 3 "$(run_json completed success "$(job build completed success),$(job deploy completed success)")"
deploy --workflow deploy.yml --pr 7
check 'green deploy exits 0' '^0$' "$rc"
check 'waits for the run to appear' '^waiting for a deploy.yml run on abc1234$' "$out"
check 'prints the run' '^run Deploy \(push\) abc1234 https://run/42$' "$out"
check 'prints job changes' '^job build in_progress$' "$out"
check 'prints finished jobs' '^job deploy success$' "$out"
check 'green verdict' '^run green  https://run/42$' "$out"

fresh deploy-gated-off
fx runlist 1 43
fx runlist 2 "43
42"
fx run-43 1 "$(run_json completed success "$(gated_job notify),$(job deploy completed skipped)")"
fx run-42 1 "$(run_json in_progress '' "$(job deploy in_progress '')")"
fx run-42 2 "$(run_json completed success "$(job deploy completed success)")"
deploy --workflow deploy.yml --sha abc1234def
check 'gated-off run is ignored' '^ignoring run 43: every job was gated off$' "$out"
check 'the run that does work is watched' '^job deploy success$' "$out"
check 'gated-off then real exits 0' '^0$' "$rc"

fresh deploy-only-gated-off
fx runlist 1 43
fx run-43 1 "$(run_json completed success "$(gated_job notify)")"
deploy --workflow deploy.yml --sha abc1234def --wait-timeout 0
check 'only a gated-off run times out' '^3$' "$rc"
check 'only a gated-off run says so' '^no deploy.yml run did work on abc1234 after 0s$' "$out"

fresh deploy-workflow-run
fx runlist 1 ""
fx oncommit 1 '[{"event":"push","status":"completed","updatedAt":"2026-11-14T19:37:37Z"},{"event":"push","status":"in_progress","updatedAt":"2026-11-14T19:30:00Z"}]'
fx triggered 1 '[{"databaseId":50,"createdAt":"2026-11-14T19:37:40Z"},{"databaseId":51,"createdAt":"2026-11-14T18:00:00Z"},{"databaseId":52,"createdAt":"2026-11-14T19:30:10Z"}]'
fx run-50 1 "$(run_json in_progress '' "$(job deploy in_progress '')")"
fx run-50 2 "$(run_json completed success "$(job deploy completed success)")"
fx run-51 1 "$(run_json in_progress '' "$(job deploy in_progress '')")"
fx run-52 1 "$(run_json in_progress '' "$(job deploy in_progress '')")"
deploy --workflow deploy.yml --sha abc1234def --wait-timeout 0
check 'workflow_run deploy found by its trigger time' '^job deploy success$' "$out"
check 'workflow_run deploy exits 0' '^0$' "$rc"
check 'runs outside the trigger window are not viewed' '^$' "$(cat "$STUB/.count-run-51" "$STUB/.count-run-52" 2>/dev/null)"

fresh deploy-startup-failure
fx runlist 1 44
fx run-44 1 "$(run_json completed startup_failure '')"
deploy --workflow deploy.yml --sha abc1234def
check 'a run that failed before any job is red' '^red: run startup_failure' "$out"

fresh deploy-wait-then-run-time
fx runlist 1 42
fx run-42 1 "$(run_json in_progress '' "$(job deploy in_progress '')")"
fx run-42 2 "$(run_json completed success "$(job deploy completed success)")"
deploy --workflow deploy.yml --sha abc1234def --wait-timeout 0
check 'wait timeout does not limit the run' '^0$' "$rc"

fresh deploy-run-url
fx run-42 1 "$(run_json completed success "$(job deploy completed success)")"
deploy --run https://github.com/acme/app/actions/runs/42/job/9
check '--run takes a URL' '^0$' "$rc"

fresh deploy-red
fx run-42 1 "$(run_json completed failure "$(job build completed success),$(job deploy completed failure)")"
fx log-42 1 "deploy	helm upgrade	Error: UPGRADE FAILED"
deploy --run 42
check 'red deploy exits 1' '^1$' "$rc"
check 'red verdict' '^red: run failure  https://run/42$' "$out"
check 'names the failed step' '^  failed  deploy  steps: helm upgrade  https://job/deploy$' "$out"
refute 'passing job not listed as failed' 'failed  build' "$out"
check 'prints the failed log tail' 'UPGRADE FAILED' "$out"

fresh deploy-skipped
fx run-42 1 "$(run_json completed skipped '')"
deploy --run 42
check 'skipped run is red' '^red: run skipped' "$out"

fresh deploy-wait-timeout
fx runlist 1 ""
deploy --workflow deploy.yml --sha abc1234def --wait-timeout 0
check 'no run before the wait timeout exits 3' '^3$' "$rc"

fresh deploy-rollout
fx run-42 1 "$(run_json completed success "$(job deploy completed success)")"
deploy --run 42 --rollout prod/api --rollout prod/worker --context gke-prod
check 'green rollouts exit 0' '^0$' "$rc"
check 'rollout image matches commit' '^rollout prod/api green  registry/app:deploy-production-abc1234  \(image matches abc1234\)$' "$out"
check 'rollout uses the context' '^--context gke-prod -n prod rollout status deploy/worker' "$(cat "$STUB/kubectl.log")"
touch "$STUB/rollout-fail-worker"
deploy --run 42 --rollout prod/api --rollout prod/worker
check 'failed rollout exits 1' '^1$' "$rc"
check 'failed rollout named' '^rollout prod/worker red' "$out"

fresh deploy-short-sha
fx branch 1 abc1234def
fx runlist 1 42
fx run-42 1 "$(run_json completed success "$(job deploy completed success)")"
deploy --workflow deploy.yml --sha abc1234
check 'short SHA exits 0' '^0$' "$rc"
check 'short SHA resolved to the full one' '--commit abc1234def' "$(cat "$STUB/gh.log")"

fresh deploy-unknown-sha
touch "$STUB/missing-zzz9"
deploy --workflow deploy.yml --sha zzz9
check 'unknown commit exits 2' '^2$' "$rc"
check 'unknown commit says so' 'no such commit: zzz9' "$out"

fresh deploy-unknown-workflow
touch "$STUB/missing-workflow"
deploy --workflow nope.yml --sha abc1234def
check 'unknown workflow exits 2' '^2$' "$rc"
check 'unknown workflow says so' 'no such workflow: nope.yml' "$out"

fresh deploy-unknown-run
deploy --run 99
check 'unknown run exits 2' '^2$' "$rc"
check 'unknown run says so' 'no such run: 99' "$out"
deploy --run 99 --job deploy
check '--run with --job exits 2' '^2$' "$rc"

fresh deploy-earliest
fx runlist 1 ""
fx oncommit 1 '[{"event":"push","status":"completed","updatedAt":"2026-11-14T19:37:37Z"},{"event":"issue_comment","status":"completed","updatedAt":"2026-11-14T19:38:30Z"}]'
fx triggered 1 '[{"databaseId":72,"createdAt":"2026-11-14T19:39:50Z"},{"databaseId":71,"createdAt":"2026-11-14T19:38:30Z"},{"databaseId":70,"createdAt":"2026-11-14T19:37:40Z"}]'
fx run-70 1 "$(run_json completed success "$(job deploy completed success)")"
fx run-71 1 "$(run_json completed success "$(job deploy completed success)")"
fx run-72 1 "$(run_json completed success "$(job deploy completed success)")"
deploy --workflow deploy.yml --sha abc1234def --wait-timeout 0
check 'earliest deploy after the push run exits 0' '^0$' "$rc"
check 'later deploys and comment-triggered ones are not viewed' '^$' "$(cat "$STUB/.count-run-71" "$STUB/.count-run-72" 2>/dev/null)"

fresh deploy-ci-failed
fx runlist 1 ""
fx oncommit 1 '[{"event":"push","status":"completed","conclusion":"failure","workflowName":"CI","url":"https://run/ci","updatedAt":"2026-11-14T19:37:37Z"}]'
fx triggered 1 '[{"databaseId":60,"createdAt":"2026-11-14T19:37:40Z"}]'
fx run-60 1 "$(run_json completed success "$(job notify-ci-failure completed success),$(job 'deploy / deploy' completed skipped)")"
deploy --workflow deploy.yml --sha abc1234def --job 'deploy / deploy' --wait-timeout 0
check 'notify-only run ignored with --job' '^ignoring run 60: job deploy / deploy did not run$' "$out"
check 'failed CI exits 1' '^1$' "$rc"
check 'failed CI says nothing deployed' '^red: CI failed on abc1234, not deployed$' "$out"
check 'failed CI run named' '^  CI failure  https://run/ci$' "$out"

fresh deploy-job-ran
fx runlist 1 ""
fx oncommit 1 '[{"event":"push","status":"completed","conclusion":"success","workflowName":"CI","url":"https://run/ci","updatedAt":"2026-11-14T19:37:37Z"}]'
fx triggered 1 '[{"databaseId":61,"createdAt":"2026-11-14T19:37:40Z"}]'
fx run-61 1 "$(run_json completed success "$(job prepare completed success),$(job 'deploy / deploy' completed success)")"
deploy --workflow deploy.yml --sha abc1234def --job 'deploy / deploy' --wait-timeout 0
check 'run where the named job ran exits 0' '^0$' "$rc"
check 'run where the named job ran is watched' '^job deploy / deploy success$' "$out"

if [ "$fails" -gt 0 ]; then
  printf '%d check(s) failed\n' "$fails"
  exit 1
fi
echo 'all checks passed'
