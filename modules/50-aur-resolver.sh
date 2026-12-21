# shellcheck shell=bash
register aur-resolver Tools "AUR resolver (ARM-aware installer, package holds) behind Omarchy's AUR menu" '[[ $ARCH == aarch64 ]]' true

run_aur_resolver() {
  local repo f
  repo=$(ensure_repo omarchy-aur-resolver) || return 1
  for f in "$repo"/bin/*; do link "$f" "$HOME/.local/bin/$(basename "$f")"; done
  if [[ ! -e $HOME/.config/omarchy/aur-resolver.json ]]; then
    mkdir -p "$HOME/.config/omarchy"
    backup "$HOME/.config/omarchy/aur-resolver.json"
    sed "s#\\\$HOME#$HOME#g" "$repo/config/aur-resolver.json" >"$HOME/.config/omarchy/aur-resolver.json"
  fi
}
