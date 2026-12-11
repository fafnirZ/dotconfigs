# Agent isolation

## Context

- Agent: Claude Code
- Primary host: WSL2 (not macOS)
- Agents run in parallel, one git worktree each, multiplexed with tmux
- Want: per-agent policies, enforced outside the agent

## Options considered

| Option | Mechanism | Verdict |
|---|---|---|
| Strands Box | Seatbelt (macOS) / namespaces (Linux) + Dogwood policy engine + credential gateway | Best model on paper. Developer preview; no confirmed x86_64 Linux or WSL support; AppArmor blocks user namespaces on Ubuntu 24.04+ |
| Claude Code `/sandbox` | bubblewrap on Linux/WSL2 | Stable, zero setup. Sandboxes Bash commands only; policy limited to paths and domains |
| Container / devcontainer + egress firewall | Docker/Podman | Stronger boundary, more friction with worktrees |
| gVisor (`runsc`) | User-space kernel under a container | Viable on WSL2 (real Linux kernel). Slower file I/O, some syscall gaps |
| VM (Lima, Tart, etc.) | Full VM | Strong, but heavy for per-worktree agents |
| Cloud sandbox | Remote | Doesn't fit local tmux + worktree flow |

### Notes

- Box's credential gateway keeps the real token out of the agent's environment. Everything else exposes the agent's own token to it.
- Box's Dogwood policies don't evaluate the harness's built-in file tools; Claude Code hooks do.
- Seatbelt-style sandboxes don't nest well: pick one OS layer per setup.

## Decision

Build a lightweight compilation layer that compiles policy into native Claude Code config.

```
policy.yaml ──compile──► <worktree>/.claude/settings.json   permissions, sandbox, hooks
                         <worktree>/.claude/hooks/*         runtime checks
                         proxy rules (later)                egress, credential injection
```

| Policy concern | Compiles to |
|---|---|
| Filesystem, network, tool allow/deny | `permissions` + `sandbox` in `settings.json` |
| Semantic rules | `PreToolUse` hooks (inline, OPA or Cedar) |
| Egress / credentials | Proxy config (deferred) |

### Why

- Gets a policy engine on WSL2 today, on stable native parts
- Per-worktree profiles map onto the existing worktree flow
- Hooks see every tool call, including file reads and edits
- Policy format stays agent-neutral, so it could later target Box/Dogwood

### Constraints

- Compile at worktree creation (`--profile <name>`)
- Generated config is read-only and unwritable from inside the sandbox
- Deterministic output with `--dry-run`, so policy changes are reviewable diffs
- Prefer static rules; hooks only for what static rules can't express
- Policy tests: a fixed set of tool calls that must be allowed or denied
- Keep the schema small: add fields only when a real case needs one

### Risks

- Matching shell command strings in hooks can be bypassed; the OS sandbox remains the hard boundary
- Claude-only; other agents aren't governed
- Agent can read its own token (no credential gateway until the proxy exists)

## Revisit when

- Strands Box ships x86_64 Linux or WSL support
