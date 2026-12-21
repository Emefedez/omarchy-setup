# shellcheck shell=bash
# This machine's own configs: devices/<model>/ (model from the firmware, e.g. lenovo-thinkpad-t480s).
#   monitors.lua  → ~/.config/hypr/monitors.lua
#   packages.txt  → installed
#   import.txt    → device-specific paths (EasyEffects presets, ...); their saved copies live in home/
#   home/         → copied into $HOME
#   post.sh       → run last (optional)
# After a reset the old configs sit in ~/pre-reset-*/: paths listed in import.txt that the repo does
# not have yet are imported from there into devices/<model>/home and committed, so they are kept.
register device Desktop "This machine's own configs (devices/<model>: monitors, speaker presets, packages)" \
  '[[ -d $SETUP_DIR/devices/$(machine_profile) ]]' true

run_device() {
  local dir=$SETUP_DIR/devices/$(machine_profile)
  if [[ ! -d $dir ]]; then
    info "no devices/$(machine_profile) yet; creating it (fill it with: capture.sh device)"
    mkdir -p "$dir/home"
    printf '# Paths (relative to $HOME) that belong to this machine.\n.config/hypr/monitors.lua\n' >"$dir/import.txt"
  fi
  device_import_from_reset "$dir"
  [[ -r $dir/packages.txt ]] && { mapfile -t pkgs < <(read_list "$dir/packages.txt"); install_packages "${pkgs[@]}"; }
  [[ -d $dir/home ]] && copy_tree "$dir/home" "$HOME"
  if [[ -r $dir/monitors.lua ]] && ! cmp -s "$dir/monitors.lua" "$HOME/.config/hypr/monitors.lua"; then
    backup "$HOME/.config/hypr/monitors.lua"
    install -Dm644 "$dir/monitors.lua" "$HOME/.config/hypr/monitors.lua"
  fi
  [[ -x $dir/post.sh ]] && "$dir/post.sh"
  hyprctl reload >/dev/null 2>&1 || true
  return 0
}

# Copy device paths the repo lacks from the newest ~/pre-reset-*/ into devices/<model>/home, commit.
device_import_from_reset() {
  local dir=$1 old path added=()
  old=$(ls -d "$HOME"/pre-reset-* 2>/dev/null | sort | tail -1 || true)
  [[ -n $old && -r $dir/import.txt ]] || return 0
  while read -r path; do
    [[ -z $path || $path == \#* ]] && continue
    [[ -e $dir/home/$path || ! -e $old/$path ]] && continue
    mkdir -p "$dir/home/$(dirname "$path")"
    cp -a "$old/$path" "$dir/home/$path" && added+=("$path")
  done <"$dir/import.txt"
  ((${#added[@]})) || return 0
  info "kept from the previous install: ${added[*]}"
  if git -C "$SETUP_DIR" rev-parse >/dev/null 2>&1; then
    git -C "$SETUP_DIR" add "$dir" &&
      git -C "$SETUP_DIR" commit -qm "devices/$(basename "$dir"): import ${added[*]} from the previous install" &&
      { github_ready && git -C "$SETUP_DIR" push -q || info "committed; push later with: git -C $SETUP_DIR push"; }
  fi
}
