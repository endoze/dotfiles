# RTK command output

The `bash` tool transparently rewrites supported commands through RTK to reduce token-heavy output. Run commands normally; do not prefix them with `rtk` yourself.

Treat condensed output as the complete command result. When RTK omits details, use the recovery command printed in the output, usually `rtk recall <hash>`. Re-run with `rtk bypass <command> [args...]` only when the condensed result is unusable, such as empty output when output was expected, output that contradicts the exit code, or garbled output.

The `@~/.claude/RTK.md` line in `AGENTS.md` is a Claude Code import. Skip it, because this section is the RTK guidance for pi.
