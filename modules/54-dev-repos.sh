# shellcheck shell=bash
register dev-repos Tools "Clone my project repos into ~/Work (lmdeck, t1code, r-commander-play, dlps-client-ps5, ...)" false true

DEV_REPOS=(lmdeck t1code r-commander-play dlps-client-ps5 stlink-autodebug asahi-windows-arm-vm AppleSiliconThermals-custom
  omarchy-plugins omarchy-aur-resolver qemu-vm-manager)

run_dev_repos() {
  local r
  for r in "${DEV_REPOS[@]}"; do
    ensure_repo "$r" >/dev/null || warn "$r: not cloned"
  done
  # t1code is a fork: keep upstream as a second remote.
  [[ -d $WORK/t1code/.git ]] && ! git -C "$WORK/t1code" remote get-url upstream >/dev/null 2>&1 &&
    git -C "$WORK/t1code" remote add upstream https://github.com/maria-rcks/t1code.git
  return 0
}
