# shellcheck shell=bash
register fan-control Hardware "Fan control + thermals in the bar (Apple SMC or ThinkPad EC backend)" \
  '((IS_APPLE || IS_THINKPAD))' '((IS_APPLE || IS_THINKPAD))'

run_fan_control() {
  local id=io.github.lukasmoriarty.applesiliconthermals dir
  dir=$HOME/.config/omarchy/plugins/$id
  if [[ -d $dir/.git ]]; then
    git -C "$dir" pull -q --ff-only 2>/dev/null || info "thermals: kept local version"
  else
    backup "$dir"
    if github_ready; then
      gh repo clone Emefedez/AppleSiliconThermals-custom "$dir" -- -q --branch custom
    else
      git clone -q --branch custom https://github.com/Emefedez/AppleSiliconThermals-custom.git "$dir"
    fi
  fi
  # Root broker + sudoers rule (+ thinkpad_acpi fan_control=1 on ThinkPads).
  bash "$dir/system/install.sh"
}
