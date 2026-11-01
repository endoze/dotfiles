---
name: implement-spec
description: "Implement the result of /skill:to-spec and /skill:to-tickets in code."
disable-model-invocation: true
---

You have been provided a spec. This spec should have tickets associated with it, describing how to implement the spec.

The tickets live beside the spec: a spec under `.scratch/<feature-slug>/` has its tickets in that folder's `issues/`, one file each, and any other spec has them on the project issue tracker. If no tracker is documented in `AGENTS.md`, `CLAUDE.md`, project docs, or the conversation, ask the user which tracker to use and how completed tickets are closed. A local ticket closes by checking its acceptance criteria and adding `**Status:** done` under its title.

The goal is the entire spec implemented as a **stack** that follows the **delivery plan**: every ticket says which PR it ships in (its "Ships in" field, or the plan in the spec). Each PR of the plan is exactly one change with its own bookmark, holding every ticket that ships in it, stacked linearly on `trunk()`, with every ticket resolved the way the issue tracker closes work. A PR is exactly one commit, always: never a "fix" or follow-up commit, and a second ticket for the same PR is squashed into that PR's change, never its own. The **top of the stack** is the bookmark of the last PR landed, or `trunk()` before the first.

If the tickets carry no delivery plan, propose one before any change exists: group the tickets into PRs that each land green and that a reviewer can judge alone, recommend coarse (one PR when the whole fits one session, otherwise cut at natural seams: a layer, a repo, an expand/contract batch), and ask the user to approve it.

This repo uses jujutsu. Use `jj` for every version-control command, never `git`, and never the Agent tool's `isolation: "worktree"` (it creates git worktrees). The user keeps other jj workspaces in this repo: never touch a workspace this run did not create.

The tickets are not a list of steps. They are a **task graph** with blocking relationships between them. This means there is always a **frontier** of tickets which are ready to be grabbed.

Communication to and from subagents should be sparse. Communicate primarily through **context pointers**: to the spec, tickets, research notes, and previous commits. Don't duplicate information already available via pointers.

**Implementer subagents** should be run in the background where possible for maximum concurrency.
Use Pi's `Agent` tool with `subagent_type: general-purpose` for implementers and mergers. Use `Explore` only for read-only searches. Launch independent agents in one message so they run concurrently, keep them in the background, and do not poll them. Never use `isolation: "worktree"`; when an agent has a jj workspace, give it the absolute path and require every command to run there.

## Steps

1. Read the spec and tickets to understand the task graph.

2. (optional) Use a background `general-purpose` Agent for exploration that must save notes, or an `Explore` Agent for read-only lookup. Save shared Markdown notes outside the repo in a path accessible to future agents. This lets implementer agents focus on implementation rather than repeating exploration.

3. Each PR's bookmark is named `<type>/<slug>` from the PR's title, with the ticket id in it when the PR holds one ticket (e.g. `feat/proj-142-airlift-planner`). Nothing is created up front.

4. Use **implementer subagents** to implement each ticket. Tickets that ship in the same PR are built one after another, each on top of the last, so they fold into one change; tickets in different PRs may run at once. Work happens in the workspace the run started in, whichever one that is: an implementer running alone works there on a new change, `jj new <top>`, where `<top>` is the current top of the stack. Create a jj workspace only when two or more implementers run at once, one per concurrent implementer; a linear task graph never needs one: `jjwt -C <repo> switch --create <ticket-slug> --base <top>`. Before the first `jj new`, note the starting workspace's `@`, and return to it when the run ends (`jj edit <change>`, or `jj new <its parent>` if jj abandoned it as empty). Each implementer subagent:
   - works only inside its working copy (the starting workspace, or its own), and confirms `jj log -r @-` is the top of the stack (or rebases with `jj rebase -s @ -d <top>`) before starting;
   - reads and follows [tdd](../tdd/SKILL.md) to build the ticket;
   - records the work as exactly one change with `jj commit -m "<conventional message>"`, so it sits at `@-`, and folds any later edits into it with `jj squash --into @-` rather than committing again;
   - rebases onto the current top of the stack (`jj rebase -s @- -d <top>`), resolves anything `jj log -r 'conflicts()'` shows, and reports its change ID and the PR its ticket ships in.

5. Once an **implementer subagent** completes, land its change with a **merger subagent**, one merger at a time so the stack only grows upward, from the workspace the run started in. When the change's PR already has a bookmark, fold it in: `jj rebase -s <change-id> -d <pr-bookmark>`, resolve any conflicts, then `jj squash --from <change-id> --into <pr-bookmark> --use-destination-message` and rewrite the message if the PR's scope grew. Otherwise start the PR: `jj rebase -s <change-id> -d <top>`, resolve any conflicts, then `jj bookmark create <pr-bookmark> -r <change-id>`; that bookmark is the new top. History stays linear: one change, one bookmark, one PR per entry in the delivery plan, each PR based on the bookmark below it.

6. If this changes the **frontier** of available tickets, kick off more **implementer subagents** to work on the new tickets. This allows for maximum concurrency.

7. Once all tickets are complete, read and follow [code-review](../code-review/SKILL.md), with `trunk()` as the fixed point and the top of the stack as the target. Fix each issue in the change of the PR that introduced the code, bottom-up, never as a new change: `jj new <pr-bookmark>`, fix, `jj squash --use-destination-message`, then resolve anything `jj log -r 'conflicts()'` shows in the changes above. Run these fixes one at a time, from the bottom of the stack up.

8. Check `jj log -r 'trunk()..<top>'` shows exactly one commit per PR in the delivery plan, each with its bookmark. If the user asked for PRs, push every bookmark by name (`jj git push -b <b1> -b <b2> ...`) and open one PR per bookmark, bottom-up, each based on the bookmark below it (the bottom one on trunk), then follow [gh-stack-link](../gh-stack-link/SKILL.md) and [watch-ci](../watch-ci/SKILL.md). Otherwise, resolve each ticket the way the issue tracker closes work, and report the stack's bookmarks bottom to top with the tickets each holds. Push nothing the user didn't ask for.

9. If this run created workspaces, list them and ask the user before removing them. On approval, remove each one with `jjwt -C <repo> remove <name>`.
