# shellcheck shell=bash
# Health check: verifies what the other modules set up. Read-only; prints ✓ / ! / ✗ per item
# and fails (non-zero) when something is broken.
register check Base "Health check: configs load, links resolve, services run, nothing missing" true true

CHECK_FAIL=0
CHECK_WARN=0
ok() { printf '  \033[32m✓\033[0m %s\n' "$*"; }
soft() { printf '  \033[33m!\033[0m %s\n' "$*"; CHECK_WARN=$((CHECK_WARN + 1)); }
bad() { printf '  \033[31m✗\033[0m %s\n' "$*"; CHECK_FAIL=$((CHECK_FAIL + 1)); }
section() { printf '\n\033[1m%s\033[0m\n' "$*"; }

run_check() {
  section "System"
  ((HAS_OMARCHY)) && ok "Omarchy $(omarchy version 2>/dev/null | head -1)" || bad "Omarchy is not installed"
  ok "$(hardware_summary)"

  section "Desktop"
  if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]] && have hyprctl; then
    local errors
    errors=$(hyprctl configerrors 2>/dev/null | sed '/^\s*$/d')
    [[ -z $errors ]] && ok "Hyprland config loads without errors" || bad "Hyprland config errors: $errors"
  else
    soft "Hyprland is not running here (config not validated; run the check inside the desktop)"
  fi
  if [[ -r $HOME/.config/hypr/bindings.lua ]]; then
    local hk total=0 broken=0 status keys label note
    while IFS=$'\t' read -r status keys label note; do
      total=$((total + 1))
      [[ $status == error ]] || continue
      broken=$((broken + 1))
      bad "hotkey $keys ($label): $note"
    done < <(python3 "$SETUP_DIR/lib/hotkeys_check.py" "$HOME/.config/hypr/bindings.lua")
    ((broken)) || ok "hotkeys: all $total custom bindings resolve (commands, dispatchers, plugins)"
  else
    soft "no custom hotkeys (hypr/bindings.lua)"
  fi
  local layout
  layout=$(grep -v '^[[:space:]]*--' "$HOME/.config/hypr/input.lua" 2>/dev/null | sed -nE 's/.*kb_layout = "([^"]+)".*/\1/p' | tr '\n' ' ')
  [[ -n $layout ]] && ok "keyboard layouts: $layout" || soft "no keyboard layout set in hypr/input.lua"
  if grep -q es_apple "$HOME/.config/hypr/input.lua" 2>/dev/null; then
    [[ -r $HOME/.config/xkb/symbols/es_apple ]] && ok "es_apple xkb layout present" || bad "input.lua uses es_apple but ~/.config/xkb/symbols/es_apple is missing"
  fi
  if [[ -r $HOME/.config/omarchy/shell.json ]]; then
    local missing
    missing=$(python3 - "$HOME/.config/omarchy" <<'PY'
import json, sys
from pathlib import Path
base = Path(sys.argv[1])
data = json.loads((base / "shell.json").read_text())
ids = set()
def walk(items):
    for i in items:
        ids.add(i.get("id", ""))
        walk(i.get("items", []))
for items in data.get("bar", {}).get("layout", {}).values():
    walk(items)
ids |= {p.get("id", "") for p in data.get("plugins", [])}
print(" ".join(sorted(i for i in ids if i and not i.startswith("omarchy.") and not (base / "plugins" / i).exists())))
PY
)
    [[ -z $missing ]] && ok "bar layout: every plugin is installed" || bad "bar layout references missing plugins: $missing"
  fi
  if [[ -r $HOME/.config/omarchy/extensions/omarchy-menu.jsonc ]]; then
    python3 - "$HOME/.config/omarchy/extensions/omarchy-menu.jsonc" <<'PY' && ok "Omarchy menu additions parse" || bad "omarchy-menu.jsonc does not parse"
import json, re, sys
t = open(sys.argv[1]).read()
t = re.sub(r'(?m)^\s*//.*$', '', t)
t = re.sub(r',(\s*[}\]])', r'\1', t)
json.loads(t)
PY
  fi

  section "Links and files"
  local broken=() f
  for f in "$HOME"/.local/bin/* "$HOME"/.config/omarchy/plugins/* "$HOME"/.local/share/aurora-utility "$HOME"/.local/share/kali-terminal \
    "$HOME"/.local/lib/qemu-vm-manager "$HOME"/.config/systemd/user/*.service; do
    [[ -L $f && ! -e $f ]] && broken+=("${f/#$HOME/\~}")
  done
  ((${#broken[@]})) && bad "broken links: ${broken[*]}" || ok "no broken links in ~/.local/bin, plugins, services"
  bash -n "$HOME/.bashrc" 2>/dev/null && ok "~/.bashrc parses" || bad "~/.bashrc has a syntax error"
  if have nvim && [[ -d $HOME/.config/nvim ]]; then
    timeout 60 nvim --headless "+lua vim.defer_fn(function() vim.cmd('qa!') end, 100)" >/dev/null 2>&1 && ok "Neovim starts" || soft "Neovim did not start cleanly headless"
  fi
  [[ -n $(git config --global user.name 2>/dev/null) ]] && ok "git identity: $(git config --global user.name)" || soft "git identity not set (setup.sh credentials)"

  if [[ -e /etc/sddm.conf.d ]] && ! grep -rqs '^\[Autologin\]' /etc/sddm.conf.d; then
    if sudo -n grep -qx "User=$USER" /var/lib/sddm/state.conf 2>/dev/null; then
      ok "login screen signs in as $USER"
    else
      bad "the login screen has no user ($USER missing from /var/lib/sddm/state.conf): every password is rejected"
    fi
  fi

  section "Boot"
  if [[ -e /boot/grub/grub.cfg ]]; then
    if sudo -n grep -q 'vmlinuz-linux' /boot/grub/grub.cfg 2>/dev/null; then
      ok "GRUB has an entry for the Arch kernel"
    else
      soft "could not read /boot/grub/grub.cfg (sudo) or it has no linux entry"
    fi
    if has_windows 2>/dev/null; then
      sudo -n grep -q "Windows Boot Manager" /boot/grub/grub.cfg 2>/dev/null && ok "Windows is in the GRUB menu" ||
        bad "Windows is installed but missing from the GRUB menu (setup.sh boot)"
    fi
    [[ -e /etc/pacman.d/hooks/90-grub-install.hook ]] && ok "GRUB is reinstalled on grub updates" ||
      soft "no grub-install hook (setup.sh boot)"
  fi
  if [[ -e /boot/vmlinuz-linux ]] && pacman -Q linux >/dev/null 2>&1; then
    local pkgver
    pkgver=$(pacman -Q linux | awk '{ print $2 }')
    if [[ $(uname -r) == "${pkgver%.*}"* || $(uname -r) == "${pkgver/.arch/-arch}"* ]]; then
      ok "running the installed kernel ($(uname -r))"
    else
      soft "kernel $pkgver is installed, $(uname -r) is running (reboot to use it)"
    fi
  fi

  section "Services and tools"
  svc_user() { systemctl --user is-enabled "$1" >/dev/null 2>&1 || return 0; systemctl --user is-active --quiet "$1" && ok "$1 running" || soft "$1 enabled but not running"; }
  svc_sys() { systemctl is-enabled "$1" >/dev/null 2>&1 || return 0; systemctl is-active --quiet "$1" && ok "$1 running" || bad "$1 enabled but not running"; }
  svc_user aurora-software-brightness.service
  svc_user lmdeck.service
  svc_sys muvm-perf-governor.service
  svc_sys throttled.service
  svc_sys aurora-grub-order.path
  [[ -x $HOME/.local/share/aurora-utility/software-brightness/dimmer ]] && ok "software brightness dimmer built" ||
    { [[ -d $HOME/.local/share/aurora-utility ]] && bad "software brightness dimmer not built"; }
  if ((IS_THINKPAD || IS_APPLE)); then
    if [[ -x /usr/local/libexec/thinkpad-fan-control || -x /usr/local/libexec/apple-silicon-fan-control ]]; then
      ok "fan control broker installed"
      if ((IS_THINKPAD)); then
        [[ $(cat /sys/module/thinkpad_acpi/parameters/fan_control 2>/dev/null) == Y ]] && ok "thinkpad_acpi fan_control enabled" ||
          soft "thinkpad_acpi fan_control not active yet (reboot)"
      fi
    else
      soft "fan control broker not installed (fan-control module)"
    fi
  fi
  have qemu-vm-mcp && { have claude && claude mcp get qemu-vm >/dev/null 2>&1 && ok "qemu-vm MCP server registered" || soft "qemu-vm MCP server not registered with Claude Code"; }

  section "Credentials"
  if [[ -s $STATE_DIR/skipped-credentials ]]; then
    soft "skipped: $(tr '\n' ' ' <"$STATE_DIR/skipped-credentials")(setup.sh credentials)"
  else
    ok "nothing skipped"
  fi

  printf '\n%s problem(s), %s warning(s)\n' "$CHECK_FAIL" "$CHECK_WARN"
  ((CHECK_FAIL == 0))
}
