# agent

- Agent: Claude Code
- Governance: git worktrees, one per agent
- Multiplexing: tmux
- Sandbox: Claude Code sandbox, plus an OPA (Rego) policy run as a `PreToolUse` hook

See [docs/isolation.md](docs/isolation.md) for why.

## Profiles

| Profile | Role | Model | Effort | Writes | Mode |
|---|---|---|---|---|---|
| `architect` | The agent the user talks to. Turns ideas into issues, designs and decisions; asks questions to remove ambiguity | `claude-opus-5-5` | high | `issues/`, `designs/`, `decisions/`, `learnings/` | interactive |
| `delegator` | Splits ready issues into tasks, starts workers and auditors, pushes `agent/*` branches, opens PRs. Never merges | `claude-opus-5-5` | medium | `tasks/`, issue status, `learnings/` | interactive |
| `worker` | Implements one task in its own worktree, commits, reports in the task file | `claude-opus-5-5` | xhigh | its worktree, `tasks/`, `learnings/` | unattended |
| `complexity-auditor` | Reviews a task branch for unneeded complexity | `claude-opus-5-5` | high | `tasks/*/audit-*.md` | unattended |
| `security-auditor` | Reviews a task branch for vulnerabilities | `claude-opus-5-5` | high | `tasks/*/audit-*.md` | unattended |

Every profile starts on Opus 5.5. Effort is the first setting to tune. Cheaper or stronger options, if you want them:

- `claude-sonnet-5-5` for the delegator and the complexity auditor, which do less deep reasoning.
- `claude-fable-5-2` for the architect on hard design work. It costs about twice as much as Opus.

## Layout

```
agent/<profile>/
  agent.md          Claude Code agent definition: model, effort, tools, instructions
  settings.json     template: permissions, sandbox, hook (placeholders: {{WORKSPACE}}, {{AGENTIC_HOME}})
policy/
  main.rego         entry point: data.agentic.main.response
  lib.rego          helpers (paths, shell matching, secret patterns)
  common.rego       rules for every profile
  profiles/*.rego   per-profile rules and writable dirs
  test/             table of tool calls and the expected decision
hooks/
  opa-pretooluse.sh runs OPA on each tool call; fails closed
workspace/
  README.md         copied into <repo>/.agentic/: folder layout and file formats
```

The `.agentic/` workspace layout, with the formats for issues, decisions, designs, tasks and learnings, is described in [workspace/README.md](workspace/README.md).

## Enforcement

Each tool call goes through three layers, in this order:

1. Static rules in `settings.json`: `permissions` deny/ask/allow.
2. The OPA hook (`policy/`) decides deny, ask, or no opinion. A deny always wins. Each profile only writes under its `writable_dirs`. Rules shared by all profiles cover secrets, force pushes, protected branches, `--no-verify`, merging, and edits to Claude Code config.
3. The OS sandbox: Bash can write only to the worktree and the profile's workspace folders, reach only the allowed domains, and has credentials hidden.

The policy matches shell commands by text, so it can be bypassed. The sandbox is the hard boundary. The hook catches agent mistakes early and gives a clear reason.

The hook needs `opa` and `jq` on `PATH`. Without them it denies every call.

## Setup (manual until the compile step exists)

```sh
AGENTIC_HOME=~/dev/dotconfigs/agentic
REPO=~/src/myrepo                  # bare-repo layout from bash/git_worktree_clone.sh
WS="$REPO/.agentic"

# agent definitions, available everywhere
mkdir -p ~/.claude/agents
for a in "$AGENTIC_HOME"/agent/*/; do ln -sf "$a/agent.md" ~/.claude/agents/"$(basename "$a")".md; done

# workspace + rendered profiles (read-only)
mkdir -p "$WS"/{issues,decisions,designs,tasks,learnings,profiles}
cp "$AGENTIC_HOME/workspace/README.md" "$WS/"
for a in "$AGENTIC_HOME"/agent/*/; do
  n=$(basename "$a")
  sed -e "s#{{WORKSPACE}}#$WS#g" -e "s#{{AGENTIC_HOME}}#$AGENTIC_HOME#g" "$a/settings.json" > "$WS/profiles/$n.json"
done
chmod a-w "$WS"/profiles/*.json

# talk to the architect from the main worktree
cd "$REPO/main" && claude --settings "$WS/profiles/architect.json"
```

Test the policy: `opa test -v policy/`.
