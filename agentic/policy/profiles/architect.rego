# architect: the user-facing agent. Shapes work into issues, designs and decisions.
# Writes planning files only; never touches code or git history.
package agentic.profiles.architect

import rego.v1

import data.agentic.lib

name := "architect"

writable_dirs := {
	lib.ws("issues"),
	lib.ws("designs"),
	lib.ws("decisions"),
	lib.ws("learnings"),
}

deny contains "architect does not change git history" if {
	lib.cmd(`\bgit\s+(commit|push|merge|rebase|cherry-pick|am|apply|tag|reset|worktree)\b`)
}

deny contains "architect does not start agents; hand ready issues to the delegator" if {
	lib.cmd(`(^|[\s;&|(])(tmux|claude)(\s|$)`)
}

wrappers := {"agentic-issue"}

deny contains "use agentic-issue for GitHub issues" if {
	lib.cmd(`\bgh\s`)
}

ask contains "opens an issue, visible on GitHub" if {
	lib.wrapper_call("agentic-issue")
	lib.cmd(`^\s*agentic-issue create\b`)
}
