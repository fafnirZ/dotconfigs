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

# --- secrets ---------------------------------------------------------------

secret_path_re := `(^|/)(\.env(\.[^/]*)?|\.netrc|\.pypirc|id_(rsa|dsa|ecdsa|ed25519)[^/]*|[^/]+\.(pem|key|p12|pfx))$|/\.(ssh|aws|gnupg|docker|kube)/|/\.config/(gh|gcloud)/|/\.claude/\.credentials`

secret_example_re := `\.(example|sample|template)$`

is_secret_path(p) if {
	regex.match(secret_path_re, p)
	not regex.match(secret_example_re, p)
}

secret_cmd_re := `(^|[\s'"=:/])\.env(\s|$|['";|&])|id_(rsa|dsa|ecdsa|ed25519)|\.ssh/|\.aws/(credentials|config)|\.config/gh/|\.netrc|\.claude/\.credentials`
