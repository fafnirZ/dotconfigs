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
| `delegator` | Splits ready issues into tasks, starts workers and auditors, pushes `agent/*` branches, opens PRs. Never merges | `claude-sonnet-5-5` | medium | `tasks/`, issue status, `learnings/` | interactive |
| `worker` | Implements one task in its own worktree, commits, reports in the task file | `claude-opus-5-5` | medium | its worktree, `tasks/`, `learnings/` | unattended |
| `complexity-auditor` | Reviews a task branch for unneeded complexity | `claude-opus-5-5` | high | `tasks/*/audit-*.md` | unattended |
| `security-auditor` | Reviews a task branch for vulnerabilities | `claude-opus-5-5` | high | `tasks/*/audit-*.md` | unattended |

The delegator runs on Sonnet 5.5 and the rest on Opus 5.5. No profile uses `xhigh` or `max`. Other options, if you want them:

- `claude-sonnet-5-5` for the complexity auditor, which does less deep reasoning.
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
bin/
  agentic-*         wrappers: the only commands that run outside the sandbox
  lib.sh            their shared checks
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

### Wrappers

Starting agents, pushing, and reaching GitHub need your credentials or the tmux server, which the sandbox blocks. The only way to do them is through the `agentic-*` wrappers in `bin/`. They're the only `excludedCommands`, and only the profiles that need them allow them: the delegator gets `agentic-spawn`, `agentic-push`, `agentic-pr` and `agentic-cleanup`, and the architect gets `agentic-issue`. Plain `gh`, `git push`, `git worktree` and `tmux` stay sandboxed, and the policy denies them with a pointer to the wrapper.

The wrappers run with arguments an agent chose, so:

- The policy denies any command that uses a wrapper unless the wrapper is the whole command and its arguments have the expected shape. Nothing can be chained or prefixed onto it.
- Each wrapper checks its arguments again. It acts only on the repository in `$AGENTIC_WORKSPACE`, and only if that repository is listed in `~/.config/agentic/repos`. Pushes and GitHub calls go to the remote recorded there.
- Git runs with hooks off. It runs only when the repository's own config has nothing outside a short allowlist in `bin/lib.sh` (`core.hooksPath`, `core.sshCommand`, credential helpers, `url.*`, includes and the like are refused). Extend the allowlist if your repository needs more.
- `agentic-spawn` starts Claude with the rendered profile only (`--setting-sources user --strict-mcp-config`). It refuses if that profile no longer matches its template, or if the worktree differs from `main` under `.claude/` or `.mcp.json`.

The hook needs `opa` and `jq` on `PATH`. Without them it denies every call.

## Setup (manual until the compile step exists)

```sh
AGENTIC_HOME=$(cd ~/dev/dotconfigs/agentic && pwd -P)   # physical path: agentic-spawn compares rendered profiles
REPO=~/src/myrepo                  # bare-repo layout from bash/git_worktree_clone.sh
WS="$REPO/.agentic"

# agent definitions, available everywhere
mkdir -p ~/.claude/agents
for a in "$AGENTIC_HOME"/agent/*/; do ln -sf "$a/agent.md" ~/.claude/agents/"$(basename "$a")".md; done

# wrappers, on PATH (needs bash, git, gh and tmux)
mkdir -p ~/.local/bin
for f in "$AGENTIC_HOME"/bin/agentic-*; do ln -sf "$f" ~/.local/bin/; done

# register the repo: the wrappers act only on registered repos, and push to the URL recorded here
mkdir -p ~/.config/agentic
printf '%s\t%s\n' "$REPO" "$(git -C "$REPO/.bare" remote get-url origin)" >> ~/.config/agentic/repos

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
