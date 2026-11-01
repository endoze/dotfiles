#!/bin/bash
# Print GitHub Actions timings as a table.
#
# Jobs mode (default): per-job median, average and worst duration over the
# last N successful runs of a workflow, plus a "(whole run)" row from first
# job start to last job end. Skipped jobs are left out.
#
# Steps mode (--steps RUN_ID): every step of every job in one run, slowest
# first, so the step that dominates a job is at the top.
#
# Usage:
#   job-times.sh [-R owner/repo] [-w workflow.yml] [-b branch] [-e event] [-n N]
#   job-times.sh [-R owner/repo] --run RUN_ID [--run RUN_ID ...]
#   job-times.sh [-R owner/repo] --steps RUN_ID [--job REGEX]
#
# Exit 0 on success, 2 on a bad call or when no runs match.
set -eo pipefail

repo=() workflow="" branch="" event="" limit=10 steps="" job_re="." runs=()

while [ $# -gt 0 ]; do
  case "$1" in
    -R) repo=(-R "$2"); shift 2 ;;
    -w) workflow="$2"; shift 2 ;;
    -b) branch="$2"; shift 2 ;;
    -e) event="$2"; shift 2 ;;
    -n) limit="$2"; shift 2 ;;
    --run) runs+=("$2"); shift 2 ;;
    --steps) steps="$2"; shift 2 ;;
    --job) job_re="$2"; shift 2 ;;
    -h|--help) sed -n '2,17p' "$0"; exit 0 ;;
    *) echo "job-times: unknown argument $1" >&2; exit 2 ;;
  esac
done

fmt='def mmss: (. / 60 | floor | tostring) + "m" + (. % 60 | floor | tostring | if length < 2 then "0" + . else . end) + "s";'

if [ -n "$steps" ]; then
  gh run view "$steps" "${repo[@]}" --json jobs | jq -r --arg re "$job_re" "$fmt"'
    [.jobs[] | select(.name | test($re)) | .name as $job | .steps[]?
     | select(.startedAt != null and .completedAt != null and .conclusion != "skipped")
     | {job: $job, step: .name,
        secs: ((.completedAt | fromdateiso8601) - (.startedAt | fromdateiso8601))}]
    | sort_by(-.secs)[]
    | [(.secs | mmss), .job, .step] | @tsv' | column -t -s $'\t'
  exit 0
fi

if [ ${#runs[@]} -eq 0 ]; then
  args=(--status success -L "$limit" --json databaseId)
  [ -n "$workflow" ] && args+=(-w "$workflow")
  [ -n "$branch" ] && args+=(-b "$branch")
  [ -n "$event" ] && args+=(-e "$event")
  while read -r id; do runs+=("$id"); done < <(gh run list "${repo[@]}" "${args[@]}" | jq -r '.[].databaseId')
fi

if [ ${#runs[@]} -eq 0 ]; then
  echo "job-times: no successful runs match" >&2
  exit 2
fi

for id in "${runs[@]}"; do
  gh run view "$id" "${repo[@]}" --json jobs
done | jq -rs "$fmt"'
  def stats: sort as $s | ($s | length) as $n
    | {n: $n, median: (if $n % 2 == 1 then $s[($n - 1) / 2] else ($s[$n / 2 - 1] + $s[$n / 2]) / 2 end),
       avg: (add / $n), worst: $s[-1]};
  [.[] | [.jobs[] | select(.conclusion != "skipped" and .startedAt != null and .completedAt != null)
          | {name, start: (.startedAt | fromdateiso8601), end: (.completedAt | fromdateiso8601)}]
   | select(length > 0)] as $runs
  | ([$runs[][] | {name, secs: (.end - .start)}]
     + [$runs[] | {name: "(whole run)", secs: ((map(.end) | max) - (map(.start) | min))}])
  | group_by(.name) | map({name: .[0].name} + (map(.secs) | stats)) | sort_by(-.median)
  | (["job", "runs", "median", "avg", "worst"] | @tsv),
    (.[] | [.name, (.n | tostring), (.median | mmss), (.avg | mmss), (.worst | mmss)] | @tsv)' \
  | column -t -s $'\t'
