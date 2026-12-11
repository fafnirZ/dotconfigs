# Rules shared by the read-only auditors. Not a profile on its own.
package agentic.profiles.auditor

import rego.v1

import data.agentic.lib

writable_dirs := {
	lib.ws("tasks"),
	lib.ws("learnings"),
}

deny contains "auditors write only audit-*.md reports in tasks/" if {
	lib.is_write
	lib.under(lib.path, lib.ws("tasks"))
	not regex.match(`/audit-[a-z-]+\.md$`, lib.path)
}

deny contains "auditors are read-only on the repository" if {
	lib.cmd(`\bgit\s+(commit|push|merge|rebase|reset|checkout|switch|stash|cherry-pick|am|apply|restore|clean|tag|worktree)\b`)
}

deny contains "auditors do not install packages" if {
	lib.cmd(`\b(npm|pnpm|yarn|bun)\s+(add|install|i|ci)\b|\b(pip|pip3)\s+install\b|\b(uv|poetry|cargo)\s+add\b|\bgo\s+(get|install)\b`)
}

deny contains "auditors do not use gh; write the report" if {
	lib.cmd(`\bgh\s`)
}

deny contains "auditors do not start other agents" if {
	lib.cmd(`(^|[\s;&|(])(tmux|claude)(\s|$)`)
}
