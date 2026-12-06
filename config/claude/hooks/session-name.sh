#!/usr/bin/env bash
# SessionStart hook: names an unnamed session after its working directory's
# basename, so peers can message it by project name. A title already set
# (--name, /rename) is kept, and subagent sessions are skipped.
set -euo pipefail

input=$(cat)

if [[ -n $(jq -r '(.session_title // "") + (.agent_id // "")' <<<"$input") ]]; then
  exit 0
fi

cwd=$(jq -r '.cwd // empty' <<<"$input")
[[ -n $cwd ]] || exit 0

jq -n --arg title "$(basename "$cwd")" \
  '{hookSpecificOutput: {hookEventName: "SessionStart", sessionTitle: $title}}'
