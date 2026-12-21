# shellcheck shell=bash
# Shared helpers for setup.sh and its modules.

STATE_DIR=${XDG_STATE_HOME:-$HOME/.local/state}/omarchy-setup
SECRETS_DIR=${XDG_CONFIG_HOME:-$HOME/.config}/omarchy-setup/secrets
LOG_FILE=$STATE_DIR/setup.log
BACKUP_DIR=${BACKUP_DIR:-$STATE_DIR/backup-$(date +%Y%m%d-%H%M%S)}
GITHUB_OWNER=${GITHUB_OWNER:-Emefedez}
WORK=${WORK:-$HOME/Work}

have() { command -v "$1" >/dev/null 2>&1; }

log() {
  if have gum; then gum style --bold --foreground 2 "==> $*"; else printf '\033[32m==>\033[0m %s\n' "$*"; fi
  printf '[%s] %s\n' "$(date +%T)" "$*" >>"$LOG_FILE" 2>/dev/null || true
}
info() { printf '    %s\n' "$*"; printf '    %s\n' "$*" >>"$LOG_FILE" 2>/dev/null || true; }
warn() {
  if have gum; then gum style --foreground 3 "Warning: $*" >&2; else printf '\033[33mWarning:\033[0m %s\n' "$*" >&2; fi
  printf 'WARN %s\n' "$*" >>"$LOG_FILE" 2>/dev/null || true
}
die() { printf '\033[31mError:\033[0m %s\n' "$*" >&2; exit 1; }

# ---------------------------------------------------------------------------
# Hardware and system detection. Everything is read-only.
# ---------------------------------------------------------------------------
detect() {
  ARCH=$(uname -m)
  PAGESIZE=$(getconf PAGESIZE 2>/dev/null || echo 4096)
  IS_APPLE=0
  grep -q "apple," /proc/device-tree/compatible 2>/dev/null && IS_APPLE=1
  MODEL=""
  if [[ -r /proc/device-tree/model ]]; then
    MODEL=$(tr -d '\0' </proc/device-tree/model)
  elif [[ -r /sys/class/dmi/id/product_version ]]; then
    MODEL="$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null) $(cat /sys/class/dmi/id/product_version 2>/dev/null)"
  fi
  MODEL=${MODEL:-unknown}
  IS_THINKPAD=0
  if grep -qi thinkpad /sys/class/dmi/id/product_version /sys/class/dmi/id/product_family 2>/dev/null || [[ -e /proc/acpi/ibm/fan ]]; then
    IS_THINKPAD=1
  fi
  IS_LAPTOP=0
  compgen -G "/sys/class/power_supply/BAT*" >/dev/null && IS_LAPTOP=1
  RAM_GB=$(awk '/MemTotal/ { printf "%d", $2 / 1048576 + 0.5 }' /proc/meminfo)
  CPU_VENDOR=$(awk -F': ' '/vendor_id/ { print $2; exit }' /proc/cpuinfo)
  GPU_VENDORS=""
  DGPU=0
  if have lspci; then
    local gpus
    gpus=$(lspci -nn 2>/dev/null | grep -Ei 'vga|3d|display' || true)
    grep -qi nvidia <<<"$gpus" && GPU_VENDORS+="nvidia " && DGPU=1
    grep -qiE '\b(amd|ati|radeon)\b' <<<"$gpus" && GPU_VENDORS+="amd "
    grep -qi intel <<<"$gpus" && GPU_VENDORS+="intel "
    # AMD next to an Intel iGPU, or two AMD entries, means a discrete card.
    if grep -qiE '\b(amd|ati|radeon)\b' <<<"$gpus" && { grep -qi intel <<<"$gpus" || (( $(grep -ciE '\b(amd|ati|radeon)\b' <<<"$gpus") > 1 )); }; then
      DGPU=1
    fi
  fi
  ((IS_APPLE)) && GPU_VENDORS="apple"
  HAS_OMARCHY=0
  [[ -d /usr/share/omarchy || -d $HOME/.local/share/omarchy/bin ]] && have omarchy && HAS_OMARCHY=1
  # 16K/64K pages: x86 apps, Steam and FEX need muvm's 4K-page microVM.
  NEEDS_MUVM=0
  [[ $ARCH == aarch64 && $PAGESIZE != 4096 ]] && NEEDS_MUVM=1
  # Omarchy whose install was interrupted (packages in, provisioning not finished).
  OMARCHY_INCOMPLETE=0
  [[ -e $STATE_DIR/omarchy.in-progress ]] && OMARCHY_INCOMPLETE=1
  # Testing aid: pretend to be other hardware, e.g.
  #   OMARCHY_SETUP_OVERRIDE="IS_THINKPAD=1 RAM_GB=24 MODEL='LENOVO ThinkPad T480s'" ./setup.sh --list
  if [[ -n ${OMARCHY_SETUP_OVERRIDE:-} ]]; then
    eval "$OMARCHY_SETUP_OVERRIDE"
  fi
  export OMARCHY_INCOMPLETE ARCH PAGESIZE IS_APPLE MODEL IS_THINKPAD IS_LAPTOP RAM_GB CPU_VENDOR GPU_VENDORS DGPU HAS_OMARCHY NEEDS_MUVM
}

# Profile name for per-machine files (profiles/monitors/<profile>.lua).
machine_profile() {
  printf '%s' "$MODEL" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9]\+/-/g; s/^-//; s/-$//'
}

hardware_summary() {
  printf '%s · %s · %s GB RAM · %s pages · GPU: %s%s%s\n' "$MODEL" "$ARCH" "$RAM_GB" "$PAGESIZE" "${GPU_VENDORS:-unknown}" \
    "$( ((IS_THINKPAD)) && echo ' · ThinkPad')" "$( ((HAS_OMARCHY)) && echo ' · Omarchy installed' || echo ' · no Omarchy yet')"
}

# ---------------------------------------------------------------------------
# Packages
# ---------------------------------------------------------------------------
# ---------------------------------------------------------------------------
# Boot: GRUB on a shared ESP with Windows (dual boot). Nothing here touches partitions.
# ---------------------------------------------------------------------------
esp_path() { # mount point of the EFI system partition
  local m
  for m in /boot/efi /efi /boot; do
    [[ $(findmnt -no FSTYPE "$m" 2>/dev/null) == vfat ]] && { echo "$m"; return 0; }
  done
  return 1
}
has_windows() { # a Windows install that boots from the ESP
  local esp
  esp=$(esp_path) || return 1
  sudo test -e "$esp/EFI/Microsoft/Boot/bootmgfw.efi"
}
grub_bootloader_id() { # the EFI directory GRUB was installed under (\EFI\<id>\grubx64.efi)
  local esp id
  esp=$(esp_path) || return 1
  id=$(efibootmgr -v 2>/dev/null | grep -i 'grubx64.efi' | head -1 | sed -nE 's/.*\\EFI\\([^\\]+)\\grubx64\.efi.*/\1/Ip')
  [[ -z $id ]] && id=$(sudo find "$esp/EFI" -maxdepth 2 -iname grubx64.efi 2>/dev/null | head -1 | xargs -r dirname | xargs -r basename)
  echo "${id:-GRUB}"
}
# Reinstall GRUB's EFI binary to match the installed grub package, regenerate grub.cfg with
# os-prober, and keep Windows in the menu (restores the previous grub.cfg if it would vanish).
grub_refresh() {
  local esp id cfg=/boot/grub/grub.cfg had_windows=0
  # Only for x86_64 UEFI; Apple Silicon/Asahi boot chains (m1n1, Aurora) are never touched.
  [[ $(uname -m) == x86_64 && -d /sys/firmware/efi ]] || { warn "GRUB refresh is for x86_64 UEFI only; skipped"; return 1; }
  esp=$(esp_path) || { warn "no EFI system partition found; not touching GRUB"; return 1; }
  id=$(grub_bootloader_id)
  sudo grep -q "Windows Boot Manager" "$cfg" 2>/dev/null && had_windows=1
  install_packages grub efibootmgr os-prober
  if grep -q '^#\?GRUB_DISABLE_OS_PROBER' /etc/default/grub; then
    sudo sed -i 's/^#\?GRUB_DISABLE_OS_PROBER=.*/GRUB_DISABLE_OS_PROBER=false/' /etc/default/grub
  else
    sudo sed -i '$a\' /etc/default/grub  # a missing final newline would join the lines
    echo 'GRUB_DISABLE_OS_PROBER=false' | sudo tee -a /etc/default/grub >/dev/null
  fi
  # Arch's grub adds an "EFI BootNext" entry for every firmware boot option (USB FDD, PCI LAN, ...).
  if grep -q '^#\?GRUB_DISABLE_BOOTNEXT' /etc/default/grub; then
    sudo sed -i 's/^#\?GRUB_DISABLE_BOOTNEXT=.*/GRUB_DISABLE_BOOTNEXT=true/' /etc/default/grub
  else
    sudo sed -i '$a\' /etc/default/grub
    echo 'GRUB_DISABLE_BOOTNEXT=true' | sudo tee -a /etc/default/grub >/dev/null
  fi
  sudo cp "$cfg" "$cfg.before-omarchy-setup" 2>/dev/null || true
  sudo grub-install --target=x86_64-efi --efi-directory="$esp" --bootloader-id="$id" >/dev/null || {
    warn "grub-install failed; the previous GRUB stays in place"; return 1; }
  sudo grub-mkconfig -o "$cfg" >/dev/null 2>&1
  if ((had_windows)) || has_windows; then
    if ! sudo grep -q "Windows Boot Manager" "$cfg"; then
      warn "Windows vanished from the new GRUB menu; restoring the previous grub.cfg"
      sudo cp "$cfg.before-omarchy-setup" "$cfg"
      return 1
    fi
    info "GRUB reinstalled ($id on $esp); Windows is in the menu"
  else
    info "GRUB reinstalled ($id on $esp)"
  fi
  grub_first
  sudo grep -q 'vmlinuz-linux' "$cfg"
}

# Put GRUB's EFI entry first in the firmware boot order (Omarchy's Limine entry lands in front of it).
grub_first() {
  local id grub order
  [[ -d /sys/firmware/efi ]] && have efibootmgr || return 0
  id=$(grub_bootloader_id)
  grub=$(efibootmgr | grep -i "\\\\EFI\\\\$id\\\\grubx64.efi" | head -1 | sed -nE 's/^Boot([0-9A-Fa-f]{4}).*/\1/p')
  order=$(efibootmgr | sed -n 's/^BootOrder: //p')
  [[ -n $grub && -n $order && ${order%%,*} != "$grub" ]] || return 0
  sudo efibootmgr -q -o "$grub$(tr ',' '\n' <<<"$order" | grep -vx "$grub" | sed 's/^/,/' | tr -d '\n')" &&
    info "GRUB ($grub) is first in the firmware boot order again" ||
    warn "could not put GRUB first in the firmware boot order (efibootmgr -o)"
}

# Is Limine what actually boots this machine? (Omarchy installs its packages everywhere.)
# The entry this boot came from decides: Omarchy adds a Limine EFI entry even on GRUB machines.
limine_boots() {
  local current
  current=$(efibootmgr 2>/dev/null | sed -n 's/^BootCurrent: //p')
  [[ -n $current ]] && efibootmgr 2>/dev/null | grep -i "^Boot$current" | grep -qi 'limine' && return 0
  [[ -e /boot/grub/grub.cfg ]] && return 1
  bootctl is-installed >/dev/null 2>&1 && return 1
  [[ -e /boot/limine.conf || -e /boot/limine/limine.conf ]]
}

# Omarchy depends on limine-mkinitcpio-hook, which overrides mkinitcpio's install hook so new kernels
# go to the ESP for Limine. On GRUB/systemd-boot machines that leaves /boot/vmlinuz-linux stale after
# a kernel update (old kernel, new modules: broken boot). Remove the overrides and add a later hook
# that always installs kernel + initramfs to /boot with mkinitcpio's own script.
kernel_to_boot_hook() {
  limine_boots && return 0
  local f tmp
  for f in /etc/pacman.d/hooks/90-mkinitcpio-install.hook /etc/pacman.d/hooks/80-limine-efi-deploy.hook \
    /etc/pacman.d/hooks/60-limine-mkinitcpio-remove-pre.hook /etc/pacman.d/hooks/90-limine-mkinitcpio-remove-post.hook; do
    sudo test -e "$f" && pacman -Qoq "$f" 2>/dev/null | grep -q limine && sudo rm -f "$f" && info "disabled Limine hook $(basename "$f")"
  done
  tmp=$(mktemp)
  cat >"$tmp" <<'HOOK'
# omarchy-setup: this machine boots with GRUB/systemd-boot, not Limine. Whatever Limine's hooks do,
# install every new kernel and its initramfs to /boot the standard Arch way.
[Trigger]
Type = Path
Operation = Install
Operation = Upgrade
Target = usr/lib/modules/*/vmlinuz
Target = usr/lib/initcpio/*
Target = usr/lib/firmware/*
Target = usr/src/*/dkms.conf

[Action]
Description = Installing kernel and initramfs to /boot (GRUB)...
When = PostTransaction
Exec = /usr/share/libalpm/scripts/mkinitcpio install
NeedsTargets
HOOK
  sys_install 644 "$tmp" /etc/pacman.d/hooks/91-omarchy-setup-kernel-to-boot.hook
  # Omarchy commands (Plymouth, themes) rebuild with limine-mkinitcpio / limine-update when they
  # exist. /usr/local/bin comes first in PATH (and sudo's secure_path): plain mkinitcpio here.
  local name
  for name in limine-mkinitcpio limine-update; do
    cat >"$tmp" <<WRAP
#!/bin/sh
# omarchy-setup: this machine boots with GRUB/systemd-boot, not Limine.
if efibootmgr 2>/dev/null | grep -qi limine; then exec /usr/bin/$name "\$@"; fi
$([[ $name == limine-mkinitcpio ]] && echo 'exec mkinitcpio -P' || echo 'echo "limine-update: Limine is not the boot loader here; nothing to do"')
WRAP
    sys_install 755 "$tmp" "/usr/local/bin/$name"
  done
  rm -f "$tmp"
}

# An interrupted install (reboot, power loss) leaves pacman's lock behind.
pacman_unlock_if_stale() {
  local lock=/var/lib/pacman/db.lck
  [[ -e $lock ]] || return 0
  if pgrep -x 'pacman|yay|makepkg|paru' >/dev/null; then
    warn "pacman is busy (another install is running); waiting"
    while [[ -e $lock ]] && pgrep -x 'pacman|yay|makepkg|paru' >/dev/null; do sleep 5; done
  fi
  [[ -e $lock ]] && { warn "removing a stale pacman lock left by an interrupted install"; sudo rm -f "$lock"; }
  return 0
}

ensure_yay() {
  have yay && return 0
  log "Installing yay"
  # Omarchy's repo ships yay; building yay-bin next to it conflicts.
  sudo pacman -S --needed --noconfirm yay 2>/dev/null && return 0
  sudo pacman -S --needed --noconfirm git base-devel
  local tmp
  tmp=$(mktemp -d)
  git clone --depth 1 https://aur.archlinux.org/yay-bin.git "$tmp/yay-bin"
  (cd "$tmp/yay-bin" && makepkg -si --noconfirm --needed)
  rm -rf "$tmp"
}

# Install what is installable; report the rest instead of failing the module.
install_packages() {
  local -a want=() missing=() failed=()
  local pkg
  for pkg in "$@"; do
    [[ -n $pkg ]] && want+=("$pkg")
  done
  ((${#want[@]})) || return 0
  for pkg in "${want[@]}"; do
    pacman -Q "$pkg" >/dev/null 2>&1 || missing+=("$pkg")
  done
  ((${#missing[@]})) || { info "packages already installed"; return 0; }
  pacman_unlock_if_stale
  ensure_yay
  if ! yay -S --needed --noconfirm "${missing[@]}" </dev/null; then
    for pkg in "${missing[@]}"; do
      pacman -Q "$pkg" >/dev/null 2>&1 && continue
      yay -S --needed --noconfirm "$pkg" </dev/null || failed+=("$pkg")
    done
  fi
  ((${#failed[@]})) && warn "could not install: ${failed[*]}"
  return 0
}

# Package list files: one package per line, '#' comments allowed.
read_list() { grep -vE '^\s*(#|$)' "$1" 2>/dev/null | awk '{ print $1 }'; }

# ---------------------------------------------------------------------------
# Repos and files
# ---------------------------------------------------------------------------
github_ready() { have gh && gh auth status >/dev/null 2>&1; }

# ensure_repo NAME [BRANCH] -> prints the checkout path. Clones $GITHUB_OWNER/NAME
# into $WORK/NAME, or fast-forwards an existing clean checkout.
ensure_repo() {
  local name=$1 branch=${2:-} dir=$WORK/$1
  if [[ -d $dir/.git ]]; then
    if [[ -z $(git -C "$dir" status --porcelain) ]]; then
      git -C "$dir" pull --ff-only -q >/dev/null 2>&1 || warn "$name: could not fast-forward (kept as is)"
    fi
    printf '%s\n' "$dir"
    return 0
  fi
  mkdir -p "$WORK"
  if github_ready; then
    gh repo clone "$GITHUB_OWNER/$name" "$dir" -- -q ${branch:+--branch "$branch"} >&2 || return 1
  else
    git clone -q ${branch:+--branch "$branch"} "https://github.com/$GITHUB_OWNER/$name.git" "$dir" >&2 || {
      warn "$name: clone failed (private repos need the GitHub login from the credentials step)"
      return 1
    }
  fi
  printf '%s\n' "$dir"
}

# Undo bookkeeping for this run: replaced files are copied to $BACKUP_DIR, new ones are
# listed in $BACKUP_DIR/created.list (setup.sh --undo restores / removes them).
backup() {
  local target=$1
  if [[ ! -e $target && ! -L $target ]]; then
    mkdir -p "$BACKUP_DIR"
    printf '%s\n' "$target" >>"$BACKUP_DIR/created.list"
    return 0
  fi
  [[ -e $BACKUP_DIR/${target#"$HOME"/} || -L $BACKUP_DIR/${target#"$HOME"/} ]] && return 0
  local rel=${target#"$HOME"/}
  mkdir -p "$BACKUP_DIR/$(dirname "$rel")"
  cp -a "$target" "$BACKUP_DIR/$rel"
}

# link SRC DEST: symlink, backing up whatever was there unless it already points at SRC.
link() {
  local src=$1 dest=$2
  if [[ -L $dest && $(readlink -f "$dest") == "$(readlink -f "$src")" ]]; then
    return 0
  fi
  mkdir -p "$(dirname "$dest")"
  backup "$dest"
  rm -rf "$dest"
  ln -s "$src" "$dest"
}

# copy_tree SRC DEST [EXCLUDE-REGEX]: copy files, backing up the ones that differ, and expand
# the $HOME placeholder capture.sh wrote into JSON settings (where no shell expands it).
copy_tree() {
  local src=$1 dest=$2 exclude=${3:-} file rel target
  while IFS= read -r -d '' file; do
    rel=${file#"$src"/}
    [[ -n $exclude && $rel =~ $exclude ]] && continue
    target=$dest/$rel
    if [[ -e $target ]] && cmp -s "$file" "$target"; then
      continue
    fi
    mkdir -p "$(dirname "$target")"
    backup "$target"
    cp -a "$file" "$target"
    case $target in
      *.json) sed -i "s#\\\$HOME#$HOME#g" "$target" ;;
    esac
  done < <(find "$src" \( -type f -o -type l \) -print0)
}

# Prompts ------------------------------------------------------------------
ask() { # ask "Prompt" [default] -> value ("" means skipped)
  if have gum; then
    gum input --prompt "$1: " --placeholder "${2:-Enter to skip}" --value "${2:-}"
  else
    local v
    read -r -p "$1${2:+ [$2]}: " v </dev/tty
    printf '%s' "${v:-${2:-}}"
  fi
}
ask_secret() { # ask_secret "Prompt" -> value ("" means skipped)
  if have gum; then
    gum input --password --prompt "$1: " --placeholder "Enter to skip"
  else
    local v
    read -r -s -p "$1 (Enter to skip): " v </dev/tty
    echo >&2
    printf '%s' "$v"
  fi
}
confirm() {
  [[ ${ASSUME_YES:-0} == 1 ]] && return 0
  if have gum; then gum confirm "$1"; else
    local v
    read -r -p "$1 [y/N] " v </dev/tty
    [[ $v == [yY]* ]]
  fi
}

# Write a secret file only readable by the user.
write_secret() {
  local file=$1 value=$2
  mkdir -p "$(dirname "$file")"
  (umask 077 && printf '%s\n' "$value" >"$file")
}

# Root-owned files: install with sudo, remembering what was there for --undo.
sys_install() { # sys_install MODE SRC DEST
  local mode=$1 src=$2 dest=$3
  mkdir -p "$BACKUP_DIR/system"
  if sudo test -e "$dest"; then
    sudo cmp -s "$src" "$dest" && return 0
    [[ -e $BACKUP_DIR/system$dest ]] || { mkdir -p "$(dirname "$BACKUP_DIR/system$dest")"; sudo cat "$dest" >"$BACKUP_DIR/system$dest"; }
  else
    printf '%s\n' "$dest" >>"$BACKUP_DIR/created-system.list"
  fi
  sudo install -Dm"$mode" "$src" "$dest"
}

# Per-machine choices made in the TUI (KEY=value lines).
CHOICES=$STATE_DIR/choices
choice() { [[ -r $CHOICES ]] && sed -n "s/^$1=//p" "$CHOICES" | tail -1; return 0; }
set_choice() {
  mkdir -p "$STATE_DIR"
  touch "$CHOICES"
  sed -i "/^$1=/d" "$CHOICES"
  printf '%s=%s\n' "$1" "$2" >>"$CHOICES"
}

mark_done() { mkdir -p "$STATE_DIR"; touch "$STATE_DIR/done.$1"; }
is_done() { [[ -e $STATE_DIR/done.$1 ]]; }
