#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export PATH="$HOME/.local/bin:$PATH"
usage='Choose one component: guided initial windows boot boot-clean base desktop notecomplete personal agents capture box opendisplay update --check'
check_install() {
    local missing=0 cmd file
    for cmd in vim "$HOME/.local/share/notecomplete/NoteComplete.AppImage" Hyprland waybar fuzzel hyprlock distrobox podman gh "$@"; do
      command -v "$cmd" || { echo "Missing or optional: $cmd"; missing=1; }
    done
    for file in hypr/focus-lock.lua hypr/focus-lock waybar/config.jsonc; do
      [[ -s $HOME/.config/$file ]] || { echo "Missing desktop file: $file"; missing=1; }
    done
    [[ -x $HOME/.config/hypr/focus-lock ]] || missing=1
    return "$missing"
}
case "${1:---list}" in
  --list|--help) echo "$usage"; exit ;;
  update)
    [[ $# == 1 ]] || { echo "$usage"; exit 2; }
    root=$(git rev-parse --show-toplevel)
    changes=$(git -C "$root" status --porcelain)
    [[ -z $changes ]] || { echo 'Save local changes before updating.' >&2; exit 1; }
    git -C "$root" pull --ff-only
    echo 'Setup checkout updated. Rerun the components you want to refresh.'
    exit ;;
  --check)
    check_install codex claude od-sender ;;
esac
source /etc/os-release
[[ $ID == fedora && $(uname -m) == x86_64 && ! -e /run/ostree-booted && $EUID != 0 && $# == 1 ]] || { echo "Run on mutable Fedora x86_64 as user. $usage"; exit 1; }
case "$1" in
  guided) source ./guided.sh; exit ;;
  initial)
    for component in base notecomplete desktop; do
      echo "Installing $component"
      bash ./setup.sh "$component"
    done
    exit ;;
  windows) exec python3 ./windows.py ;;
  boot|boot-clean) exec python3 ./boot.py "$1" ;;
esac
source ./personal.sh
mkdir -p "$HOME/.config"
deploy() {
  local src=$1 dest=$HOME/.config/$2
  mkdir -p "$(dirname "$dest")"
  if [[ -e $dest || -L $dest ]]; then
    cmp -s "$src" "$dest" && return
    mv -- "$dest" "$dest.bak.$(date +%s%N)"
  fi
  install -m"${3:-644}" "$src" "$dest"
}
case "$1" in
  base) sudo dnf install git gh vim-enhanced jq rsync bat ripgrep neovim tmux btop podman distrobox ;;
  desktop)
    sudo dnf install hyprland hyprlock xdg-desktop-portal-hyprland xdg-desktop-portal-gtk waybar fuzzel mako foot nautilus firefox grim slurp wl-clipboard brightnessctl playerctl wireplumber wev hypridle jq ddcutil libnotify pavucontrol blueman NetworkManager-tui gnome-calculator wdisplays gnome-calendar hyprsunset
    for f in actions focus-lock; do deploy "$f" "hypr/$f" 755; done
    for f in focus-lock.lua hypridle.conf; do deploy "$f" "hypr/$f"; done
    deploy style.css waybar/t480s.css
    deploy mako.conf mako/config
    deploy hyprland.lua hypr/hyprland.lua
    deploy waybar.json waybar/config.jsonc
    deploy lock.conf hypr/hyprlock.conf ;;
  notecomplete) notecomplete ;;
  personal)
    sudo dnf install qemu-kvm python3-tkinter virt-viewer easyeffects
    deploy ../devices/lenovo-thinkpad-t480s/home/.local/share/easyeffects/output/thinkpad-unsuck.json ../.local/share/easyeffects/output/thinkpad-unsuck.json
    deploy ../home/.local/bin/orbit-queue ../.local/bin/orbit-queue 755
    checkout qemu-vm-manager
    repo=$HOME/Work/qemu-vm-manager
    for f in "$repo"/bin/*; do
      [[ -f $f ]] && deploy "$f" "../.local/bin/${f##*/}" 755
    done
    for dir in lib/qemu-vm-manager windows; do
      dest=$HOME/.local/$dir
      if [[ $dir == windows ]]; then dest=$HOME/.local/share/qemu-vm-manager/windows; fi
      mkdir -p "$(dirname "$dest")"
      [[ $(readlink "$dest" || true) == "$repo/$dir" ]] || ln -sT "$repo/$dir" "$dest"
    done
    checkout NoteComplete
    for skill in "$HOME"/Work/NoteComplete/skills/notecomplete-*; do
      mkdir -p "$HOME/.agents/skills"
      dest=$HOME/.agents/skills/${skill##*/}
      [[ $(readlink "$dest" || true) == "$skill" ]] || ln -sT "$skill" "$dest"
    done ;;
  capture)
    sudo dnf install wf-recorder hyprpicker tesseract tesseract-langpack-spa tesseract-langpack-eng cliphist
    echo "Clipboard logging is off. To opt in, run wl-paste --type text --watch cliphist store in your session." ;;
  agents)
    sudo dnf install nodejs npm
    npm install --prefix "$HOME/.local" -g @openai/codex @anthropic-ai/claude-code opencode-ai
    echo 'Include ~/.local/bin in PATH and authenticate each CLI locally.' ;;
  box)
    distrobox create --name dev --image "registry.fedoraproject.org/fedora:$VERSION_ID" --home "$HOME/.local/share/dev-home" ;;
  opendisplay)
    sudo dnf install python3-tkinter python3-gobject gtk3 avahi-tools mpv usbmuxd libimobiledevice-utils
    checkout opendisplay-gui
    sender
    deploy opendisplay.desktop "../.local/share/applications/opendisplay.desktop"
    od-sender doctor ;;
  *) echo "$usage"; exit 2 ;;
esac
