# shellcheck shell=bash
# Reset an existing Arch-based install (e.g. CachyOS, EndeavourOS, plain Arch with a desktop)
# to a clean Arch base, keeping /home data, so the rest of the plan installs Omarchy and my setup
# on top. Destructive: shows the plan, needs you to type RESET, snapshots btrfs roots first.
#   - non-Arch repos removed from pacman.conf (backup kept), Architecture = auto
#   - pacman -Syuu: CachyOS' optimized builds are replaced by Arch's
#   - Arch's `linux` kernel installed + boot loader entries regenerated; the old kernel is only
#     removed when a boot entry for `linux` was verified
#   - every package that is not part of the base (kernel, firmware, microcode, boot loader,
#     filesystems/LUKS/LVM, network, sudo, git, setup tools) is removed
#   - optional: old desktop configs moved to ~/pre-reset-<date>/ (data in ~ is not touched)
# Manjaro is not supported (different repos/kernel tooling).
register reset Base "Reset this Arch-based install (CachyOS, ...) to a clean Arch base first (destructive; asks)" \
  false '((!HAS_OMARCHY)) && [[ $ARCH == x86_64 ]]'

RESET_KEEP=(base base-devel linux linux-headers linux-firmware sof-firmware alsa-firmware mkinitcpio sudo git
  networkmanager iwd wpa_supplicant openssh man-db nano vim less which pacman-contrib reflector efibootmgr
  gum jq rsync github-cli pciutils python zram-generator archlinux-keyring pacman-mirrorlist)

reset_os_id() { sed -n 's/^ID=//p' /etc/os-release | tr -d '"'; }

reset_bootloader() {
  if [[ -e /boot/limine.conf || -e /boot/limine/limine.conf || -e /efi/limine/limine.conf ]] || pacman -Q limine >/dev/null 2>&1; then
    echo limine
  elif bootctl is-installed >/dev/null 2>&1; then
    echo systemd-boot
  elif [[ -e /boot/grub/grub.cfg ]]; then
    echo grub
  else
    echo unknown
  fi
}

# Packages to keep: the list above, plus what this machine boots and mounts with.
reset_keep_list() {
  local p
  printf '%s\n' "${RESET_KEEP[@]}"
  [[ $CPU_VENDOR == GenuineIntel ]] && echo intel-ucode
  [[ $CPU_VENDOR == AuthenticAMD ]] && echo amd-ucode
  case $(reset_bootloader) in
    limine) printf '%s\n' limine limine-mkinitcpio-hook limine-snapper-sync ;;
    grub) printf '%s\n' grub os-prober efibootmgr ntfs-3g ;;
  esac
  findmnt -rno FSTYPE | sort -u | while read -r p; do
    case $p in btrfs) echo btrfs-progs; echo snapper ;; xfs) echo xfsprogs ;; ext4) echo e2fsprogs ;;
      vfat) echo dosfstools ;; f2fs) echo f2fs-tools ;; esac
  done
  lsblk -rno TYPE | grep -q crypt && echo cryptsetup
  lsblk -rno TYPE | grep -q lvm && echo lvm2
  # The login shell (fish, zsh, ...): without it nothing can log in or spawn a shell.
  pacman -Qqo "$(readlink -f "$(getent passwd "$USER" | cut -d: -f7)")" 2>/dev/null || true
  return 0
}

reset_extra_repos() {
  sed -n 's/^\[\(.*\)\]$/\1/p' /etc/pacman.conf | grep -vxE 'options|core|extra|multilib|core-testing|extra-testing|multilib-testing' || true
}

reset_plan() {
  local os loader keep remove repos
  os=$(reset_os_id)
  loader=$(reset_bootloader)
  repos=$(reset_extra_repos | paste -sd' ')
  keep=$(reset_keep_list | sort -u)
  remove=$(comm -23 <(pacman -Qqe | sort) <(printf '%s\n' "$keep") | wc -l)
  echo "  System:        $(sed -n 's/^PRETTY_NAME=//p' /etc/os-release | tr -d '"') ($os)"
  echo "  Extra repos:   ${repos:-none} → removed (pacman.conf backed up)"
  echo "  Kernels:       $(pacman -Qq | grep -E '^linux(-[a-z0-9]+)?$' | paste -sd' ') → linux"
  echo "  Boot loader:   $loader$([[ $loader == grub ]] && echo " (reinstalled from Arch's grub package, os-prober on)")"
  if has_windows; then
    echo "  Windows:       found on the EFI partition: kept, stays in the boot menu (partitions are never touched)"
  fi
  echo "  Packages:      $remove explicitly installed packages removed (plus their unused dependencies)"
  echo "  Kept:          base, kernel, firmware, boot loader, filesystems, network, sudo, git, setup tools"
  if [[ $(findmnt -no FSTYPE /) == btrfs ]]; then
    echo "  Safety:        btrfs snapshot of / before anything changes"
  else
    echo "  Safety:        NO snapshot possible (root is $(findmnt -no FSTYPE /)); back up first"
  fi
}

run_reset() {
  local os
  os=$(reset_os_id)
  [[ $os == manjaro ]] && die "Manjaro is not supported by the reset (different repos and kernel tools)."
  ((HAS_OMARCHY)) && { info "Omarchy is installed; nothing to reset"; return 0; }
  log "Reset plan"
  reset_plan
  echo
  warn "This removes desktop environments, apps and repos from this system. Files in your home stay."
  local typed
  if [[ ${OMARCHY_SETUP_RESET_CONFIRM:-} == RESET ]]; then
    typed=RESET
  else
    typed=$(ask "Type RESET to continue (anything else cancels)" "")
  fi
  [[ $typed == RESET ]] || { info "Reset cancelled"; return 1; }

  # 1. Snapshot.
  if [[ $(findmnt -no FSTYPE /) == btrfs ]]; then
    local snap
    snap="/.pre-omarchy-reset-$(date +%Y%m%d-%H%M%S)"
    if have snapper && sudo snapper -c root list >/dev/null 2>&1; then
      sudo snapper -c root create -d "before omarchy-setup reset" && info "snapper snapshot created"
    else
      sudo btrfs subvolume snapshot -r / "$snap" && info "read-only snapshot at $snap"
    fi
  else
    confirm "No snapshot is possible on this filesystem. Continue anyway?" || return 1
  fi

  # 2. Keyrings first: an outdated install often cannot verify current packages.
  pacman_unlock_if_stale
  local kr=(archlinux-keyring)
  pacman -Si cachyos-keyring >/dev/null 2>&1 && kr+=(cachyos-keyring)
  sudo pacman -Sy --needed --noconfirm "${kr[@]}" || warn "keyring refresh failed; continuing"

  # 3. Vanilla Arch pacman.conf (repos and architecture), old one kept.
  sudo cp /etc/pacman.conf "/etc/pacman.conf.pre-reset-$(date +%Y%m%d-%H%M%S)"
  local tmp
  tmp=$(mktemp)
  python3 - /etc/pacman.conf "$tmp" <<'PY'
import re, sys
src, dest = sys.argv[1:3]
keep = {"options", "core", "extra", "multilib"}
out, section, skip = [], None, False
for line in open(src):
    m = re.match(r"\s*\[(.+)\]\s*$", line)
    if m:
        section = m.group(1)
        skip = section not in keep
    if skip:
        continue
    if section == "options" and re.match(r"\s*Architecture\s*=", line):
        line = "Architecture = auto\n"
    out.append(line)
text = "".join(out)
for repo in ("core", "extra"):
    if f"[{repo}]" not in text:
        text += f"\n[{repo}]\nInclude = /etc/pacman.d/mirrorlist\n"
open(dest, "w").write(text)
PY
  sudo install -m644 "$tmp" /etc/pacman.conf
  rm -f "$tmp"
  if ! grep -q '^Server' /etc/pacman.d/mirrorlist 2>/dev/null; then
    printf 'Server = https://geo.mirror.pkgbuild.com/$repo/os/$arch\nServer = https://mirror.rackspace.com/archlinux/$repo/os/$arch\n' |
      sudo tee /etc/pacman.d/mirrorlist >/dev/null
  fi

  # 4. Arch builds for everything (downgrades CachyOS' x86-64-v3 packages).
  sudo pacman -Syyuu --noconfirm
  # CachyOS' pacman records %INSTALLED_DB% in the local database; Arch's warns on every entry.
  sudo sed -i '/^%INSTALLED_DB%$/,/^$/d' /var/lib/pacman/local/*/desc

  # 5. Arch kernel + boot entries; the old kernels go only if `linux` is bootable.
  local ucode=()
  [[ $CPU_VENDOR == GenuineIntel ]] && ucode=(intel-ucode)
  [[ $CPU_VENDOR == AuthenticAMD ]] && ucode=(amd-ucode)
  sudo pacman -S --needed --noconfirm linux linux-headers linux-firmware mkinitcpio "${ucode[@]}"
  local loader verified=0
  loader=$(reset_bootloader)
  case $loader in
    grub)
      # CachyOS ships its own grub build: reinstall Arch's to the ESP, keep Windows in the menu.
      grub_refresh && verified=1 ;;
    limine)
      have limine-update && sudo limine-update >/dev/null 2>&1
      sudo grep -rqs 'vmlinuz-linux' /boot/limine.conf /boot/limine/limine.conf /efi/limine/limine.conf && verified=1 ;;
    systemd-boot)
      local entries=/boot/loader/entries opts
      [[ -d $entries ]] || entries=/efi/loader/entries
      if ! sudo grep -lqs 'vmlinuz-linux$' "$entries"/*.conf; then
        opts=$(sed -E 's/(^| )(BOOT_IMAGE|initrd)=[^ ]*//g' /proc/cmdline)
        printf 'title   Arch Linux\nlinux   /vmlinuz-linux\n%sinitrd  /initramfs-linux.img\noptions %s\n' \
          "$( ((${#ucode[@]})) && echo "initrd  /${ucode[0]}.img"$'\n')" "$opts" | sudo tee "$entries/arch.conf" >/dev/null
      fi
      sudo grep -lqs 'vmlinuz-linux$' "$entries"/*.conf && [[ -e /boot/vmlinuz-linux || -e /efi/vmlinuz-linux ]] && verified=1 ;;
  esac
  local -a old_kernels=()
  mapfile -t old_kernels < <(pacman -Qq | grep -E '^linux-(cachyos|zen|lts|hardened)[a-z0-9-]*$' | grep -v -- '-headers$' || true)
  local keep
  keep=$(reset_keep_list | sort -u)
  if ((verified)); then
    info "boot entry for the Arch kernel verified ($loader)"
  else
    warn "could not verify a boot entry for 'linux' ($loader): keeping ${old_kernels[*]:-the current kernel} installed"
    keep+=$'\n'$(printf '%s\n' "${old_kernels[@]}")
  fi

  # 6. Everything else goes: mark all as dependencies, re-mark the base, remove orphans.
  sudo pacman -D --asdeps $(pacman -Qqe) >/dev/null
  sudo pacman -D --asexplicit $(comm -12 <(pacman -Qq | sort) <(sort -u <<<"$keep")) >/dev/null
  local orphans round=0
  while orphans=$(pacman -Qqdt) && [[ -n $orphans ]] && ((round++ < 10)); do
    # shellcheck disable=SC2086
    sudo pacman -Rns --noconfirm $orphans || { warn "some packages could not be removed: $(paste -sd' ' <<<"$orphans")"; break; }
  done
  sudo systemctl disable display-manager.service >/dev/null 2>&1 || true
  ((verified)) && sudo mkinitcpio -P >/dev/null 2>&1 || true

  # 7. Old desktop configs out of the way (data stays).
  if [[ ${OMARCHY_SETUP_RESET_HOME:-ask} == yes ]] || { [[ ${OMARCHY_SETUP_RESET_HOME:-ask} == ask ]] &&
    confirm "Move the old desktop configs (~/.config, ~/.local, dotfiles) to ~/pre-reset-$(date +%Y%m%d)/?"; }; then
    local dest=$HOME/pre-reset-$(date +%Y%m%d-%H%M%S) f
    mkdir -p "$dest"
    for f in .config .local .cache .bashrc .bash_profile .zshrc .profile .xinitrc .gtkrc-2.0 .kde4 .mozilla; do
      [[ -e $HOME/$f && $HOME/$f != "$STATE_DIR"* ]] || continue
      mv "$HOME/$f" "$dest/" && info "moved ~/$f"
    done
    # This setup's own state (choices, logs) stays where it is.
    mkdir -p "$STATE_DIR" && [[ -d $dest/.local/state/omarchy-setup ]] && cp -a "$dest/.local/state/omarchy-setup/." "$STATE_DIR/"
    # So do credentials and the login shell's config: the credentials step would ask for them again.
    for f in .config/gh .config/git .config/omarchy-setup .config/fish .local/share/keyrings; do
      [[ -e $dest/$f && ! -e $HOME/$f ]] || continue
      mkdir -p "$HOME/$(dirname "$f")" && cp -a "$dest/$f" "$HOME/$f"
    done
  fi
  log "Reset done: $(pacman -Qq | wc -l) packages left. Omarchy and the setup come next."
}
