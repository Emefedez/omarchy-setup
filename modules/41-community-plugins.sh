# shellcheck shell=bash
register community-plugins Desktop "Community plugins: expose switcher, omaplug, tray, macnook, removable drives, hw monitor, notification center" true true

run_community_plugins() {
  local id url branch def when dir
  while read -r id url branch def when; do
    [[ -z $id || $id == \#* ]] && continue
    [[ $def == off ]] && continue
    [[ $when == apple ]] && ((!IS_APPLE)) && continue
    dir=$HOME/.config/omarchy/plugins/$id
    if [[ -d $dir/.git ]]; then
      git -C "$dir" pull -q --ff-only 2>/dev/null || info "$id: kept local version"
    else
      [[ -e $dir ]] && backup "$dir" && rm -rf "$dir"
      backup "$dir"
      git clone -q --depth 1 --branch "$branch" "$url" "$dir" || { warn "$id: clone failed"; continue; }
    fi
    if [[ -e $SETUP_DIR/patches/$id.patch ]] && git -C "$dir" apply --check "$SETUP_DIR/patches/$id.patch" 2>/dev/null; then
      git -C "$dir" apply "$SETUP_DIR/patches/$id.patch" && info "$id: local patch applied"
    fi
    # Plugins that ship a CLI (omdrop) expect it on PATH.
    [[ -x $dir/bin/omdrop ]] && link "$dir/bin/omdrop" "$HOME/.local/bin/omdrop"
  done <"$SETUP_DIR/manifests/community-plugins.txt"
}
