# shellcheck shell=bash
# Layout choice (TUI → Keyboard layout, stored as KEYBOARD= in the choices file):
#   es               standard Spanish for every keyboard
#   es_apple_builtin Apple ISO layout for the built-in Apple keyboard, Spanish for the rest (Mac default)
#   es_apple_all     Apple ISO layout for every keyboard (e.g. an Apple keyboard on a PC)
register keyboard Desktop "Keyboard layout (Spanish / Spanish Apple ISO) + 'keys' cheat sheet" true true

keyboard_default() { ((IS_APPLE)) && echo es_apple_builtin || echo es; }

run_keyboard() {
  local mode
  mode=$(choice KEYBOARD)
  mode=${mode:-$(keyboard_default)}
  copy_tree "$SETUP_DIR/home/.config/xkb" "$HOME/.config/xkb"
  copy_tree "$SETUP_DIR/home/.local/share/keyboard" "$HOME/.local/share/keyboard"
  local input=$HOME/.config/hypr/input.lua
  [[ -e $input ]] || { mkdir -p "$(dirname "$input")"; cp "$SETUP_DIR/home/.config/hypr/input.lua" "$input"; }
  backup "$input"
  python3 - "$input" "$mode" <<'PY'
import re, sys
path, mode = sys.argv[1:3]
text = open(path).read()
glob = "es_apple" if mode == "es_apple_all" else "es"
start, end = "-- >>> omarchy-setup keyboard", "-- <<< omarchy-setup keyboard"
lines = [start, f'-- Layout chosen in omarchy-setup ({mode}).',
         f'hl.config({{ input = {{ kb_layout = "{glob}", kb_variant = "" }} }})']
if mode == "es_apple_builtin":
    lines += ['-- Only the built-in Apple keyboard needs the custom ISO key positions.',
              'hl.device({ name = "apple-spi-keyboard", kb_layout = "es_apple", kb_variant = "" })']
lines.append(end)
block = "\n".join(lines) + "\n"
# Drop the hand-written versions of these lines (as captured from the Mac) and any older block.
text = re.sub(re.escape(start) + r".*?" + re.escape(end) + r"\n?", "", text, flags=re.S)
text = re.sub(r'(?m)^-- Standard Spanish for external keyboards.*\n', "", text)
text = re.sub(r'(?m)^hl\.config\(\{ input = \{ kb_layout = "[^"]*", kb_variant = "[^"]*" \} \}\)\n', "", text)
text = re.sub(r'(?m)^-- Only the built-in Apple keyboard needs.*\n', "", text)
text = re.sub(r'(?s)hl\.device\(\{\s*name = "apple-spi-keyboard",.*?\}\)\n', "", text)
open(path, "w").write(text.rstrip("\n") + "\n\n" + block)
PY
  # Text console too (TTY login, LUKS prompt use vconsole).
  if have localectl && [[ $(localectl status 2>/dev/null | sed -n 's/.*VC Keymap: //p') != es ]]; then
    sudo localectl set-keymap es || warn "could not set the console keymap"
  fi
  hyprctl reload >/dev/null 2>&1 || true
  info "Keyboard: $mode"
}
