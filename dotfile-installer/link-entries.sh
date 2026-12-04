#!/bin/bash
# Sourced by install.sh and uninstall.sh so both always agree.
# Format: "<path relative to DOTFILES_ROOT>|<symlink target>"

link_entries=(
  ".bash_profile|$HOME/.bash_profile"
  ".bashrc|$HOME/.bashrc"
  ".fzf|$HOME/.fzf"
  ".gitmessage|$HOME/.gitmessage"
  "git|$HOME/.config/git"
  ".hammerspoon|$HOME/.hammerspoon"
  ".mackup.cfg|$HOME/.mackup.cfg"
  ".tigrc|$HOME/.tigrc"
  ".tmux|$HOME/.tmux"
  ".tmux.conf|$HOME/.tmux.conf"
  ".vim|$HOME/.vim"
  ".vimrc|$HOME/.vimrc"
  ".vsvimrc|$HOME/.vsvimrc"
  ".xvimrc|$HOME/.xvimrc"
  ".zprofile|$HOME/.zprofile"
  ".zsh|$HOME/.zsh"
  ".zshrc|$HOME/.zshrc"
  ".zshrc_withoutp10k|$HOME/.zshrc_withoutp10k"
  "dircolors|$HOME/dircolors"
  "iterm2-color-schemes|$HOME/iterm2-color-schemes"
  "ohmyzsh|$HOME/ohmyzsh"
  "powerlevel10k|$HOME/powerlevel10k"
  "nvim|$HOME/.config/nvim"
  "wezterm|$HOME/.config/wezterm"
  "karabiner|$HOME/.config/karabiner"
  "mackup/applications|$HOME/.config/mackup/applications"
  # Private submodule (private:agent-skills.git); skipped until initialized
  "agent-skills|$HOME/agent-skills"
)
