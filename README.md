# dotfile

Stan's dotfiles for macOS development environment.

## New Machine Setup

### 1. Clone with submodules

```bash
git clone --recurse-submodules https://github.com/lyc2345/dotfile.git ~/.dotfile
```

If already cloned without submodules:

```bash
cd ~/.dotfile && git submodule update --init --recursive
```

#### Private submodules (owner only)

Private repos use `url = private:<name>.git` and `update = none` in `.gitmodules`,
so a normal clone skips them cleanly. `dotfile-installer/install.sh` (step 3)
writes `git/private.gitconfig` (gitignored), which maps `private:` to
`$PRIVATE_GIT_ROOT` (default `~/Dropbox/Mackup/local-git`) and adds the `git sup`
alias. After step 3:

```bash
cd ~/.dotfile
git sup --init --checkout agent-skills     # first checkout
~/.dotfile/dotfile-installer/install.sh    # re-run to link ~/agent-skills
git sup --remote --merge agent-skills      # pull updates later
```

`git sup` allows local-path remotes for that one command only
(`protocol.file.allow=always`) instead of relaxing it globally.

### 2. Install packages

Installs Homebrew (if missing), all Brewfile packages, and zsh plugins:

```bash
~/.dotfile/package-installer/install.sh
```

### 3. Link dotfiles

Creates symlinks from `~/.dotfile` into `$HOME` and `~/.config`:

```bash
~/.dotfile/dotfile-installer/install.sh
```

### 4. Apply macOS settings

Sets keyboard repeat speed, trackpad speed, and other system preferences:

```bash
~/.dotfile/package-installer/setup-macos.sh
```

### 5. Set up local secrets

```bash
cp ~/.dotfile/.zsh/.ai.local.example ~/.zsh/.ai.local
# then fill in your API keys
```

### 6. Secret scanning

`dotfile-installer/install.sh` sets `core.hooksPath=hooks`, so every commit runs
`hooks/pre-commit`, which scans staged changes with [gitleaks](https://github.com/gitleaks/gitleaks)
using `.gitleaks.toml`. Commits are blocked if a secret is found or gitleaks is missing.

Full-history scan:

```bash
cd ~/.dotfile && gitleaks git . --config .gitleaks.toml --redact
```

Bypass only for a confirmed false positive: `git commit --no-verify`.

## Structure

| Path | Purpose |
|------|---------|
| `dotfile-installer/` | Symlink manager for shell and editor configs |
| `package-installer/` | Homebrew bundle, zsh plugins, macOS settings |
| `.zsh/` | Zsh configuration and functions |
| `.vim/` | Vim configuration |
| `nvim/` | Neovim config (submodule) |
| `wezterm/` | Wezterm config (submodule) |
| `agent-skills/` | Agent skill library (private submodule) |
| `karabiner/` | Karabiner-Elements key mapping |
| `hooks/` | Git hooks (gitleaks pre-commit) |
| `.gitleaks.toml` | Secret scanning rules |
| `.hammerspoon/` | Hammerspoon automation scripts |
| `ohmyzsh/` | Oh My Zsh (submodule) |
| `powerlevel10k/` | Powerlevel10k theme (submodule) |
