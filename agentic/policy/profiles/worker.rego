# worker: implements one task inside its own worktree and commits to its branch.
package agentic.profiles.worker

import rego.v1

import data.agentic.lib

name := "worker"

writable_dirs := {
	input.project_dir,
	lib.ws("tasks"),
	lib.ws("learnings"),
}

deny contains "workers commit only; the delegator pushes" if {
	lib.cmd(`\bgit\b.*\bpush\b`)
}

deny contains "workers stay on their assigned branch" if {
	lib.cmd(`\bgit\s+(switch|checkout\s+-[bB]|branch\s+-[mM]|worktree)\b`)
}

deny contains "workers do not use gh; report in the task file" if {
	lib.cmd(`\bgh\s`)
}

deny contains "workers do not start other agents" if {
	lib.cmd(`(^|[\s;&|(])(tmux|claude)(\s|$)`)
}

ask contains "adds a dependency" if {
	lib.cmd(`\b(npm|pnpm|yarn|bun)\s+(add|install|i)\s+[^-\s]`)
}

ask contains "adds a dependency" if {
	lib.cmd(`\b(pip|pip3|uv\s+pip)\s+install\b|\b(uv|poetry)\s+add\b|\bcargo\s+add\b|\bgo\s+get\b`)
}
