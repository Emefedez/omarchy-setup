# shellcheck shell=bash
# Install Omarchy itself on a plain Arch install.
#
# x86_64: Omarchy 4 officially installs from its ISO (encryption, Limine, snapper
# baseline) — prefer that for a new laptop and skip this step. On an existing Arch
# install this does what the ISO's target setup does: add the [omarchy] repo and
# key, install the omarchy packages and default package set, then run the system
# and user provisioning (omarchy-apply-system / omarchy-provision-user).
# aarch64 Apple Silicon: runs the omarchy-mac installer (quattro branch).
register omarchy Base "Install Omarchy on this Arch system (or finish an interrupted install)" \
  '((!HAS_OMARCHY || OMARCHY_INCOMPLETE))' '((!HAS_OMARCHY || OMARCHY_INCOMPLETE))'

OMARCHY_KEY=40DFB630FF42BCFFB047046CF0134EE680CAC571
# The apps omarchy-remove-preinstalls removes; minimal mode never installs them.
OMARCHY_BUNDLED_APPS=(aether cliamp libreoffice-fresh xournalpp pinta obsidian obsidian-appimage obs-studio kdenlive
  moonlight-qt lazydocker omacut omacalc omawrite)

run_omarchy() {
  ((HAS_OMARCHY && !OMARCHY_INCOMPLETE)) && { info "Omarchy is already installed"; return 0; }
  # Marker: an interrupted install (reboot, power loss) is resumed on the next run.
  mkdir -p "$STATE_DIR"
  touch "$STATE_DIR/omarchy.in-progress"
  if [[ $ARCH == aarch64 ]]; then
    ((IS_APPLE)) || die "Omarchy on non-Apple aarch64 is not supported by this script."
    local dir=$WORK/omarchy-mac
    [[ -d $dir/.git ]] || git clone -q --branch quattro https://github.com/omarchy-mac/omarchy-mac.git "$dir"
    info "Running the omarchy-mac installer (this takes a while)"
    bash "$dir/install.sh"
    rm -f "$STATE_DIR/omarchy.in-progress"
    return
  fi
  [[ $ARCH == x86_64 ]] || die "Unsupported architecture $ARCH"

  if ((!OMARCHY_INCOMPLETE)); then
    warn "Omarchy's supported x86 path is the ISO (full-disk encryption, Limine, snapshots)."
    confirm "Install Omarchy onto this existing Arch system anyway?" || { rm -f "$STATE_DIR/omarchy.in-progress"; return 1; }
  else
    info "Resuming the interrupted Omarchy install"
  fi

  pacman_unlock_if_stale
  log "Adding the Omarchy package repository"
  sudo pacman-key --recv-keys "$OMARCHY_KEY" --keyserver hkps://keys.openpgp.org
  sudo pacman-key --lsign-key "$OMARCHY_KEY"
  if ! grep -q '^\[omarchy\]' /etc/pacman.conf; then
    sudo cp /etc/pacman.conf "/etc/pacman.conf.bak.omarchy-setup"
    # [omarchy] goes before [core] so its builds win, as in Omarchy's pacman.conf.
    sudo sed -i '0,/^\[core\]/s//[omarchy]\nServer = https:\/\/pkgs.omarchy.org\/stable\/$arch\n\n[core]/' /etc/pacman.conf
  fi
  sudo pacman -Syu --needed --noconfirm omarchy-keyring
  sudo pacman -S --needed --noconfirm omarchy omarchy-settings
  # shellcheck source=/dev/null
  source /usr/share/omarchy/default/bash/env-bootstrap

  # minimal (default): Omarchy's desktop without its bundled apps; full: everything the ISO installs.
  local mode
  mode=$(choice OMARCHY_MODE)
  mode=${mode:-minimal}
  log "Installing Omarchy's package set ($mode)"
  local list=/usr/share/omarchy/install/omarchy-base.packages
  local -a pkgs
  mapfile -t pkgs < <(read_list "$list"; read_list /usr/share/omarchy/install/omarchy-x86_64-only.packages)
  if [[ $mode == minimal ]]; then
    local -a keep=()
    local p
    for p in "${pkgs[@]}"; do
      [[ " ${OMARCHY_BUNDLED_APPS[*]} " == *" $p "* ]] || keep+=("$p")
    done
    pkgs=("${keep[@]}")
    info "skipping Omarchy's bundled apps: ${OMARCHY_BUNDLED_APPS[*]}"
  fi
  install_packages "${pkgs[@]}"

  log "Seeding Omarchy's defaults into $HOME"
  if limine_boots; then
    omarchy-reinstall-configs
  else
    # omarchy-reinstall-configs assumes Limine; on GRUB/systemd-boot do its other steps.
    cp -af /etc/skel/. ~/
    kernel_to_boot_hook
    omarchy-refresh-plymouth || warn "plymouth refresh failed"
    if have omarchy-nvim-refresh; then omarchy-nvim-refresh; elif have omarchy-nvim-setup; then omarchy-nvim-setup --force; fi
  fi
  kernel_to_boot_hook
  log "Running Omarchy system setup"
  # A previous distro may have masked units Omarchy enables (CachyOS masks power-profiles-daemon):
  # `systemctl enable` fails on a masked unit and aborts the whole system setup.
  local unit
  for unit in $(sed -n 's/^systemctl enable \([^ ]*\)$/\1/p' /usr/share/omarchy/install/config/enable-services.sh 2>/dev/null); do
    [[ $(readlink "/etc/systemd/system/$unit" 2>/dev/null) == /dev/null ]] && { sudo systemctl unmask "$unit"; info "unmasked $unit"; }
  done
  sudo omarchy-apply-system --install-user "$USER" --first-install
  sddm_last_user
  stage_node_tarball
  log "Running Omarchy user setup"
  omarchy-provision-user --first-install
  kernel_to_boot_hook
  # Omarchy registers a Limine EFI entry in front of GRUB; GRUB machines keep booting GRUB.
  limine_boots || grub_first
  if [[ $mode == minimal ]]; then
    # Tell Omarchy the preinstalls are gone so updates don't bring them back.
    mkdir -p "$HOME/.local/state/omarchy"
    touch "$HOME/.local/state/omarchy/preinstalls-removed"
  fi
  rm -f "$STATE_DIR/omarchy.in-progress"
  # Parked by the dotfiles component while Omarchy was missing.
  [[ -e ~/.config/hypr/hyprland.lua.omarchy ]] && mv -f ~/.config/hypr/hyprland.lua.omarchy ~/.config/hypr/hyprland.lua
  info "Omarchy installed. Reboot into it, then run setup.sh again for the rest."
}

# omarchy-provision-user --first-install expects the Node.js tarball the ISO bundles in /opt/packages
# (Omarchy 4.0.5 aborts without it). Stage the current LTS from nodejs.org, checksum-verified.
stage_node_tarball() {
  compgen -G "/opt/packages/node-v*-linux-x64.tar.gz" >/dev/null && return 0
  local version name tmp
  version=$(curl -fsSL https://nodejs.org/dist/index.json | jq -r '[.[] | select(.lts != false)][0].version') || return 0
  name="node-$version-linux-x64.tar.gz"
  tmp=$(mktemp -d)
  if curl -fsSL -o "$tmp/$name" "https://nodejs.org/dist/$version/$name" &&
    curl -fsSL "https://nodejs.org/dist/$version/SHASUMS256.txt" | grep " $name\$" | (cd "$tmp" && sha256sum -c --quiet -); then
    sudo install -Dm644 "$tmp/$name" "/opt/packages/$name"
    info "staged Node.js $version for Omarchy's user setup"
  else
    warn "could not stage Node.js; Omarchy's user setup may stop at Node"
  fi
  rm -rf "$tmp"
}

# Omarchy's SDDM theme has no user field: it logs in as [Last] User from /var/lib/sddm/state.conf,
# and Omarchy only writes that file when there is none. A previous distro's state.conf (CachyOS/KDE)
# leaves another or an empty user there, so every password is rejected. Point it at this user.
sddm_last_user() {
  local state=/var/lib/sddm/state.conf
  sudo grep -qx "User=$USER" "$state" 2>/dev/null && return 0
  sudo mkdir -p /var/lib/sddm
  if sudo test -e "$state"; then
    sudo cp "$state" "$state.before-omarchy-setup"
    sudo python3 - "$state" "$USER" <<'PY'
import re, sys
path, user = sys.argv[1:3]
text = open(path).read()
if "[Last]" not in text:
    text = text.rstrip("\n") + "\n[Last]\n"
section = re.search(r"\[Last\][^\[]*", text).group(0)
new = re.sub(r"(?m)^User=.*\n?", "", section)
# A session from the old desktop (plasma, ...) that no longer exists would be picked as the default.
m = re.search(r"(?m)^Session=(.*)$", new)
if m and not __import__("os").path.exists(m.group(1)):
    new = new.replace(m.group(0) + "\n", "").replace(m.group(0), "")
new = new.rstrip("\n") + f"\nUser={user}\n"
open(path, "w").write(text.replace(section, new))
PY
  else
    printf '[Last]\nUser=%s\n' "$USER" | sudo tee "$state" >/dev/null
  fi
  getent passwd sddm >/dev/null && sudo chown -R sddm:sddm /var/lib/sddm
  info "SDDM logs in as $USER"
}
