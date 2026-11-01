# Skill mechanics

The skill-specific branch of [`writing-for-agents`](SKILL.md): what changes when the document is a Pi skill, including frontmatter, invocation, cross-skill loading, and router skills. Everything else about writing it is in `SKILL.md`.

## Invocation

Pi has two invocation modes:

- A **model-invoked** skill keeps a routing `description`, so Pi can select it automatically when the user's request matches. It is also available explicitly as `/skill:<name>`. Omit `disable-model-invocation`, and make the description state what the skill does and the distinct request branches that should trigger it.
- A **user-invoked** skill sets `disable-model-invocation: true`. Pi still registers `/skill:<name>`, but the model will not select it automatically. Keep the description as a concise human-facing summary.

Pick model invocation only when the agent should reach the skill without the user naming it. If it should run only by hand, disable model invocation.

## Loading another skill

A skill can explicitly load another skill by linking to its `SKILL.md` with a relative path, for example `[tdd](../tdd/SKILL.md)`, and instructing the agent to read and follow it. This works even when the target skill disables model invocation. Use relative links so the skill remains portable.

When a shared reference is not itself a workflow, put it in a plain sibling file and link to that file instead of making it a skill.

## Splitting by invocation

Split off a model-invoked skill when it has a distinct trigger that should route independently, or when several workflows should explicitly load the same behavior. Every model-invoked skill adds its name and description to the startup context, so independent routing must earn that cost.

## Router skills

When user-invoked skills multiply past what the user can remember, make a user-invoked router skill. The router names the available workflows, explains when each applies, and can explicitly load the selected skill through a relative `SKILL.md` link. The user remembers one `/skill:<router>` command while the router handles the next choice.
