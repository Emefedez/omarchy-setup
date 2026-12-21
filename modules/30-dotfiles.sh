# shellcheck shell=bash
register dotfiles Desktop "Dotfiles: Hyprland look/rules, Neovim, tmux, bash, git, terminals, Omarchy hooks, helper scripts" true true

# Handled by their own modules (hotkeys, keyboard, vscode, shell-layout).
DOTFILES_EXCLUDE='^(\.config/hypr/bindings\.lua|\.config/hypr/input\.lua|\.config/xkb/|\.local/share/keyboard/|\.config/Code/|\.config/omarchy/shell\.json|\.config/omarchy/extensions/)'

run_dotfiles() {
  copy_tree "$SETUP_DIR/home" "$HOME" "$DOTFILES_EXCLUDE"
  # hyprland.lua needs Omarchy's bootstrap and takes precedence over hyprland.conf: without Omarchy
  # it breaks the whole desktop, so park it until the omarchy component restores it.
  local hypr=$HOME/.config/hypr
  if ((!HAS_OMARCHY)) && [[ -e $hypr/hyprland.lua && -e $hypr/hyprland.conf ]]; then
    mv -f "$hypr/hyprland.lua" "$hypr/hyprland.lua.omarchy"
    info "Omarchy not installed: hyprland.lua parked as hyprland.lua.omarchy (hyprland.conf stays active)"
  fi
  # input.lua (gestures, tap-to-click); the keyboard module then writes its layout block into it.
  local input=$HOME/.config/hypr/input.lua
  if ! cmp -s "$SETUP_DIR/home/.config/hypr/input.lua" "$input"; then
    backup "$input"
    install -Dm644 "$SETUP_DIR/home/.config/hypr/input.lua" "$input"
  fi
  chmod +x "$HOME"/.local/bin/* 2>/dev/null || true
  # bash is the login shell (the .bashrc above: completion + ble.sh suggestions).
  if [[ $(getent passwd "$USER" | cut -d: -f7) != */bash ]]; then
    sudo chsh -s /bin/bash "$USER" && info "login shell set to bash (new terminals and logins)" ||
      warn "could not set bash as the login shell (chsh -s /bin/bash)"
  fi
  touch "$HOME/.bashrc.local" && chmod 600 "$HOME/.bashrc.local"
  # configs alias opens this guide (the Mac kept it in the omarchy-mac checkout).
  sed -i 's#\$HOME/.local/share/omarchy/configs-guide.md#$HOME/.local/share/omarchy-setup/configs-guide.md#' "$HOME/.bashrc"
  # Theme and font in use on the machine the files were captured from.
  if [[ -r $SETUP_DIR/manifests/omarchy-look.conf ]] && have omarchy; then
    local THEME="" FONT=""
    # shellcheck source=/dev/null
    source <(sed -E "s/^([A-Z]+)=(.*)$/\1='\2'/" "$SETUP_DIR/manifests/omarchy-look.conf")
    [[ -n $THEME && $(omarchy theme current 2>/dev/null) != "$THEME" ]] && { omarchy theme set "$THEME" >/dev/null 2>&1 || warn "theme $THEME not applied"; }
    [[ -n $FONT && $(omarchy font current 2>/dev/null) != "$FONT" ]] && { omarchy font set "$FONT" >/dev/null 2>&1 || warn "font $FONT not applied"; }
  fi
  # udev rules: WebHID access for my Keychron keyboard, ST-LINK probes.
  local rule changed=0
  for rule in "$SETUP_DIR"/system/udev/*.rules; do
    [[ -e $rule ]] || continue
    cmp -s "$rule" "/etc/udev/rules.d/$(basename "$rule")" 2>/dev/null && continue
    sys_install 644 "$rule" "/etc/udev/rules.d/$(basename "$rule")"
    changed=1
  done
  ((changed)) && sudo udevadm control --reload-rules && sudo udevadm trigger
  hyprctl reload >/dev/null 2>&1 || true
}
