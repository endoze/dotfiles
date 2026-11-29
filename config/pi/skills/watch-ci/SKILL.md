---
name: watch-ci
description: Watch CI checks on one or more pull requests, or watch one deploy, with blocking scripts that end in a verdict. Use when waiting on CI after a push, asked to watch or babysit a PR or stack, or watching a deploy or rollout after a merge.
---

# Watch CI

Two scripts do all the watching. Each blocks until the thing settles, prints a line per change, ends with a `---` and a verdict, and exits with the verdict's code. Prefer launching a background `general-purpose` Agent whose only task is to run the script from the repo directory, wait for it to exit, and return the exact output and exit code. Pi will notify you when the agent finishes, so do not poll it. If the `Agent` tool is unavailable, run the script directly with `bash` and let it block. The script is the only poller.

| Exit | Verdict | Next |
| ---- | ------- | ---- |
| 0 | green | report it |
| 1 | red | report each failed check or job with its link; diagnose from what the script printed before fetching more logs |
| 2 | bad call, or a PR with no checks to watch | fix the arguments from the error and rerun; report a PR with no checks |
| 3 | timed out, still pending | rerun once; if it times out again, report what it printed |

## Repo config

Read the `### Watch` sub-block of the repo's `## Agent skills` block (in `CLAUDE.md`, `AGENTS.md`, or `.claude/CLAUDE.md`). It holds the arguments this repo needs, and they go on every call:

```markdown
### Watch

Checks: `--ignore 'sonar|codecov'`.
Deploy: `--workflow deploy.yml --rollout prod/api --rollout prod/worker --context prod-cluster`.
```

With no sub-block, use the defaults below. Once the watch is running, offer to add the sub-block with the arguments you worked out, in the file that holds the `## Agent skills` block.

## Checks: one PR or many

Let `skill_dir` be the absolute directory containing this `SKILL.md`; Pi provides that path when it loads the skill. Replace the placeholder before running:

```bash
skill_dir="<absolute watch-ci skill directory>"
"$skill_dir/scripts/checks.sh" [--fail-fast] <pr>...
```

Use the PRs named by the user in the skill request, else the whole stack: each bookmark in `jj log -r 'trunk()..@'` mapped with `gh pr list --head <bookmark> --json number`. Pass every PR to one call; a PR URL works in place of a number and may name another repo.

Checks named like `sonar` are ignored by default; the repo's `--ignore` replaces that. Add `--fail-fast` when you will start fixing the first failure before the rest finish. A push to any PR before the watch ends is followed, even on a PR that already settled: the script reports the new head and watches its checks.

## Deploy: exactly one

```bash
skill_dir="<absolute watch-ci skill directory>"
"$skill_dir/scripts/deploy.sh" --workflow <file> --pr <merged-pr>
"$skill_dir/scripts/deploy.sh" --workflow <file> --sha <sha>
"$skill_dir/scripts/deploy.sh" --workflow <file> --branch <trunk>
"$skill_dir/scripts/deploy.sh" --run <id-or-url>
```

Pick the target from what the user named: a merged PR, a commit, "the latest deploy" (the trunk branch), or a run. The script waits for the run on that commit that does work, which for a `workflow_run` trigger means after upstream CI finishes, so a long wait before the first job line is normal. It ignores a run whose every job was gated off, such as one a pull request's CI triggered. GitHub stamps a `workflow_run` run with the default branch's head, not the commit that triggered it, so for each push run on the commit that finished, the script takes the first `workflow_run` run started within two minutes after it. `--wait-timeout` bounds the wait for the run; `--timeout` bounds the run itself, counted from when it is found.

Without a `--workflow` from repo config, read `.github/workflows/*.yml` for the workflow that deploys on a push to trunk or on `workflow_run`. When two could fit, ask which. For a `workflow_dispatch` deploy, trigger it, take the id from `gh run list --workflow <file> --event workflow_dispatch -L 1 --json databaseId`, and pass `--run`.

Pass `--job` with the name of the job in that workflow that deploys, as GitHub shows it (`<caller job> / <called job>` for a reusable workflow). Without it, a run whose only work was a notice, such as one posted because CI failed, counts as the deploy. With it, the script ignores runs where that job didn't run, and ends red when the commit's CI failed, since nothing deployed.

`--rollout NAMESPACE/DEPLOYMENT` (repeatable, with `--context`) waits on `kubectl rollout status` after a green run and prints each deployment's image, marking an image tagged with the run's commit. Add it when repo config names deployments or the user asks to confirm the cluster.

## Report

One line per PR or deploy: what it is in plain words, the verdict, and for red the failed check or job, its failing step, and its link.

## Tests

`"$skill_dir/scripts/test.sh"` runs both scripts against stub `gh` and `kubectl` in `tests/bin/`. Run it after editing either script.
