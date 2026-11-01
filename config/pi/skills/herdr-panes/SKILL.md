---
name: herdr-panes
description: "Drive herdr terminal panes through the `herdr pane` CLI: split, run commands, send keys, read output, wait for output. Use when the user mentions herdr or a herdr pane, or asks to run something in, watch, or read another pane."
---

# Herdr panes

Herdr is the terminal multiplexer this session runs in. `herdr pane <cmd> --help` is the authority on flags; this file holds what `--help` won't tell you. For agent, workspace, tab, or remote-machine control, run `herdr --skill` and follow it.

## Before anything

Check `test "${HERDR_ENV:-}" = 1`. If it fails, tell the user you are outside herdr and stop.

Every command returns JSON on stdout (errors are JSON on stderr, exit 1). Take IDs from the JSON with `jq`; never guess or reuse them from examples. Your own pane is `$HERDR_PANE_ID`, your workspace `$HERDR_WORKSPACE_ID`.

## Find panes

```bash
herdr pane list --workspace "$HERDR_WORKSPACE_ID" | jq '.result.panes[] | {pane_id, cwd, agent, agent_status, terminal_title_stripped}'
herdr pane get <pane-id>
```

When the user names a pane by what it shows ("the server pane", "the one running tests"), match on `terminal_title_stripped`, `cwd`, or a `pane read`, and confirm with the user if more than one fits.

## Run a command and collect its output

1. Split a sibling pane, keeping focus and cwd. Split `right` for a wide pane, `down` for a tall one:

   ```bash
   P=$(herdr pane split --current --direction right --cwd "$PWD" --no-focus | jq -r '.result.pane.pane_id')
   ```

2. Wait for the shell prompt before sending input, or the first keystrokes race shell startup: `herdr pane wait-output "$P" --match '❯' --timeout 5000`.

3. Run the command with a unique sentinel so you know when it finished. The pane shell is fish, so the exit code is `$status`, not `$?`:

   ```bash
   herdr pane run "$P" 'just test; echo "__done_k3_$status"'
   herdr pane wait-output "$P" --regex '__done_k3_[0-9]+' --timeout 300000
   ```

   `wait-output` searches existing scrollback before polling, so the sentinel token must be new each run. The regex needs the digits so it skips the echoed command line.

4. Read the result: `herdr pane read "$P" --source recent-unwrapped --lines 200`.

The step is done when you have the sentinel's exit code and the output lines you need. For a long-running process (a server, a watcher), skip the sentinel and wait on a line it prints when ready, such as `--match 'Listening on'`.

## Read output

`--source` picks the snapshot: `recent-unwrapped` for logs and command output (soft wraps joined), `visible` for what is on screen now (TUIs, prompts), `recent` when wrapping matters. Add `--format ansi` only when colors are the evidence. Full-screen apps (vim, less, htop) draw on the alternate screen, which never reaches scrollback, so read them with `visible`.

## Send input

- `pane run <id> <cmd>` types the text and Enter in one call. Success means queued, not executed.
- `pane send-text <id> <text>` types text with no Enter: use it to fill a prompt you then inspect.
- `pane send-keys <id> <key>...` sends named keys: `enter`, `esc`, `ctrl+c`, `tab`, `up`.

Before sending into a pane you did not create, `pane read --source visible` first and confirm a shell prompt is in front. Typing into an editor or a running agent does damage. If the pane holds a coding agent (`agent` is set in `pane list`), use `herdr agent prompt` from `herdr --skill` instead.

## Clean up

Close panes you created when their work is done: `herdr pane close "$P"`. Leave every other pane alone unless the user asks; CLI closes skip herdr's confirmation.
