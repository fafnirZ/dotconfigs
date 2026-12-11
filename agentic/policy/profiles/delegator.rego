# delegator: turns ready issues into tasks, starts workers and auditors in their
# own worktrees, tracks progress, pushes agent branches and opens PRs.
package agentic.profiles.delegator

import rego.v1

import data.agentic.lib

name := "delegator"

writable_dirs := {
	lib.ws("tasks"),
	lib.ws("issues"),
	lib.ws("learnings"),
}

deny contains "delegator does not write code; assign a worker" if {
	lib.cmd(`\bgit\s+(commit|merge|rebase|cherry-pick|am|apply)\b`)
}

deny contains "delegator only pushes agent/* branches" if {
	lib.cmd(`\bgit\b.*\bpush\b`)
	not lib.cmd(`^\s*git\s+push(\s+(-u|--set-upstream))?\s+origin\s+agent/[A-Za-z0-9._/-]+\s*$`)
}

ask contains "removes a worktree" if {
	lib.cmd(`\bgit\s+worktree\s+(remove|prune)\b`)
}

ask contains "deletes a branch" if {
	lib.cmd(`\bgit\s+(branch\s+-d|push\s+\S+\s+--delete)\b`)
}
