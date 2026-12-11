# Helpers shared by every policy file. No rules that decide anything live here.
#
# Input is the Claude Code PreToolUse hook payload, plus three fields the hook adds:
#   profile      agent profile name, e.g. "worker"
#   project_dir  the agent's worktree ($CLAUDE_PROJECT_DIR)
#   workspace    the shared planning folder (issues/, tasks/, ...)
package agentic.lib

import rego.v1

tool := input.tool_name

write_tools := {"Edit", "Write", "NotebookEdit"}

is_write if tool in write_tools

is_read if tool == "Read"

is_bash if tool == "Bash"

command := input.tool_input.command if is_bash

# --- paths -----------------------------------------------------------------

raw_path := input.tool_input.file_path

raw_path := input.tool_input.notebook_path if not input.tool_input.file_path

path := raw_path if startswith(raw_path, "/")

path := concat("/", [input.project_dir, raw_path]) if not startswith(raw_path, "/")

# Paths we refuse to reason about. Claude Code normally sends absolute paths.
ambiguous_path if contains(raw_path, "/../")

ambiguous_path if endswith(raw_path, "/..")

ambiguous_path if startswith(raw_path, "../")

ambiguous_path if startswith(raw_path, "~")

under(p, dir) if p == trim_right(dir, "/")

under(p, dir) if startswith(p, concat("", [trim_right(dir, "/"), "/"]))

ws(sub) := concat("/", [input.workspace, sub])

# --- shell -----------------------------------------------------------------

# Regex match on the whole Bash command string. String matching can be bypassed
# (aliases, eval, scripts); the OS sandbox is the hard boundary, this is a tripwire.
cmd(pattern) if regex.match(pattern, command)

# --- wrappers ----------------------------------------------------------------

# The agentic-* wrappers in bin/ are the only commands that run outside the OS
# sandbox. Each must be the whole command, with arguments of this shape, so
# nothing can be chained to it, piped into it or set in its environment.
task_id := `[a-z0-9][a-z0-9_-]{0,62}`

wrapper_args := {
	"agentic-spawn": sprintf(`(worker|security-auditor|complexity-auditor) %s`, [task_id]),
	"agentic-push": task_id,
	"agentic-pr": sprintf(`(create|state) %s`, [task_id]),
	"agentic-cleanup": task_id,
	"agentic-issue": `(create [0-9]{1,6}|view [0-9]{1,7}|list)`,
}

uses_wrapper(w) if cmd(sprintf(`(^|[^A-Za-z0-9_-])%s([^A-Za-z0-9_-]|$)`, [w]))

wrapper_call(w) if cmd(sprintf(`^\s*%s %s\s*$`, [w, wrapper_args[w]]))

# --- secrets ---------------------------------------------------------------

# File paths that hold credentials. Each pattern is matched against the absolute path.
secret_path_patterns := {
	`(^|/)\.env(\.[^/]*)?$`, # .env, .env.local, ...
	`(^|/)\.netrc$`,
	`(^|/)\.pypirc$`,
	`(^|/)id_(rsa|dsa|ecdsa|ed25519)[^/]*$`, # ssh private keys
	`\.(pem|key|p12|pfx)$`, # certificates and keys
	`/\.ssh/`,
	`/\.aws/`,
	`/\.gnupg/`,
	`/\.docker/`,
	`/\.kube/`,
	`/\.config/gh/`,
	`/\.config/gcloud/`,
	`/\.claude/\.credentials`,
}

# Templates that look like secrets but aren't, e.g. .env.example.
secret_example_pattern := `\.(example|sample|template)$`

is_secret_path(p) if {
	some pattern in secret_path_patterns
	regex.match(pattern, p)
	not regex.match(secret_example_pattern, p)
}

# The same secrets, as they appear inside a shell command.
secret_cmd_patterns := {
	`(^|[\s'"=:/])\.env(\s|$|['";|&])`, # .env as a word, not .envrc or foo.environment
	`(^|[\s'"=:/])\.netrc\b`,
	`id_(rsa|dsa|ecdsa|ed25519)`,
	`\.ssh/`,
	`\.aws/(credentials|config)`,
	`\.config/gh/`,
	`\.config/gcloud/`,
	`\.claude/\.credentials`,
}

is_secret_cmd if {
	some pattern in secret_cmd_patterns
	cmd(pattern)
}
