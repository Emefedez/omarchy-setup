# shellcheck shell=bash
# muvm runs x86/4K-page software (Steam/Proton, FEX apps) in a microVM. Only needed when the host
# kernel uses 16K/64K pages (Asahi); the performance governor service keeps the VM's GPU fed.
register muvm "Asahi / ARM" "muvm for 16K-page hosts: Steam/Proton + x86 apps, CPU boost service, GPU/RAM menus" \
  '((NEEDS_MUVM))' '((NEEDS_MUVM))'

run_muvm() {
  local repo f
  repo=$(ensure_repo omarchy-arm64) || return 1
  install_packages muvm FEX-Emu fex-emu-rootfs-arch
  for f in muvm muvm-run muvm-profile-run omarchy-muvm-governor-menu omarchy-muvm-governor-toggle omarchy-muvm-gpu-menu \
    omarchy-muvm-profile-menu omarchy-muvm-stop; do
    link "$repo/bin/$f" "$HOME/.local/bin/$f"
  done
  for f in muvm-governor-mode muvm-gpu-mode muvm-profile; do
    [[ -e $HOME/.config/omarchy/$f ]] || { backup "$HOME/.config/omarchy/$f"; cp "$repo/home/.config/omarchy/$f" "$HOME/.config/omarchy/$f"; }
  done
  sys_install 755 "$repo/system/usr/local/bin/muvm-perf-governor" /usr/local/bin/muvm-perf-governor
  sys_install 644 "$repo/system/etc/default/muvm-perf-governor" /etc/default/muvm-perf-governor
  sys_install 644 "$repo/system/etc/systemd/system/muvm-perf-governor.service" /etc/systemd/system/muvm-perf-governor.service
  sudo systemctl daemon-reload
  sudo systemctl enable --now muvm-perf-governor.service
}
