---
name: time-to-green
description: Cut GitHub Actions time to green on pull requests and merge-to-live time on deploys. Measure job and step times, find the critical path to the required check, and apply proven fixes. Use when asked why CI, tests, builds, or deploys are slow, to speed up GitHub Actions or a test suite, to improve time to green, for a table of CI runtimes, or to carry a CI speedup from one repo to another.
---

# Time to green

**Time to green** is how long a pull request waits from push until its required check passes. **Merge-to-live** is how long a merge waits until the deploy finishes. The **critical path** is the chain of jobs that sets either number. Minutes off the critical path are the only minutes that count. Faster jobs off it cut cost, not wait.

## Rules

These are the user's settled decisions. Raise a conflict instead of working around it.

- Every test that runs today still runs on every PR, with no new retries. Make slow tests faster.
- The bigger-runner step is 4 cores, on critical-path jobs only. 8 cores needs a measured cost per run against minutes saved. Stop at 8.
- Each extra job that compiles costs Actions minutes. Prefer removing a compile to adding a parallel one.
- Images build on trunk pushes only, in parallel with tests. The deploy ships that exact image. Nothing is pushed or tagged before CI is green.
- Lint the dev build and the shipped build. That's all.
- Test-only speed settings keep security settings at production strength.
- A bad deploy is reverted with a commit. Leave out rollback machinery.
- A workflow another team owns (c2ai's `e2e.yml`, owned by QA) stays untouched.
- All of the speedup goes in one PR on one commit, in the working copy unless told otherwise.

## Steps

### 1. Baseline

```bash
~/.claude/skills/time-to-green/scripts/job-times.sh -w <ci.yml> -b <trunk> -n 10
~/.claude/skills/time-to-green/scripts/job-times.sh --run <id>   # one run, e.g. the PR's latest
```

The table gives median, average and worst per job, plus a `(whole run)` row. Find the required gate job (often a roll-up such as `all_ci_tests`; `gh pr checks <n> --required` names it). For deploys, time trunk CI plus the deploy workflow as merge-to-live. When outliers dominate, check whether they come from one branch or stack before counting them. Done when you can name the critical path and its median for both numbers the user cares about.

### 2. Account for the minutes

```bash
~/.claude/skills/time-to-green/scripts/job-times.sh --steps <run-id> --job '<job regex>'
gh run view <run-id> --log --job <job-id>   # buildkit CACHED lines, cook steps, cache export time
```

For each critical-path job, split setup, compile, test run and image build. Then look for the cause of each big step:

- Tests: sum each test's own time and divide by cores, then compare with wall clock. A large gap means serial work or sleeps.
- Images: look for a dependency step (`cargo chef cook`, `pnpm install`) taking minutes despite a warm cache, and for "preparing build cache for export".
- Compiles: count how many separate compiles the job does.

Done when every step over a minute on the critical path has a named cause.

### 3. Plan

Match causes to fixes in [references/playbook.md](references/playbook.md), which records what worked, what didn't, and the gotchas in this user's repos. Rank by critical-path minutes saved per added cost. Show the plan as one line per fix with its expected gain. Start work only when the user asks for the change; a "why is this slow" question gets the findings and stops here.

### 4. Change and validate on the PR

Make the changes, then measure on the PR without merging. Cache changes need a second push to show steady state. Let a timing run finish before pushing again: a push cancels it, and `watch-ci` reports green before ignored checks like Sonar finish. Compare cold runs with cold runs, and treat one run against a median as a hint.

### 5. Report

A table of Job | This PR | Trunk median, with a `(whole run)` row and merge-to-live when the deploy changed. Then say which fixes are in and which were held back, and why. Keep it plain and short.

## Carrying a fix to another repo

When the user wants a speedup spread, write each other repo's agent a brief: the problem, the fix and its measured gain, and how to confirm the same cause there (the log line or timing to look for). Each repo checks it against its own critical path before adopting. A good brief fits in one paragraph:

> Check this repo's CI image build for a cache miss. If one docker/build-push-action step exports or reads the registry cache with `outputs: type=cacheonly` and a later step builds the real image without `cache-from`, the later step rebuilds every cached layer. Confirm by finding the dependency step (e.g. `cargo chef cook`) taking minutes in an image job's log, then add the same `cache-from` to the later step.
