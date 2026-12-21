# shellcheck shell=bash
# GRUB machines (e.g. dual boot with Windows): keep the EFI binary in step with the grub package and
# Windows in the menu. Kernel updates need nothing (GRUB boots /boot/vmlinuz-linux by name); grub
# package updates need grub-install, which this pacman hook runs, followed by grub-mkconfig.
register boot Hardware "Boot: GRUB stays bootable after updates; os-prober keeps Windows in the menu" \
  '[[ $ARCH == x86_64 && -e /boot/grub/grub.cfg ]]' '[[ $ARCH == x86_64 && -e /boot/grub/grub.cfg ]]'

run_boot() {
  kernel_to_boot_hook
  if [[ ! -d /sys/firmware/efi ]]; then
    # BIOS GRUB: nothing to reinstall on an ESP; just rebuild the menu.
    sudo grub-mkconfig -o /boot/grub/grub.cfg >/dev/null 2>&1 && info "GRUB menu rebuilt (BIOS)"
    return 0
  fi
  grub_refresh || return 1
  local esp id hook
  esp=$(esp_path)
  id=$(grub_bootloader_id)
  hook=$(mktemp)
  cat >"$hook" <<HOOK
# omarchy-setup: reinstall GRUB's EFI binary when the grub package changes (a stale core image with
# new modules can fail to boot), then rebuild the menu (os-prober keeps Windows in it).
[Trigger]
Type = Package
Operation = Upgrade
Target = grub

[Action]
Description = Reinstalling GRUB to the EFI partition ($id)...
When = PostTransaction
Exec = /bin/sh -c 'grub-install --target=x86_64-efi --efi-directory=$esp --bootloader-id=$id && grub-mkconfig -o /boot/grub/grub.cfg'
HOOK
  sys_install 644 "$hook" /etc/pacman.d/hooks/90-grub-install.hook
  rm -f "$hook"
  info "pacman hook installed: GRUB is reinstalled on every grub update"
}
