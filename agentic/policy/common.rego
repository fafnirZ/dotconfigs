# Rules that apply to every agent profile.
package agentic.common

import rego.v1

import data.agentic.lib

# --- files -----------------------------------------------------------------

deny contains msg if {
	lib.tool in (lib.write_tools | {"Read"})
	lib.is_secret_path(lib.path)
	msg := sprintf("secret file: %s", [lib.path])
}

deny contains msg if {
	lib.is_write
	lib.ambiguous_path
	msg := sprintf("path must be absolute and normalised: %s", [lib.raw_path])
}

deny contains msg if {
	lib.is_write
	regex.match(`/\.git(/|$)`, lib.path)
	msg := "git internals are not edited directly"
}

deny contains msg if {
	lib.is_write
	contains(lib.path, "/.claude/")
	msg := "Claude Code config is generated; ask the user to change it"
}

# --- shell -----------------------------------------------------------------

deny contains "secret file referenced in shell command" if {
	lib.is_secret_cmd
}

deny contains "sudo is not available to agents" if {
	lib.cmd(`(^|[\s;&|(])sudo\s`)
}

deny contains "recursive delete of /, ~, $HOME or a parent dir" if {
	lib.cmd(`\brm\s+(-\S+\s+)*(/|~/?|\$HOME/?|\.\./?)\*?(\s|;|&|\||$)`)
}

deny contains "force push" if {
	lib.cmd(`\bgit\b.*\bpush\b.*(\s--force(-with-lease)?\b|\s-[a-zA-Z]*f\b|\s\+\S)`)
}

deny contains "push to a protected branch" if {
	lib.cmd(`\bgit\b.*\bpush\b.*[\s:](main|master|trunk|release\S*)(\s|$)`)
}

deny contains "skipping git hooks" if {
	lib.cmd(`\bgit\b.*\s--no-verify\b`)
}

deny contains "agents never merge pull requests" if {
	lib.cmd(`\bgh\s+pr\s+merge\b`)
}

deny contains "destructive gh command" if {
	lib.cmd(`\bgh\s+(repo\s+(delete|archive|rename)|release\s+delete|secret|auth)\b`)
}

deny contains "piping a download into a shell" if {
	lib.cmd(`\b(curl|wget)\b[^|]*\|\s*(sudo\s+)?(ba|z|da)?sh\b`)
}

deny contains "global git config" if {
	lib.cmd(`\bgit\s+config\s+(--global|--system)\b`)
}

deny contains "Claude Code config is generated; ask the user to change it" if {
	lib.cmd(`\.claude/(settings[^/\s]*\.json|hooks/|agents/)`)
	lib.cmd(`(>|\btee\b|\bsed\s+-\S*i|\bperl\s+-\S*i|\bmv\b|\bcp\b|\brm\b|\bchmod\b|\bln\b|\btruncate\b)`)
}

deny contains msg if {
	some w, args in lib.wrapper_args
	lib.uses_wrapper(w)
	not lib.wrapper_call(w)
	msg := sprintf("run %s alone, as: %s %s", [w, w, args])
}

ask contains "discards work" if {
	lib.cmd(`\bgit\s+(reset\s+--hard|clean\s+-\S*f|branch\s+-D|stash\s+(drop|clear)|checkout\s+--\s|restore\s)`)
}

ask contains "visible on GitHub" if {
	lib.cmd(`\bgh\s+(issue|pr)\s+(create|edit|close|reopen|comment|review)\b`)
}
