# GooseOS bash config

# Navigation and listing
alias ll='ls -lah'
alias ..='cd ..'

# Git
alias gs='git status'
alias gp='git push'
alias gc='git commit -m'

# NixOS (test first, then switch)
alias nrt='sudo nixos-rebuild test'
alias nrs='sudo nixos-rebuild switch'

# Hyprland / Quickshell
alias hr='hyprctl reload && hyprctl configerrors'
alias goose='cd ~/gooseos'
alias edit-config='nvim /etc/nixos/configuration.nix'
