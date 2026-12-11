# agent

- Agent: Claude (assumed)
- Isolation: strands-agent/box, with various policies
  - Auth: OAuth token (subscription) or API token
  - Wrapper script reads an AES-encrypted secret from a path set in an env var
  - Prompts interactively for the passkey to decrypt it
- Governance: git worktrees, one per agent
- Multiplexing: tmux
