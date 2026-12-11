# Entry point. The hook evaluates data.agentic.main.response.
#
# Each profile lives in data.agentic.profiles.<name> ("-" becomes "_") and exports:
#   name           the profile name, as passed by the hook
#   writable_dirs  absolute dirs the file tools may write under
#   deny, ask      sets of reasons
package agentic.main

import rego.v1

import data.agentic.lib

profile := data.agentic.profiles[replace(input.profile, "-", "_")]

known_profile if profile.name == input.profile

deny contains msg if {
	not known_profile
	msg := sprintf("unknown agent profile %q", [input.profile])
}

deny contains msg if some msg in data.agentic.common.deny

deny contains msg if some msg in profile.deny

deny contains msg if {
	known_profile
	lib.is_write
	not lib.ambiguous_path
	not writable
	msg := sprintf("%s may not write %s", [input.profile, lib.path])
}

writable if {
	some dir in profile.writable_dirs
	lib.under(lib.path, dir)
}

ask contains msg if some msg in data.agentic.common.ask

ask contains msg if some msg in profile.ask

# --- hook output -----------------------------------------------------------

default response := {}

response := out("deny", deny) if count(deny) > 0

response := out("ask", ask) if {
	count(deny) == 0
	count(ask) > 0
}

out(decision, reasons) := {"hookSpecificOutput": {
	"hookEventName": "PreToolUse",
	"permissionDecision": decision,
	"permissionDecisionReason": concat("; ", sort(reasons)),
}}
