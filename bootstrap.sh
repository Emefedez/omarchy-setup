#!/usr/bin/env bash
# Fresh machine or update: curl -fsSL <secret gist raw URL> | bash
# Installs git + GitHub CLI, logs in to GitHub (the repos are private), clones omarchy-setup
# into ~/Work and opens its menu.
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "Run as your normal user (it uses sudo)."; exit 1; }
if (source /etc/os-release; [[ $ID == fedora ]]); then
  sudo dnf install git gh </dev/tty
else
  command -v pacman >/dev/null || { echo "This is for Arch Linux."; exit 1; }
  sudo pacman -S --needed --noconfirm git github-cli gum </dev/tty
fi
gh auth status >/dev/null 2>&1 || gh auth login --git-protocol https --web </dev/tty
gh auth setup-git
mkdir -p ~/Work
if [[ -d ~/Work/omarchy-setup/.git ]]; then
  # Already set up: update the script and the tool repos, then open the menu.
  if (source /etc/os-release; [[ $ID == fedora ]]); then
    ~/Work/omarchy-setup/setup.sh update
    if [[ ${1:-} == update ]]; then exit 0; fi
    exec ~/Work/omarchy-setup/setup.sh "$@" </dev/tty
  fi
  exec ~/Work/omarchy-setup/setup.sh update "$@" </dev/tty
fi
gh repo clone Emefedez/omarchy-setup ~/Work/omarchy-setup
exec ~/Work/omarchy-setup/setup.sh "$@" </dev/tty
