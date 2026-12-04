# dotfile

Stan's dotfiles for macOS development environment.

## New Machine Setup

```bash
xcode-select --install                                   # git + compilers
git clone https://github.com/lyc2345/dotfile.git ~/.dotfile
~/.dotfile/bootstrap.sh
```

`bootstrap.sh` runs every step below in order and is safe to re-run: each step
skips what is already done, a failing step is reported at the end without
stopping the rest, and only missing prerequisites abort.

| # | Step | What it does |
|---|---|---|
| 1 | prerequisites | macOS, Xcode CLT, native `/bin/zsh`, ohmyzsh submodule |
| 2 | `submodules` | `dotfile-installer/update-submodules.sh`: every public submodule to the latest commit of its tracked branch |
| 3 | `link` | `dotfile-installer/install.sh`: symlinks, `~/.secrets`, private git mapping, hooks |
| 4 | `packages` | `package-installer/install.sh`: Homebrew, Brewfile, runtimes, zsh plugins |
| 5 | `private` | once Dropbox has synced: private submodules (agent-skills) and the Claude Code adapter |
| 6 | `mackup` | `mackup restore` (asks before overwriting) and the Xcode link |
| 7 | `macos` | `package-installer/setup-macos.sh` |
| 8 | summary | failures, skipped steps and what needs you (Dropbox sign-in, `gh auth login`, SSH key, secrets, login shell) |

On a new machine, sign in to Dropbox after the first run, wait for it to sync,
then run `bootstrap.sh` again for steps 5 and 6. Skip steps by name with
`BOOTSTRAP_SKIP="packages macos" ~/.dotfile/bootstrap.sh`.

The sections below describe each piece for running or debugging it alone.

### 1. Submodules

Submodules are not pinned: each one follows the `branch` set in `.gitmodules`
(e.g. `wezterm` tracks `release`), and `ignore = all` keeps this repo from
recording or reporting their commits. Bring them all to the latest:

```bash
~/.dotfile/dotfile-installer/update-submodules.sh
```

It merges upstream into each submodule, so local commits there are kept.
Avoid a plain `git submodule update`: it resets submodules to the stale
commit recorded in this repo.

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

Secrets never go into any git repo. Put them in `~/.secrets` (created with
mode 700 by `dotfile-installer/install.sh`) and re-run the installer; it
tightens permissions (files 600, dirs 700) and links each one into place:

| `~/.secrets/` | Linked to |
|---|---|
| `ai.local` | `~/.zsh/.ai.local` (see `.zsh/.ai.local.example`) |
| `aws/` | `~/.aws` |
| `netrc` | `~/.netrc` |
| `ssh_config` | `~/.ssh/config` |

```bash
cp ~/.dotfile/.zsh/.ai.local.example ~/.secrets/ai.local   # then fill in API keys
~/.dotfile/dotfile-installer/install.sh
```

Missing entries are skipped, and existing real files are never overwritten:
move them into `~/.secrets` first.

Secrets sync through Dropbox: `~/.secrets` is a symlink to
`~/Dropbox/Mackup/secrets`. The installer creates that link whenever the
Dropbox folder exists, and replaces an empty local `~/.secrets` left by a run
before Dropbox finished syncing; a local `~/.secrets` with content is never
merged automatically. Without Dropbox it falls back to a local, unsynced
directory. Override with `SECRETS_DIR` / `SECRETS_SYNC_DIR`. SSH private keys
are better generated per machine than synced.

### 6. Secret scanning

`dotfile-installer/install.sh` sets `core.hooksPath=hooks`, so every commit runs
`hooks/pre-commit`, which scans staged changes with [gitleaks](https://github.com/gitleaks/gitleaks)
using `.gitleaks.toml`. Commits are blocked if a secret is found or gitleaks is missing.

Full-history scan:

```bash
cd ~/.dotfile && gitleaks git . --config .gitleaks.toml --redact
```

Bypass only for a confirmed false positive: `git commit --no-verify`.

### 7. App settings (Mackup)

Dev tools live in this repo; [Mackup](https://github.com/lra/mackup) handles
app settings git can't manage, stored in `~/Dropbox/Mackup`. Two configs,
because a bare command applies to every app in its config (Mackup 0.11
accepts one app name, e.g. `mackup backup magnet`), so each config stays
safe to run without arguments:

| Config | Mode | Apps | Why |
|---|---|---|---|
| `.mackup.cfg` (`~/.mackup.cfg`) | copy | magnet, istat-menus, terminal | `~/Library/Preferences` plists; macOS does not read symlinked plists |
| `mackup/link.cfg` | link | xcode (snippets, color themes, key bindings) | plain files, safe to symlink |

```bash
mackup backup                                   # after changing app settings
mackup restore                                  # new machine
mackup -c ~/.dotfile/mackup/link.cfg link       # new machine: link Xcode data
```

Never run a bare `mackup link`: it would symlink the copy-mode plists.
`mackup/applications/` (linked to `~/.config/mackup/applications`) holds
custom app definitions; `xcode.cfg` overrides the built-in one to skip
`com.apple.dt.Xcode.plist`. `git`, `git-hooks` and `ssh` are ignored because
this repo and `~/.secrets` own them, but the ignore list only applies to bare
commands: naming an app (`mackup backup git`) bypasses it, so never do that
for those. Alfred and Dash use their own sync.

## Structure

| Path | Purpose |
|------|---------|
| `dotfile-installer/` | Symlink manager for shell and editor configs |
| `bootstrap.sh` | New-machine setup entry point (runs the installers in order) |
| `package-installer/` | Brewfile (single source), Homebrew bundle, zsh plugins, macOS settings |
| `.zsh/` | Zsh configuration and functions |
| `.vim/` | Vim configuration |
| `nvim/` | Neovim config (submodule) |
| `wezterm/` | Wezterm config (submodule) |
| `agent-skills/` | Agent skill library (private submodule) |
| `karabiner/` | Karabiner-Elements key mapping |
| `hooks/` | Git hooks (gitleaks pre-commit) |
| `.gitleaks.toml` | Secret scanning rules |
| `.mackup.cfg`, `mackup/` | Mackup configs and custom app definitions |
| `.hammerspoon/` | Hammerspoon automation scripts |
| `ohmyzsh/` | Oh My Zsh (submodule) |
| `powerlevel10k/` | Powerlevel10k theme (submodule) |
