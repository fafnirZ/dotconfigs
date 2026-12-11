#!/bin/bash
# Clone a repo into a worktree-friendly layout:
#
#   <dir>/
#     .bare/        bare repository
#     .git          file pointing at .bare
#     <default>/    worktree for the default branch (e.g. main)
#
# Usage: git_worktree_clone.sh <repo-url> [dir]

set -euo pipefail

usage() {
  echo "Usage: $(basename "$0") <repo-url> [dir]" >&2
  exit 1
}

[[ $# -ge 1 && $# -le 2 ]] || usage

url="$1"
dir="${2:-$(basename "${url%/}" .git)}"

if [[ -e "$dir" ]]; then
  echo "Error: '$dir' already exists" >&2
  exit 1
fi

mkdir -p "$dir"
cd "$dir"

git clone --bare "$url" .bare
echo "gitdir: ./.bare" >.git

# Bare clones don't set up remote-tracking refs; fix that so fetch/pull work.
git config remote.origin.fetch "+refs/heads/*:refs/remotes/origin/*"
git fetch origin

default_branch="$(git symbolic-ref --short HEAD)"

git worktree add "$default_branch" "$default_branch"
git -C "$default_branch" branch --set-upstream-to="origin/$default_branch"

echo
echo "Cloned into $(pwd)"
echo "Default worktree: $(pwd)/$default_branch"
echo "Add more with: git worktree add <path> <branch>"
