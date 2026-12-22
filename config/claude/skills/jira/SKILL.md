---
name: jira
description: Work with Jira through the `jira` command (ankitpokhrel/jira-cli). Use whenever the user mentions Jira, a Jira ticket or issue key (e.g. CTB-1209), an epic, a sprint, or a board: creating, editing, viewing, listing, searching, transitioning, assigning, commenting on, or linking issues, and creating tracking tickets for GitHub pull requests ("make Jira tickets for these PRs", "track this PR in Jira", "log a ticket for PR X").
---

# Jira

Wraps the `jira` binary (ankitpokhrel/jira-cli). If a command fails with a config error, ask the user to run `jira init` themselves in a normal terminal outside this session. It requires interactive prompts, which have no TTY here and will hang indefinitely.

To create tickets that track GitHub pull requests, follow `references/pr-tickets.md` on top of the rules here.

## MANDATORY: always pass `-c <full path>`

**EVERY `jira` invocation MUST include `-c` with the full config path written out
literally in the command. No exceptions.**

- Run ONE `jira` command at a time. No shell variables, no `$CONFIG`, no
  `export`, no command chaining, no `$(...)` substitution.
- Type the full path directly into every command:

| Repo (path contains) | Pass exactly                                 | Project key |
| -------------------- | -------------------------------------------- | ----------- |
| `chronos`            | `-c ~/Projects/chronos/.jira.yml`            | `CTB`       |
| `omnius-mc`          | `-c ~/Projects/omnius-mc/.jira.yml`          | `MCTB`      |
| `f-forge`            | `-c ~/Projects/f-forge/.jira.yml`            | `FF1`       |
| anything else        | STOP — ask the user which `.jira.yml` to use | —           |

```bash
jira -c ~/Projects/chronos/.jira.yml me
```

### Flightline Forge (`f-forge`) lives on `FF1`

Flightline Forge has moved twice: from `MCTB` to `FF`, then to `FF1`
("Flightline Forge", board "FF1 board", id 366). `FF` is archived, and `MCTB`
is Mission Command / Omnius work only.

- In `f-forge`, always use `-c ~/Projects/f-forge/.jira.yml`.
- Commands that pick a project (`issue list`, `issue create`, `epic list`,
  `epic create`, `board list`) also need `-p FF1`: the config file still names
  `FF`, and a search there finds nothing.
- An `FF-*` or `MCTB-*` key in an f-forge branch name, commit message, or PR
  body is a pre-migration reference. Look the issue up under `FF1`, with the
  f-forge config.
- File new Flightline Forge issues on `FF1`.

```bash
jira -c ~/Projects/f-forge/.jira.yml issue view FF1-241
jira -c ~/Projects/f-forge/.jira.yml -p FF1 issue list --plain
```

### C2AI Security & Compliance (`CSC`) spans repos

`CSC` has no repo of its own: its work lands in Chronos, Flightline Forge, and
`c2ai_infra`. It lives on the same Jira site as `CTB`, so it uses the chronos
config with `-p CSC`, from any repo.

- A `CSC-*` key (in a branch name like `phatton722/CSC-31/...`, a commit, a PR
  title, or from the user) means `-c ~/Projects/chronos/.jira.yml`, whatever repo
  you are in.
- Commands addressed by key (`issue view`, `edit`, `move`, `comment add`,
  `link`) need only the `-c` path.
- Commands that pick a project (`issue list`, `issue create`, `epic list`,
  `epic create`) also need `-p CSC`, or they hit `CTB`.

```bash
jira -c ~/Projects/chronos/.jira.yml issue view CSC-31
jira -c ~/Projects/chronos/.jira.yml -p CSC issue list --plain
```

### Red flags — STOP if you catch any of these

- A `jira` command without `-c <full path>`.
- Using `$CONFIG`, a variable, `export`, or `$(...)` instead of the literal path.
- Guessing a config path for an unknown repo instead of asking.
- "It probably uses the default config" — no, pass the full `-c` path.
- Worktrees: a worktree under `chronos/.worktrees/...` still uses the chronos path, and
  one under `f-forge/.worktrees/...` still uses the f-forge path.
- Reaching for the omnius-mc config in `f-forge` because you saw an `MCTB-*` key,
  or listing f-forge issues without `-p FF1`. See the Flightline Forge note
  above.
- Asking for a config, or reaching for the f-forge one, because you saw a
  `CSC-*` key. See the CSC note above.

## General rules

- Always pass flags non-interactively: combine `--no-input` with required flags so commands don't drop into a TUI/prompt. Interactive prompts will hang in this environment.
- When the user gives an issue key (e.g. `ABC-123`), use it directly. When they don't, infer from context or ask.
- Project defaults come from the config file. Use `-p PROJECT` only when overriding.
- For multi-line bodies/descriptions/comments, pipe via stdin or use `--template <file>` rather than a giant `-b` string. With stdin, still pass `--no-input`.
- For machine-readable output use `--plain` (table) or `--raw` (JSON). The default output is an interactive TUI — avoid it in scripts.
- After mutating commands, confirm what was done (echo the issue key/URL from output).

## Common operations

### View / list

```bash
jira -c ~/Projects/chronos/.jira.yml issue view ABC-123                          # render issue
jira -c ~/Projects/chronos/.jira.yml issue view ABC-123 --comments 10            # include recent comments
jira -c ~/Projects/chronos/.jira.yml issue view ABC-123 --raw                    # full JSON

jira -c ~/Projects/chronos/.jira.yml issue list --plain --no-truncate            # all issues, plain text
jira -c ~/Projects/chronos/.jira.yml issue list -a you@example.com -s~Done --plain   # mine (use your own account)
jira -c ~/Projects/chronos/.jira.yml issue list -q'sprint in openSprints() AND assignee = currentUser()' --plain
jira -c ~/Projects/chronos/.jira.yml issue list "search text" --plain            # text search
```

### Create

```bash
# Minimal task
jira -c ~/Projects/chronos/.jira.yml issue create --no-input -tTask -s"Summary here" -b"Description body"

# Bug with labels/priority/assignee
jira -c ~/Projects/chronos/.jira.yml issue create --no-input -tBug -yHigh -s"Crash on login" \
  -lurgent -lregression -a you@example.com -b"Repro steps..."

# Body from stdin (multi-line)
printf '## Context\n...\n## Steps\n...\n' | jira -c ~/Projects/chronos/.jira.yml issue create --no-input -tTask -s"Summary"

# Body from a file (good for long descriptions)
jira -c ~/Projects/chronos/.jira.yml issue create --no-input -tStory -s"Summary" --template /tmp/desc.md

# Sub-task (parent required)
jira -c ~/Projects/chronos/.jira.yml issue create --no-input -t"Sub-task" -P ABC-100 -s"Subtask summary"

# Custom fields (e.g. story points)
jira -c ~/Projects/chronos/.jira.yml issue create --no-input -tStory -s"Title" --custom story-points=3
```

### Edit

```bash
jira -c ~/Projects/chronos/.jira.yml issue edit ABC-123 --no-input -s"New summary" -yHigh
jira -c ~/Projects/chronos/.jira.yml issue edit ABC-123 --no-input -a you@example.com     # assign (your own account)
echo "Updated description" | jira -c ~/Projects/chronos/.jira.yml issue edit ABC-123 --no-input    # body from stdin
jira -c ~/Projects/chronos/.jira.yml issue edit ABC-123 --no-input -lneedsreview                   # append label
jira -c ~/Projects/chronos/.jira.yml issue edit ABC-123 --no-input --label -urgent                 # remove label (leading -)
```

### Transition / assign / comment

```bash
jira -c ~/Projects/chronos/.jira.yml issue move ABC-123 "In Progress"
jira -c ~/Projects/chronos/.jira.yml issue move ABC-123 Done -R Fixed --comment "Shipped in v1.2"

jira -c ~/Projects/chronos/.jira.yml issue assign ABC-123 you@example.com   # to self (your own account)
jira -c ~/Projects/chronos/.jira.yml issue assign ABC-123 jane@example.com
jira -c ~/Projects/chronos/.jira.yml issue assign ABC-123 x                          # unassign

jira -c ~/Projects/chronos/.jira.yml issue comment add ABC-123 "Quick note" --no-input
printf 'Multi-line\n\ncomment body' | jira -c ~/Projects/chronos/.jira.yml issue comment add ABC-123 --no-input
```

### Link / clone / delete / watch

```bash
jira -c ~/Projects/chronos/.jira.yml issue link ABC-1 ABC-2 Blocks
jira -c ~/Projects/chronos/.jira.yml issue unlink ABC-1 ABC-2
jira -c ~/Projects/chronos/.jira.yml issue clone ABC-123 -s"Copy of thing"
jira -c ~/Projects/chronos/.jira.yml issue delete ABC-123
jira -c ~/Projects/chronos/.jira.yml issue watch ABC-123
```

### Worklog

```bash
jira -c ~/Projects/chronos/.jira.yml issue worklog add ABC-123 "1h 30m" --no-input
jira -c ~/Projects/chronos/.jira.yml issue worklog add ABC-123 "45m" --comment "Investigation" --no-input
```

### Epics / sprints

```bash
jira -c ~/Projects/chronos/.jira.yml epic list --plain
jira -c ~/Projects/chronos/.jira.yml epic create --no-input -n"Epic name" -s"Summary" -b"Body"
jira -c ~/Projects/chronos/.jira.yml epic add ABC-100 ABC-101 ABC-102   # add issues to epic

jira -c ~/Projects/chronos/.jira.yml sprint list --plain
jira -c ~/Projects/chronos/.jira.yml sprint add <sprint-id> ABC-101 ABC-102
```

### Open in browser

```bash
jira -c ~/Projects/chronos/.jira.yml open ABC-123
```

## Tips

- `jira -c ~/Projects/chronos/.jira.yml me` prints the configured user. Run it as its own command first, then paste the returned account into `-a`/`-r`. Do NOT use `$(...)` substitution.
- Status filters accept `~` for "not equal": `-s~Done`.
- For scripts/parsing, use `--plain --no-headers --no-truncate` or `--raw`.
- `--web` on most mutating commands opens the issue in a browser after success — useful when the user asks to "create and open".
- `-c ~/Projects/chronos/.jira.yml` is REQUIRED on every command — see the MANDATORY section above. Never rely on the default config or omit `-c`.
- See `references/jql.md` for common JQL snippets to combine with `jira -c ~/Projects/chronos/.jira.yml issue list -q`.
