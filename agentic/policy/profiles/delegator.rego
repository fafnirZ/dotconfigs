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

wrappers := {"agentic-spawn", "agentic-push", "agentic-pr", "agentic-cleanup"}

deny contains "push with agentic-push <task-id>" if {
	lib.cmd(`\bgit\b.*\bpush\b`)
}

deny contains "start agents with agentic-spawn <profile> <task-id>" if {
	lib.cmd(`(^|[\s;&|(])(tmux|claude)(\s|$)`)
}

deny contains "manage worktrees with agentic-spawn and agentic-cleanup" if {
	lib.cmd(`\bgit\s+worktree\s+(add|remove|prune|move)\b`)
}

deny contains "use agentic-pr for pull requests" if {
	lib.cmd(`\bgh\s`)
}

ask contains "opens a pull request, visible on GitHub" if {
	lib.wrapper_call("agentic-pr")
	lib.cmd(`^\s*agentic-pr create\b`)
}

ask contains "removes a task's worktrees" if {
	lib.wrapper_call("agentic-cleanup")
}

ask contains "deletes a branch" if {
	lib.cmd(`\bgit\s+(branch\s+-d|push\s+\S+\s+--delete)\b`)
}
