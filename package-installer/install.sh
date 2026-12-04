#!/bin/bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
BREWFILE="$SCRIPT_DIR/Brewfile"

header() { echo; echo "==> $*"; }
skip()   { echo "  skip: $*"; }
ok()     { echo "  ok: $*"; }

# ---------------------------------------------------------------------------
# 1. Homebrew
# ---------------------------------------------------------------------------
header "Homebrew"
if command -v brew &>/dev/null; then
  skip "Homebrew already installed ($(brew --version | head -1))"
else
  echo "  Installing Homebrew..."
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  ok "Homebrew installed"
fi

# A fresh install isn't on PATH yet (Apple Silicon: /opt/homebrew, Intel: /usr/local)
if ! command -v brew &>/dev/null; then
  for brew_bin in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    [[ -x "$brew_bin" ]] && eval "$("$brew_bin" shellenv)" && break
  done
fi
command -v brew &>/dev/null || { echo "  error: brew not found after install" >&2; exit 1; }

# ---------------------------------------------------------------------------
# 2. Homebrew packages (Brewfile)
# ---------------------------------------------------------------------------
header "Homebrew packages"
if [[ ! -f "$BREWFILE" ]]; then
  skip "Brewfile not found at $BREWFILE"
else
  brew bundle install --file="$BREWFILE"
  ok "brew bundle done"
fi

# ---------------------------------------------------------------------------
# 3. Language runtimes
# ---------------------------------------------------------------------------
header "Language runtimes"
bash "$SCRIPT_DIR/install-language-runtimes.sh"

# ---------------------------------------------------------------------------
# 4. Zsh plugins
# ---------------------------------------------------------------------------
header "Zsh plugins"
bash "$SCRIPT_DIR/install-zsh-plugins.sh"

# ---------------------------------------------------------------------------
# 5. Binary tools
# ---------------------------------------------------------------------------
header "Binary tools"
TOOLS_DIR="$DOTFILES_ROOT/tools"
mkdir -p "$TOOLS_DIR"

SLACK_TERM="$TOOLS_DIR/slack-term-darwin-amd64"
if [[ -f "$SLACK_TERM" ]]; then
  skip "slack-term already present"
else
  echo "  Downloading slack-term..."
  curl -fsSL -o "$SLACK_TERM" \
    https://github.com/jpbruinsslot/slack-term/releases/download/v0.5.0/slack-term-darwin-amd64
  chmod +x "$SLACK_TERM"
  ok "slack-term downloaded"
fi

# tools/ is put on PATH by .zsh/.path.zsh (no edits to ~/.zshrc, a repo symlink)

echo
echo "All done."
