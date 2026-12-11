# Agent workspace

Shared planning folder for every agent working on one repository. It sits next to the worktrees, outside any of them, so every agent sees the same files without merging:

```
<repo>/
  .bare/
  main/                worktree
  agent-t1-login/      worktree per task
  .agentic/            this folder ($AGENTIC_WORKSPACE)
    README.md
    profiles/          rendered settings per agent (read-only to agents)
    issues/
    decisions/
    designs/
    tasks/
    learnings/
```

## Who writes what

| Folder | Written by | Holds |
|---|---|---|
| `issues/` | architect; delegator updates `status` | What to build and why |
| `decisions/` | architect | Choices between alternatives, and why |
| `designs/` | architect | How to build something, when an issue needs more than its own body |
| `tasks/` | delegator; workers update their own; auditors add `audit-*.md` | One branch, one reviewable change |
| `learnings/` | everyone | Facts about the codebase or the process that a later agent would otherwise rediscover |

## Issues: `issues/NNNN-slug.md`

```markdown
---
id: 0007
title: Rate-limit login attempts
status: draft            # draft | ready | in-progress | done | dropped
depends_on: [0004]
decisions: [0003]
---

## Problem
## Scope
## Non-goals
## Acceptance criteria
- [ ] Checkable statement
## Notes
Likely files and areas, open questions.
```

`ready` means the user has agreed with the scope, and a worker could build it without asking.

## Decisions: `decisions/NNNN-slug.md`

```markdown
---
id: 0003
title: Store rate-limit counters in Redis
status: accepted         # proposed | accepted | superseded
superseded_by:
---

## Context
## Options
## Decision
## Consequences
```

## Tasks: `tasks/<task-id>/task.md`

Task ids are short slugs, for example `t1-login-ratelimit`. The branch is `agent/<task-id>`.

```markdown
---
id: t1-login-ratelimit
issue: 0007
status: todo             # todo | in-progress | blocked | review | done
owner:                   # worker session / tmux window
branch: agent/t1-login-ratelimit
base: main
depends_on: []
---

## Goal
## Acceptance criteria
- [ ] ...
## Checks
Commands the worker must run, e.g. `make test`.
## Questions
Worker writes here when blocked; delegator answers inline.
## Progress
Worker's summary at `review`: what changed, how it was verified, what was left out.
## Notes
```

## Audits: `tasks/<task-id>/audit-<kind>.md`

```markdown
---
task: t1-login-ratelimit
auditor: security        # security | complexity
commit: <sha reviewed>
verdict: pass            # pass | changes-requested
---

## Findings
### [blocking] path/to/file.go:42: short title
What is wrong, why it matters, the fix.
```

## Learnings: `learnings/<topic>.md`

Short, dated bullets under a topic heading. Add facts, not narration. Remove a bullet once it stops being true.

## Starting an agent

With the rendered profiles in place and the repository registered (see `agentic/README.md`):

```sh
agentic-spawn worker <task-id>              # worktree agent-<task-id> on branch agent/<task-id>
agentic-spawn security-auditor <task-id>    # detached worktree audit-<task-id>-security
agentic-spawn complexity-auditor <task-id>  # detached worktree audit-<task-id>-complexity
```

Each opens a tmux window in the current session. The agent gets its rendered profile and no project settings or MCP servers.

| Command | Does |
|---|---|
| `agentic-push <task-id>` | Pushes `agent/<task-id>` to the registered remote. Never forced; git hooks off |
| `agentic-pr create <task-id>` | Opens a pull request from `tasks/<task-id>/pr.md` (`# Title` on line 1, then the body) |
| `agentic-pr state <task-id>` | Prints `OPEN`, `CLOSED` or `MERGED` |
| `agentic-cleanup <task-id>` | Removes the task's worktrees once its pull request is merged or closed |
| `agentic-issue create\|view\|list` | GitHub issues, for the architect |
