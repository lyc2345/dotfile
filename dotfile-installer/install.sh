#!/bin/bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
CONFIG_DIR="$HOME/.config"
LEGACY_CONFIG_LINK="$DOTFILES_ROOT/.config"

# shellcheck source=link-entries.sh
source "$SCRIPT_DIR/link-entries.sh"

# Where private repos live; `private:<name>.git` in .gitmodules resolves here.
# ~/Dropbox is the default on Linux and a symlink to CloudStorage on macOS.
PRIVATE_GIT_ROOT="${PRIVATE_GIT_ROOT:-$HOME/Dropbox/Mackup/local-git}"
PRIVATE_GITCONFIG="$DOTFILES_ROOT/git/private.gitconfig"

# Secrets never enter any git repo. They live in SECRETS_DIR and are linked to
# where tools expect them. Syncing is decided only by what ~/.secrets is: a
# symlink to SECRETS_SYNC_DIR (Dropbox) when that exists, else a local dir.
SECRETS_DIR="${SECRETS_DIR:-$HOME/.secrets}"
# When this exists, SECRETS_DIR is made a symlink to it (secrets sync via Dropbox)
SECRETS_SYNC_DIR="${SECRETS_SYNC_DIR:-$HOME/Dropbox/Mackup/secrets}"
secret_entries=(
  "ai.local|$HOME/.zsh/.ai.local"
  "aws|$HOME/.aws"
  "netrc|$HOME/.netrc"
  "ssh_config|$HOME/.ssh/config"
)

ensure_config_dir() {
  if [[ -L "$CONFIG_DIR" ]]; then
    local target
    target="$(readlink "$CONFIG_DIR")"

    if [[ "$target" == "$LEGACY_CONFIG_LINK" ]]; then
      unlink "$CONFIG_DIR"
      mkdir -p "$CONFIG_DIR"
      echo "replaced legacy ~/.config symlink with real directory"
      return
    fi

    echo "skip replacing linked ~/.config: $CONFIG_DIR -> $target"
    return
  fi

  if [[ -e "$CONFIG_DIR" && ! -d "$CONFIG_DIR" ]]; then
    echo "skip invalid ~/.config target: $CONFIG_DIR exists but is not a directory"
    return
  fi

  mkdir -p "$CONFIG_DIR"
}

ensure_config_dir

# Link source -> target unless doing so would clobber or misplace something.
link_path() {
  local source="$1"
  local target="$2"

  if [[ ! -e "$source" ]]; then
    echo "skip missing source: $source"
    return
  fi

  # An uninitialized submodule is an empty directory; don't link to it
  if [[ -d "$source" && -z "$(ls -A "$source")" ]]; then
    echo "skip empty source (uninitialized submodule?): $source"
    return
  fi

  # Guard against circular symlinks caused by $HOME pointing inside DOTFILES_ROOT
  if [[ "$target" == "$DOTFILES_ROOT"* ]]; then
    echo "skip dangerous target inside dotfiles root: $target"
    return
  fi

  # Guard against re-running over an existing symlink — ln -s would silently
  # place a new symlink inside the symlinked directory instead of failing
  if [[ -L "$target" ]]; then
    echo "symlink: '$target' exists"
    return
  fi

  # Never replace real files or directories; the user moves them deliberately
  if [[ -e "$target" ]]; then
    echo "skip real file or directory (move it away first): $target"
    return
  fi

  mkdir -p "$(dirname "$target")"
  ln -s "$source" "$target"
  echo "symlink src=$source to dst=$target..."
}

for entry in "${link_entries[@]}"; do
  link_path "$DOTFILES_ROOT/${entry%%|*}" "${entry#*|}"
done

ensure_secrets_dir() {
  # A first run before Dropbox synced leaves an empty local dir; swap it for
  # the synced one once that appears. Never merge a non-empty local dir.
  if [[ -d "$SECRETS_SYNC_DIR" && -d "$SECRETS_DIR" && ! -L "$SECRETS_DIR" ]]; then
    if [[ -z "$(ls -A "$SECRETS_DIR")" ]]; then
      rmdir "$SECRETS_DIR"
    else
      echo "secrets: $SECRETS_DIR is a local dir with content; move it into $SECRETS_SYNC_DIR to sync"
    fi
  fi

  if [[ ! -e "$SECRETS_DIR" && ! -L "$SECRETS_DIR" ]]; then
    if [[ -d "$SECRETS_SYNC_DIR" ]]; then
      ln -s "$SECRETS_SYNC_DIR" "$SECRETS_DIR"
      echo "secrets dir: $SECRETS_DIR -> $SECRETS_SYNC_DIR (synced)"
    else
      mkdir -m 700 "$SECRETS_DIR"
      echo "created secrets dir: $SECRETS_DIR (local, not synced)"
    fi
  fi
  chmod 700 "$SECRETS_DIR/"
}

# Link only the secrets that have been placed in SECRETS_DIR; tighten their
# permissions first since some tools (ssh) refuse group/world-readable files.
link_secrets() {
  local entry name source
  for entry in "${secret_entries[@]}"; do
    name="${entry%%|*}"
    source="$SECRETS_DIR/$name"
    if [[ ! -e "$source" ]]; then
      echo "secret not provided: $name"
      continue
    fi
    if [[ -d "$source" ]]; then
      find "$source" -type d -exec chmod 700 {} +
      find "$source" -type f -exec chmod 600 {} +
    else
      chmod 600 "$source"
    fi
    link_path "$source" "${entry#*|}"
  done
}

ensure_secrets_dir
link_secrets

# Enable repo-tracked git hooks (secret scanning before each commit)
git -C "$DOTFILES_ROOT" config core.hooksPath hooks
echo "git hooks: core.hooksPath=hooks"

# Map `private:` URLs to this machine's private repo root.
# Regenerated on every run so a changed PRIVATE_GIT_ROOT never leaves stale entries.
write_private_gitconfig() {
  if [[ ! -d "$PRIVATE_GIT_ROOT" ]]; then
    echo "skip private git mapping: $PRIVATE_GIT_ROOT not found (set PRIVATE_GIT_ROOT)"
    return
  fi

  cat > "$PRIVATE_GITCONFIG" << EOF
# Generated by dotfile-installer/install.sh; do not edit or commit.
[url "$PRIVATE_GIT_ROOT/"]
    insteadOf = private:

[alias]
    # Submodules block local-path remotes by default (protocol.file.allow);
    # allow it for this command only instead of globally.
    sup = !git -c protocol.file.allow=always submodule update
EOF
  echo "private git mapping: private: -> $PRIVATE_GIT_ROOT/"
}

write_private_gitconfig
