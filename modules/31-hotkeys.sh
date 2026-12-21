# shellcheck shell=bash
register hotkeys Desktop "My hotkeys (hypr/bindings.lua): ISO key maximize, transparency, tmux terminal, brightness/DDC, VM paste, ..." true true

# Prints "COMBO<TAB>Description" for every o.bind in a bindings.lua.
list_hotkeys() {
  local file=${1:-$SETUP_DIR/home/.config/hypr/bindings.lua}
  {
    sed -nE 's/^[[:space:]]*o\.bind\("([^"]+)",[[:space:]]*"([^"]+)".*/\1\t\2/p' "$file"
    # hl.bind lines have no description: show the dispatcher instead.
    sed -nE 's/^[[:space:]]*hl\.bind\("([^"]+)",[[:space:]]*hl\.dsp\.(global\("([^"]+)"\)|[a-z_.]+).*/\1\t\3/p' "$file" |
      sed -E 's/\t[^:]*:/\t/; s/\t(.+)$/\t\1 (app shortcut)/'
  } | sed -E 's/masculine/º (key left of 1)/'
}

run_hotkeys() {
  local src=$SETUP_DIR/home/.config/hypr/bindings.lua dest=$HOME/.config/hypr/bindings.lua
  if ! cmp -s "$src" "$dest"; then
    backup "$dest"
    install -Dm644 "$src" "$dest"
  fi
  [[ -r $HOME/.local/share/aurora-utility/brightness-key.py ]] ||
    warn "brightness keys need the display tooling from the 'plugins' module"
  hyprctl reload >/dev/null 2>&1 || true
  info "$(list_hotkeys | wc -l) custom hotkeys installed (see: setup.sh → Hotkeys)"
}

# ---------------------------------------------------------------------------
# Working with the hotkeys currently set up on this machine (menu: Hotkeys).
# ---------------------------------------------------------------------------
HOTKEYS_LIVE=$HOME/.config/hypr/bindings.lua
HOTKEYS_BACKUPS=$STATE_DIR/hotkeys-backups

hotkeys_backup() { # copy the current bindings.lua aside; prints the backup path
  [[ -e $HOTKEYS_LIVE ]] || return 0
  mkdir -p "$HOTKEYS_BACKUPS"
  local dest
  dest="$HOTKEYS_BACKUPS/bindings-$(date +%Y%m%d-%H%M%S).lua"
  cp -a "$HOTKEYS_LIVE" "$dest" && printf '%s\n' "$dest"
}

# Reload Hyprland and print Hyprland's own config errors (if it is running here).
hotkeys_reload() {
  [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]] && have hyprctl || return 0
  hyprctl reload >/dev/null 2>&1 || true
  hyprctl configerrors 2>/dev/null | sed '/^\s*$/d'
}

hotkeys_check() { # TSV rows: status keys action note (current file by default)
  python3 "$SETUP_DIR/lib/hotkeys_check.py" "${1:-$HOTKEYS_LIVE}"
}
