#!/usr/bin/env bash
# Claude Code PreToolUse hook: evaluates agentic/policy with OPA for one profile.
#
# Usage (settings.json): opa-pretooluse.sh <profile>
#
# Adds profile, project_dir and workspace to the hook input, evaluates
# data.agentic.main.response, and prints it. Prints nothing when the policy has
# no opinion, so static permission rules decide. Fails closed: any error denies.
set -uo pipefail

profile="${1:-}"
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
policy_dir="${AGENTIC_POLICY_DIR:-$here/../policy}"
project_dir="${CLAUDE_PROJECT_DIR:-$PWD}"
workspace="${AGENTIC_WORKSPACE:-$(dirname "$project_dir")/.agentic}"

deny() {
  jq -cn --arg r "agentic policy hook: $1" \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
  exit 0
}

[[ -n "$profile" ]] || deny "no profile given"
command -v jq >/dev/null || { echo "agentic policy hook: jq not installed" >&2; exit 2; }
command -v opa >/dev/null || deny "opa not installed"

input="$(jq -c --arg p "$profile" --arg pd "$project_dir" --arg ws "$workspace" \
  '. + {profile: $p, project_dir: $pd, workspace: $ws}')" || deny "could not read hook input"

out="$(printf '%s' "$input" | opa eval --stdin-input --format raw \
  --data "$policy_dir" --ignore test 'data.agentic.main.response')" || deny "opa eval failed"

[[ -z "$out" || "$out" == "{}" ]] && exit 0
printf '%s\n' "$out"
