---
name: setup-matt-pocock-skills
description: "Configure this repo for the engineering skills: set up its issue tracker, triage label vocabulary, and domain doc layout. Run once before first use of the other engineering skills."
disable-model-invocation: true
---

# Setup Matt Pocock's Skills

Scaffold the per-repo configuration that the engineering skills assume:

- **Issue tracker**: where issues live (GitHub by default; local markdown is also supported out of the box)
- **Triage labels**: the strings used for the four canonical triage roles
- **Domain docs**: where `GLOSSARY.md` and ADRs live, and the consumer rules for reading them
- **Visibility**: whether this config is committed with the repo or kept local to this machine

This is a prompt-driven skill, not a deterministic script. Explore, present what you found, confirm with the user, then write.

## Process

### 1. Explore

Look at the current repo to understand its starting state. Read whatever exists; don't assume:

- `jj git remote list`: is this a GitHub repo? Which one? (This repo uses jujutsu; use `jj`, never `git`.)
- `AGENTS.md`, `CLAUDE.md`, `.claude/CLAUDE.md`, and `CLAUDE.local.md`: which exist, which are tracked (`jj file list`), and is there already an `## Agent skills` section in any of them?
- Whether `.claude/` and `docs/agents/` are ignored. The user's global excludes file ignores `.claude/`, `docs/agents/`, `.scratch/`, `.out-of-scope/`, and `.jira.yml`, so they stay local unless the repo's `.gitignore` re-includes them.
- How to typecheck, run one test file, and run the full suite: is it already documented in `CLAUDE.md` or `AGENTS.md`?
- `.github/workflows/*.yml`: which checks run on PRs, and which workflow deploys (on a push to trunk, on `workflow_run`, or by `workflow_dispatch`) and to which Kubernetes deployments. This decides whether Section F runs.
- `GLOSSARY.md` and `GLOSSARY-MAP.md` at the repo root, and the legacy `CONTEXT.md` / `CONTEXT-MAP.md`. If a legacy file exists, offer to rename it to its `GLOSSARY` name (a plain `mv`; jj records the rename) and rewrite those names in `docs/agents/domain.md`.
- `docs/adr/` and any `src/*/docs/adr/` directories
- `docs/agents/`: does this skill's prior output already exist?
- `.scratch/`: a sign that a local-markdown issue tracker convention is already in use
- Is the `triage` skill installed? (a `triage` skill folder alongside this one, or `triage` in your available skills.) This decides whether Section B runs at all.
- [Bounded contexts](https://martinfowler.com/bliki/BoundedContext.html), in the DDD sense. Almost every repo has just one.

### 2. Present findings and ask

Summarise what's present and what's missing. Then take the sections in order. One section, one answer, then the next.

Lead each section with the recommended answer so the user can accept it in a word. Give a one-line explainer only when the choice genuinely branches; skip the section entirely when exploration already settled it (Section B when `triage` isn't installed, Section C when there's only one bounded context, Section E when the commands are already documented, Section F when the repo has no GitHub Actions).

**Section A: Issue tracker.**

> Explainer: The "issue tracker" is where issues live for this repo. Skills like `to-tickets`, `triage`, and `to-spec` read from and write to it. They need to know whether to call `gh issue create`, write a markdown file under `.scratch/`, or follow some other workflow you describe. Pick the place you actually track work for this repo.

Default posture: these skills were designed for GitHub. If a remote from `jj git remote list` points at GitHub, propose that. If one points at GitLab (`gitlab.com` or a self-hosted host), propose GitLab. Otherwise (or if the user prefers), offer:

- **GitHub**: issues live in the repo's GitHub Issues (uses the `gh` CLI)
- **GitLab**: issues live in the repo's GitLab Issues (uses the [`glab`](https://gitlab.com/gitlab-org/cli) CLI)
- **Local markdown**: issues live as files under `.scratch/<feature>/` in this repo (good for solo projects or repos without a remote)
- **Other** (Jira, Linear, etc.): ask the user to describe the workflow in one paragraph; the skill will record it as freeform prose

For Jira, the doc tells agents to load the `jira` skill before the first `jira` command, names the project key, passes `-c <absolute path to the repo's .jira.yml>` and `--no-input` on every command, and runs one `jira` command at a time. It lists the issue types and statuses, says how epic children and blocking links are set, and says PRs live on the code host ("PRs as a request surface: no"). Labels on a Jira project usually belong to someone else: ask before recording any label operation, and default to recording triage roles as comments.

Record the choice in `docs/agents/issue-tracker.md`. The GitHub and GitLab templates carry a "PRs as a request surface" flag, defaulted **off**. Leave it off and don't raise it: a user who wants external PRs in the triage queue can flip the flag in the file later.

A GitHub or GitLab tracker needs a reachable repo. When the user picks one and no remote from `jj git remote list` points at that host, get the repo URL from them and wire it up (`jj git init` if needed, `jj git remote add origin <url>`) before going further. Done when `gh repo view` / `glab repo view` prints the project from inside this directory; if it can't, stop and tell the user what's missing.

**Section B: Triage label vocabulary.** Skip this section entirely if the `triage` skill isn't installed (exploration told you), since an uninstalled skill needs no labels.

If it is installed, ask exactly one question:

> Do you want to keep the default triage labels? (recommended: **yes**)

The defaults are the four canonical roles, each label string equal to its name: `needs-triage`, `needs-info`, `ready`, `wontfix`. On **yes**, write them as-is. Only if the user says no, usually because their tracker already uses other names (e.g. `bug:triage` for `needs-triage`), collect the overrides so `triage` applies existing labels instead of creating duplicates.

**Section C: Domain docs.** Default to **single-context** (one `GLOSSARY.md` + `docs/adr/` at the repo root). This fits almost every repo; write it without asking.

Offer **multi-context** (a root `GLOSSARY-MAP.md` pointing to per-context `GLOSSARY.md` files) only when exploration found several bounded contexts. Then confirm which layout they want.

**Section D: Visibility.**

> Commit this config with the repo, or keep it local to this machine? (recommended: **local**, unless the repo already commits agent config)

- **Local**: the `## Agent skills` block goes in `.claude/CLAUDE.md` (create it if needed), never in a tracked file. The docs go in `docs/agents/`. Both are already ignored. If the repo has no committed glossary, local glossary terms and ADRs go in `docs/agents/GLOSSARY.md` and `docs/agents/adr/`. Ignored files don't exist in other jj workspaces, so every path in the block and the docs is absolute, rooted at the main checkout. Run setup from the main checkout, where `jj workspace root` gives that path.
- **Committed**: the block goes in the root `CLAUDE.md` or `AGENTS.md` (step 4). Add `!/.claude/`, `!/docs/agents/`, and `/.claude/settings.local.json` to the repo's `.gitignore` so the global excludes don't hide them.

**Section E: Checks.** Skip it when `CLAUDE.md` or `AGENTS.md` already documents the commands. Otherwise propose the typecheck, single-test-file, and full-suite commands you found (`Makefile`, `package.json`, `Cargo.toml`, `bin/`) and record them in the block.

**Section F: Watch.** Record the arguments the `watch-ci` skill passes on every call in this repo. Propose them from the workflows you read: `--ignore` for checks that never block a merge (SonarCloud is ignored by default; name the repo's own), and for deploys the `--workflow` file, plus `--rollout NAMESPACE/DEPLOYMENT` and `--context` when the workflow deploys to Kubernetes. Leave out what the repo doesn't have: no deploy workflow means no `Deploy:` line.

### 3. Confirm and edit

Show the user a draft of:

- The `## Agent skills` block to add to whichever of `CLAUDE.md` / `AGENTS.md` is being edited (see step 4 for selection rules)
- The contents of `docs/agents/issue-tracker.md`, `docs/agents/domain.md`, and `docs/agents/triage-labels.md` (the last only when `triage` is installed)

Let them edit before writing.

### 4. Write

**Pick the file to edit:**

- For a **local** setup (Section D), edit `.claude/CLAUDE.md`.
- Else if `CLAUDE.md` exists, edit it.
- Else if `AGENTS.md` exists, edit it.
- If neither exists, ask the user which one to create; don't pick for them.

Never create `AGENTS.md` when `CLAUDE.md` already exists (or vice versa); always edit the one that's already there.

If an `## Agent skills` block already exists in the chosen file, update its contents in-place rather than appending a duplicate. Don't overwrite user edits to the surrounding sections.

The block:

```markdown
## Agent skills

### Issue tracker

[one-line summary of where issues are tracked]. See `docs/agents/issue-tracker.md`.

### Triage labels

[one-line summary of the label vocabulary]. See `docs/agents/triage-labels.md`.

### Domain docs

[one-line summary of layout: "single-context" or "multi-context"]. See `docs/agents/domain.md`.

### Checks

Typecheck: `<command>`. One test file: `<command> <path>`. Full suite: `<command>`.

### Watch

Checks: `<checks.sh arguments>`. Deploy: `<deploy.sh arguments>`.
```

Include the `### Triage labels` sub-block, and write `docs/agents/triage-labels.md`, only when `triage` is installed and Section B ran. When it isn't, both are omitted. Include `### Checks` only when Section E ran, and `### Watch` only when Section F ran.

When Section B ran on GitHub or GitLab, create each configured label the tracker lacks (`gh label create` / `glab label create`).

Then write the docs files using the seed templates in this skill folder as a starting point:

- [issue-tracker-github.md](./issue-tracker-github.md): GitHub issue tracker
- [issue-tracker-gitlab.md](./issue-tracker-gitlab.md): GitLab issue tracker
- [issue-tracker-local.md](./issue-tracker-local.md): local-markdown issue tracker
- [triage-labels.md](./triage-labels.md): label mapping (only if `triage` is installed)
- [domain.md](./domain.md): domain doc consumer rules + layout

For "other" issue trackers, write `docs/agents/issue-tracker.md` from scratch using the user's description.

### 5. Done

Tell the user the setup is complete. Mention they can edit `docs/agents/*.md` directly later; re-running this skill is only necessary if they want to switch issue trackers or restart from scratch.
