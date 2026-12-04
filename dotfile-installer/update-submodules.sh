#!/bin/bash
# Bring every public submodule to the latest commit of the branch it tracks
# (`branch` in .gitmodules). Submodules are not pinned: `ignore = all` makes
# this repo disregard their recorded commits. Local commits inside a
# submodule are kept (--merge). Private submodules (update = none) need the
# private git mapping and are handled by bootstrap.sh's private step.

set -uo pipefail

DOTFILES_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

paths=()
while read -r key path; do
  if [[ "$(git -C "$DOTFILES_ROOT" config -f .gitmodules --get "${key%.path}.update")" == "none" ]]; then
    continue
  fi
  paths+=("$path")
done < <(git -C "$DOTFILES_ROOT" config -f .gitmodules --get-regexp '\.path$')

# Name the paths explicitly: a command-line --merge would otherwise override
# update = none and try to fetch private submodules too.
git -C "$DOTFILES_ROOT" submodule update --init --remote --merge --recursive -- "${paths[@]}"
