#!/usr/bin/env bash
# PreToolUse guard: workspaces go through jjwt, never bare `jj workspace
# add/forget`, the EnterWorktree tool, or a git-worktree subagent.
set -euo pipefail

input=$(cat)
tool=$(jq -r '.tool_name // empty' <<<"$input")

case "$tool" in
  Bash)
    cmd=$(jq -r '.tool_input.command // empty' <<<"$input")
    grep -qE '\bjj\b[^|;&]*\bworkspace[[:space:]]+(add|forget)\b' <<<"$cmd" || exit 0
    ;;
  EnterWorktree) ;;
  Agent)
    [ "$(jq -r '.tool_input.isolation // empty' <<<"$input")" = worktree ] || exit 0
    ;;
  *) exit 0 ;;
esac

reason="Blocked: bare jj workspace commands, EnterWorktree, and isolation: \"worktree\" are off. First check you need a workspace at all: only for concurrency or a concrete isolation need. If the repo's @ is an empty change, work there. If you do need one, create it with \`jjwt -C <repo> switch --create <name> --base <rev>\` and remove it with \`jjwt -C <repo> remove <name>\`."

jq -n --arg reason "$reason" \
  '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $reason}}'
