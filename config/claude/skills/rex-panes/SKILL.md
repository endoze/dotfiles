---
name: rex-panes
description: Drive Rex terminal panes (blocks) through the `rex` CLI: split, run commands, send keys, read output, wait for exit. Use when the user mentions Rex or a Rex pane, or asks to run something in, watch, or read another pane.
---

# Rex panes

Rex is the terminal multiplexer this session runs in. Rex calls a pane a **block** and a tab a **window**. `rex <cmd> --help` is the authority on flags; this file holds what `--help` won't tell you. For sessions, tabs, layouts, the Rex app, or other hosts, run `rex skill show` and follow it.

## Before anything

Check `test -n "${REX_BLOCK:-}"`. If it fails, tell the user you are outside Rex and stop.

Commands that create things print JSON with `--json`; take IDs from it with `jq`, never guess or reuse them from examples. Your own pane is `$REX_BLOCK`. Commands act on your session unless you pass `-s`.

## Where work goes

Each project lives in the Rex session labelled with the project's directory name (`~/Projects/heimdall` → session `heimdall`). To run anything for a project, including another Claude session:

1. Find its session in `rex ls`. If none exists, create it: `rex new <project> --cwd ~/Projects/<project> --json`; its first pane is the one to use.
2. In that session, reuse an idle pane: list them with `rex block ls -s <project> --json`, and `rex capture` each candidate to confirm a shell prompt is in front. If none is idle, split a new pane in that session's current window: `rex split -s <project> -b <block-id> --focus=false --json`.

Panes always go into an existing window. Use `rex run`, `rex window`, or any other command that makes a new window only when the user explicitly asks for a window. When you tell the user where something runs, name the session and the pane label.

## Find panes

```bash
rex block ls --json | jq '.blocks[] | {block_id, label, window_id}'
rex block call -b <block-id> process
```

Labels are often just `shell`, so when the user names a pane by what it shows ("the server pane", "the one running tests"), `rex capture` the candidates and confirm with the user if more than one fits.

## Run a command and collect its output

1. Run it in a sibling pane, keeping focus and cwd. `--wait` makes `rex` exit with the command's exit status, so no sentinel is needed. `--keep-open` keeps the pane so its output stays readable. Split `right` for a wide pane, `below` for a tall one:

   ```bash
   out=$(rex split -b "$REX_BLOCK" --split=right -c "$PWD" --focus=false --keep-open --json --wait -- just test)
   status=$?
   P=$(printf '%s' "$out" | jq -r '.block_ids[0]')
   ```

   For pipes or `&&`, wrap the command: `-- sh -c 'make && exec ./bin/check'`.

2. Read the result: `rex capture -b "$P" --trim --unwrap | tail -n 200`.

The step is done when you have the exit status and the output lines you need. For a long-running process (a server, a watcher), open a shell pane without `--wait` or `--keep-open`, start the process with `rex send --submit`, and poll `rex capture` for a line it prints when ready, such as `Listening on`. A pane kept open after its program exits accepts no input, so a process the user may restart belongs in a shell.

## Read output

`rex capture` prints the screen plus the whole scrollback. `--unwrap` joins soft wraps (logs, command output); `--trim` drops trailing blank lines. Add `--format=html` only when colors are the evidence. Full-screen apps (vim, less, htop) draw on the alternate screen, which has no scrollback, so a capture shows only their current screen. `rex block call -b <id> modes` reports `screen: alternate` while one runs.

## Send input

- `rex send --submit -b <id> <text>` pastes the text and presses Enter as one input. Success means delivered, not executed.
- `rex send -b <id> <text>` types text with no Enter: use it to fill a prompt you then inspect.
- `rex send-key -b <id> <key>...` sends named keys: `enter`, `esc`, `ctrl+c`, `tab`, `up`. Letter keys are case-insensitive, so use `send` for exact text.

Always pass `-b`: without it, `send` targets `$REX_BLOCK`, which is your own pane. Before sending into a pane you did not create, `rex capture` it first and confirm a shell prompt is in front. Typing into an editor or a running agent does damage. To prompt another coding agent, `send --submit` the whole prompt in one call.

## Clean up

Close panes you created when their work is done: `rex block close "$P"`. Leave every other pane alone unless the user asks.
