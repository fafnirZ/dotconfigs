# Shared by the agentic-* wrappers in this folder. Sourced, not run.
#
# The wrappers are the only commands agents may run outside the Claude Code
# sandbox, with arguments an agent chose. So they trust nothing an agent can
# change:
#   - arguments must match fixed patterns;
#   - the repository comes from $AGENTIC_WORKSPACE and must be listed in the
#     registry, which agents can't write;
#   - git runs with hooks off, and only after the repository's own config passes
#     an allowlist, because config can name programs git would run;
#   - pushes and GitHub calls go to the remote recorded in the registry.
set -euo pipefail

AGENTIC_HOME="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd -P)"
REGISTRY="$HOME/.config/agentic/repos" # lines: <repo root><TAB><push url>
TRUSTED_BASE="main"                    # branch whose Claude config agents may start with
ID_RE='^[a-z0-9][a-z0-9_-]{0,62}$'

die() {
	printf '%s: %s\n' "${0##*/}" "$*" >&2
	exit 1
}

# Environment that could redirect git or gh.
unset GH_REPO GH_HOST
for v in $(compgen -e | grep '^GIT_' || true); do unset "$v"; done

check_id() { [[ $1 =~ $ID_RE ]] || die "bad task id: $1"; }

# Sets WS, REPO, BARE and PUSH_URL for the registered repo that owns $AGENTIC_WORKSPACE.
load_repo() {
	WS="${AGENTIC_WORKSPACE:-}"
	[[ $WS == /*/.agentic ]] || die "AGENTIC_WORKSPACE must be <repo>/.agentic, got '$WS'"
	REPO="${WS%/.agentic}"
	BARE="$REPO/.bare"
	PUSH_URL=""
	[[ -r $REGISTRY ]] || die "no registry at $REGISTRY; see agentic/README.md"
	local root url
	while IFS=$'\t' read -r root url; do
		if [[ $root == "$REPO" ]]; then PUSH_URL="$url"; fi
	done <"$REGISTRY"
	[[ -n $PUSH_URL ]] || die "$REPO is not registered in $REGISTRY"
}

# owner/name of the registered remote.
github_repo() {
	[[ $PUSH_URL =~ github\.com[:/]([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+)$ ]] || die "not a GitHub remote: $PUSH_URL"
	printf '%s\n' "${BASH_REMATCH[1]%.git}"
}

# Repository config keys git may see. Anything else (hooksPath, sshCommand,
# fsmonitor, credential helpers, url rewrites, includes, ...) can run a program
# or redirect a push, so the wrappers refuse to run git at all. Global and system
# config are yours and are not checked.
GIT_KEYS_RE='^(core\.(repositoryformatversion|filemode|bare|logallrefupdates|ignorecase|precomposeunicode|symlinks)|extensions\.(worktreeconfig|objectformat)|remote\.origin\.(url|fetch)|branch\..+\.(remote|merge)|user\.(name|email))$'

# git -C <dir> <args...>, with hooks off, after checking the config git would read there.
safe_git() {
	local dir="$1" keys key bad=""
	shift
	keys="$(git -C "$dir" config --local --list --name-only && git -C "$dir" config --worktree --list --name-only)" ||
		die "can't read git config in $dir"
	while read -r key; do
		[[ -z $key || $key =~ $GIT_KEYS_RE ]] || bad="$bad $key"
	done <<<"$keys"
	[[ -z $bad ]] || die "refusing: git config in $dir has keys outside the allowlist:$bad"
	git -c core.hooksPath=/dev/null -c core.fsmonitor=false -C "$dir" "$@"
}

# Base branch from the task's front matter; main if unset.
task_base() {
	local base
	base="$(sed -n 's/^base:[[:space:]]*\([^[:space:]#]*\).*/\1/p' "$WS/tasks/$1/task.md" | head -n1)"
	base="${base:-main}"
	[[ $base =~ ^[A-Za-z0-9][A-Za-z0-9._/-]*$ && $base != *..* ]] || die "bad base branch in task $1: $base"
	printf '%s\n' "$base"
}

# The profile's settings, rendered from its template the same way setup does.
render_profile() {
	sed -e "s#{{WORKSPACE}}#$WS#g" -e "s#{{AGENTIC_HOME}}#$AGENTIC_HOME#g" "$AGENTIC_HOME/agent/$1/settings.json"
}
