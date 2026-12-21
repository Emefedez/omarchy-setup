# shellcheck shell=bash
register aurora "Asahi / ARM" "Aurora kernel utility (updates, kernel cleanup, GRUB order) for linux-aurora" \
  'pacman -Q linux-aurora >/dev/null 2>&1' '((IS_APPLE))'

run_aurora() {
  local repo
  repo=$(ensure_repo omarchy-arm64) || return 1
  link "$repo/aurora/aurora-utility.sh" "$HOME/.local/bin/aurora-utility"
  link "$repo/aurora/aurora-utility.sh" "$HOME/.local/bin/aurora-update"
  sys_install 755 "$repo/aurora/aurora-utility.sh" /usr/local/bin/aurora-utility
  sys_install 644 "$repo/system/etc/systemd/system/aurora-grub-order.service" /etc/systemd/system/aurora-grub-order.service
  sys_install 644 "$repo/system/etc/systemd/system/aurora-grub-order.path" /etc/systemd/system/aurora-grub-order.path
  sudo systemctl daemon-reload
  sudo systemctl enable --now aurora-grub-order.path
}
