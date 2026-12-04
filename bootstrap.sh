#!/bin/bash
# New-machine setup. Safe to re-run: every step skips what is already done.
#
#   git clone https://github.com/lyc2345/dotfile.git ~/.dotfile
#   ~/.dotfile/bootstrap.sh
#
# Skip steps by name: BOOTSTRAP_SKIP="packages macos" ~/.dotfile/bootstrap.sh
# Steps: submodules link packages private mackup macos
#
# Written for macOS's bash 3.2. No `set -e` on purpose: a failing step is
# reported at the end and later steps still run. Only missing prerequisites
# abort, because every other step depends on them.

set -uo pipefail

DOTFILES_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PRIVATE_GIT_ROOT="${PRIVATE_GIT_ROOT:-$HOME/Dropbox/Mackup/local-git}"
MACKUP_ROOT="$HOME/Dropbox/Mackup"
SECRETS_DIR="${SECRETS_DIR:-$HOME/.secrets}"
BOOTSTRAP_SKIP="${BOOTSTRAP_SKIP:-}"

failed=()
skipped=()
todo=()

header() { echo; echo "==> $*"; }
ok()     { echo "  ok: $*"; }
note()   { echo "  $*"; }

# Make brew (and what it installed) visible to this bash, even right after
# Homebrew was installed by the packages step
load_brew_env() {
  command -v brew > /dev/null 2>&1 && return 0
  local brew_bin
  for brew_bin in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [[ -x "$brew_bin" ]]; then
      eval "$("$brew_bin" shellenv)"
      return 0
    fi
  done
  return 0
}

die() {
  echo "  error: $*" >&2
  exit 1
}

run_step() {
  local name="$1"
  local fn="$2"
  case " $BOOTSTRAP_SKIP " in
    *" $name "*)
      header "$name (skipped by BOOTSTRAP_SKIP)"
      skipped+=("$name")
      return
      ;;
  esac
  if ! "$fn"; then
    failed+=("$name")
  fi
}

# ---------------------------------------------------------------------------
# 1. Prerequisites: everything below depends on these, so stop if missing
# ---------------------------------------------------------------------------
check_prerequisites() {
  header "Prerequisites"

  [[ "$(uname -s)" == "Darwin" ]] || die "macOS only for now"
  ok "macOS $(sw_vers -productVersion)"

  if ! xcode-select -p > /dev/null 2>&1; then
    xcode-select --install || true
    die "Xcode Command Line Tools not installed; finish the installer, then re-run"
  fi
  ok "Xcode Command Line Tools"

  [[ -x /bin/zsh ]] || die "/bin/zsh not found (this setup uses macOS's native zsh)"
  ok "zsh $(/bin/zsh --version | awk '{print $2}')"

  # .zshrc loads it and zsh plugins install into its custom/ dir
  if [[ ! -f "$DOTFILES_ROOT/ohmyzsh/oh-my-zsh.sh" ]]; then
    note "initializing ohmyzsh submodule..."
    git -C "$DOTFILES_ROOT" submodule update --init ohmyzsh \
      || die "could not fetch the ohmyzsh submodule"
  fi
  [[ -f "$DOTFILES_ROOT/ohmyzsh/oh-my-zsh.sh" ]] || die "ohmyzsh submodule is incomplete"
  ok "ohmyzsh"
}

# ---------------------------------------------------------------------------
# 2. Public submodules (private ones have update = none and are skipped)
#    Only empty (never checked out) submodules are initialized: a plain
#    `submodule update` would reset ones you've moved ahead locally (e.g.
#    nvim on a newer commit) back to the commit recorded in this repo.
# ---------------------------------------------------------------------------
step_submodules() {
  header "Submodules"
  local key path initialized=0 present=0
  while read -r key path; do
    # update = none marks private submodules; the private step fetches them
    if [[ "$(git -C "$DOTFILES_ROOT" config -f .gitmodules --get "${key%.path}.update")" == "none" ]]; then
      continue
    fi
    if [[ -n "$(ls -A "$DOTFILES_ROOT/$path" 2> /dev/null)" ]]; then
      present=$((present + 1))
      continue
    fi
    git -C "$DOTFILES_ROOT" submodule update --init --recursive -- "$path" || return 1
    initialized=$((initialized + 1))
  done < <(git -C "$DOTFILES_ROOT" config -f .gitmodules --get-regexp '\.path$')
  ok "submodules: $initialized initialized, $present already present (left untouched)"
}

# ---------------------------------------------------------------------------
# 3. Symlinks, secrets and private git mapping (creates ~/ohmyzsh, needed
#    by the zsh plugin installer in the next step)
# ---------------------------------------------------------------------------
step_link() {
  header "Dotfile links"
  "$DOTFILES_ROOT/dotfile-installer/install.sh" || return 1
}

# ---------------------------------------------------------------------------
# 4. Homebrew, Brewfile, language runtimes, zsh plugins, binary tools
# ---------------------------------------------------------------------------
step_packages() {
  header "Packages"
  "$DOTFILES_ROOT/package-installer/install.sh" || return 1
}

# ---------------------------------------------------------------------------
# 5. Private repos: need Dropbox signed in and synced
# ---------------------------------------------------------------------------
step_private() {
  header "Private repos"
  if [[ ! -d "$PRIVATE_GIT_ROOT" ]]; then
    note "skip: $PRIVATE_GIT_ROOT not found"
    todo+=("Sign in to Dropbox, wait for it to sync, then re-run bootstrap.sh for private repos and Mackup")
    skipped+=("private")
    return 0
  fi

  # Regenerates git/private.gitconfig now that PRIVATE_GIT_ROOT exists
  "$DOTFILES_ROOT/dotfile-installer/install.sh" > /dev/null || return 1

  if [[ -z "$(ls -A "$DOTFILES_ROOT/agent-skills" 2> /dev/null)" ]]; then
    git -C "$DOTFILES_ROOT" -c protocol.file.allow=always \
      submodule update --init --checkout agent-skills || return 1
    ok "agent-skills checked out"
    # Second run links ~/agent-skills now that the submodule has content
    "$DOTFILES_ROOT/dotfile-installer/install.sh" > /dev/null || return 1
  else
    ok "agent-skills already checked out"
  fi

  local adapter="$DOTFILES_ROOT/agent-skills/adapters/claude-code/link-skills.sh"
  if [[ -x "$adapter" ]]; then
    "$adapter" | grep -v '^ok:' || true
    ok "Claude Code skills linked"
  fi
}

# ---------------------------------------------------------------------------
# 6. App settings via Mackup (copy-mode plists, link-mode Xcode data)
# ---------------------------------------------------------------------------
step_mackup() {
  header "Mackup"
  if [[ ! -d "$MACKUP_ROOT" ]]; then
    note "skip: $MACKUP_ROOT not found (Dropbox not synced yet)"
    skipped+=("mackup")
    return 0
  fi
  if ! command -v mackup > /dev/null 2>&1; then
    note "skip: mackup not installed (run the packages step)"
    skipped+=("mackup")
    return 0
  fi

  # restore overwrites local settings; ask per file when interactive,
  # and never overwrite when nobody can answer
  local answer="--force-no"
  [[ -t 0 ]] && answer=""
  (cd "$HOME" && mackup $answer restore) || return 1
  (cd "$HOME" && mackup $answer -c "$DOTFILES_ROOT/mackup/link.cfg" link) || return 1
  ok "Mackup restore (copy) and Xcode link done"
}

# ---------------------------------------------------------------------------
# 7. macOS defaults (keyboard, trackpad, ...)
# ---------------------------------------------------------------------------
step_macos() {
  header "macOS settings"
  "$DOTFILES_ROOT/package-installer/setup-macos.sh" || return 1
}

# ---------------------------------------------------------------------------
# 8. Checks that need a human, then a summary
# ---------------------------------------------------------------------------
collect_todo() {
  local login_shell
  # dscl wants the user record (/Users/<name>), not $HOME
  login_shell="$(dscl . -read "/Users/$(id -un)" UserShell 2> /dev/null | awk '{print $2}')"
  [[ "$login_shell" == "/bin/zsh" ]] || todo+=("Login shell is ${login_shell:-unknown}: chsh -s /bin/zsh")

  if command -v gh > /dev/null 2>&1 && ! gh auth status > /dev/null 2>&1; then
    todo+=("Sign in to GitHub: gh auth login")
  fi

  if ! ls "$HOME"/.ssh/id_* > /dev/null 2>&1; then
    todo+=("Create this machine's SSH key: ssh-keygen -t ed25519, then add it to GitHub")
  fi

  if [[ -z "$(ls -A "$SECRETS_DIR" 2> /dev/null)" ]]; then
    todo+=("Put secrets in $SECRETS_DIR (see README step 5), then re-run dotfile-installer/install.sh")
  fi
}

print_summary() {
  header "Summary"
  local item
  if [[ ${#failed[@]} -gt 0 ]]; then
    echo "  failed:  ${failed[*]}"
  fi
  if [[ ${#skipped[@]} -gt 0 ]]; then
    echo "  skipped: ${skipped[*]}"
  fi
  if [[ ${#todo[@]} -gt 0 ]]; then
    echo "  to do:"
    for item in "${todo[@]}"; do
      echo "    - $item"
    done
  fi
  if [[ ${#failed[@]} -eq 0 && ${#todo[@]} -eq 0 ]]; then
    echo "  all done"
  fi
}

check_prerequisites
load_brew_env
run_step submodules step_submodules
run_step link step_link
run_step packages step_packages
load_brew_env
run_step private step_private
run_step mackup step_mackup
run_step macos step_macos
collect_todo
print_summary

[[ ${#failed[@]} -eq 0 ]]
