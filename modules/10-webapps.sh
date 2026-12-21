# shellcheck shell=bash
# Web apps: my own ones (captured from the Mac: CyberChef, EasyEDA, ...) are always restored.
# Omarchy's shipped ones are a choice: the ones I kept on the Mac (omarchy-webapps-kept.txt)
# are preselected, the rest are removed. Pick them in the menu (Web apps) or set
# WEBAPPS_KEEP=Discord,WhatsApp in the choices file.
register webapps Desktop "Web apps: restore mine; keep only the Omarchy ones I pick, remove the rest" true true

omarchy_webapps() { # names of Omarchy's shipped web apps
  local f
  for f in /usr/share/omarchy/applications/*.desktop; do
    grep -q 'Exec=omarchy-launch-webapp\|Exec=omarchy-webapp-handler' "$f" && basename "$f" .desktop
  done
  return 0
}

webapps_keep() {
  local keep
  keep=$(choice WEBAPPS_KEEP)
  if [[ -n $keep ]]; then tr ',' '\n' <<<"$keep"; else cat "$SETUP_DIR/manifests/omarchy-webapps-kept.txt" 2>/dev/null; fi
}

run_webapps() {
  local apps=$HOME/.local/share/applications name
  mkdir -p "$apps"
  # Mine.
  copy_tree "$SETUP_DIR/home/.local/share/applications" "$apps"
  copy_tree "$SETUP_DIR/home/.local/share/icons" "$HOME/.local/share/icons"
  # Omarchy's: keep the chosen ones (restoring them from Omarchy if missing), drop the rest.
  local keep
  keep=$(webapps_keep)
  while read -r name; do
    [[ -z $name ]] && continue
    if grep -qxF "$name" <<<"$keep"; then
      [[ -e $apps/$name.desktop ]] || { backup "$apps/$name.desktop"; cp "/usr/share/omarchy/applications/$name.desktop" "$apps/"; }
    elif [[ -e $apps/$name.desktop ]]; then
      backup "$apps/$name.desktop"
      rm -f "$apps/$name.desktop"
      info "removed web app $name"
    fi
  done < <(omarchy_webapps)
  # Omarchy reads this flag before restoring preinstalls on updates.
  mkdir -p "$HOME/.local/state/omarchy"
  touch "$HOME/.local/state/omarchy/preinstalls-removed"
  update-desktop-database "$apps" >/dev/null 2>&1 || true
}
