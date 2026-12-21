# shellcheck shell=bash
# Bar layout (shell.json) and Omarchy menu additions (omarchy-menu.jsonc), adapted to this
# machine at install time:
#   * bar widgets / service plugins whose plugin is not installed are dropped
#     (m1-max.agents falls back to Omarchy's stock agents widget)
#   * a disabled stock plugin comes back when its replacement is missing (omarchy.polkit)
#   * menu rows get a "when" condition so tools that are not installed (muvm, Aurora, lmdeck,
#     ST-LINK, ...) hide themselves instead of failing
# Runs after the modules that install plugins.
register shell-layout Desktop "Bar layout + Omarchy menu additions (adapted to what is installed)" true true

run_shell_layout() {
  local src=$SETUP_DIR/home/.config/omarchy dest=$HOME/.config/omarchy
  mkdir -p "$dest/extensions"
  backup "$dest/shell.json"
  backup "$dest/extensions/omarchy-menu.jsonc"
  python3 - "$src/shell.json" "$dest/shell.json" "$dest/plugins" "$IS_APPLE" <<'PY'
import json, sys
from pathlib import Path
src, dest, plugins = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
data = json.loads(src.read_text())
installed = {p.name for p in plugins.iterdir()} if plugins.is_dir() else set()
fallback = {"m1-max.agents": "omarchy.agents"}
replaces = {"omarchy.polkit": "m1-max.polkit", "omarchy.agents": "m1-max.agents"}

def present(pid):
    return pid.startswith("omarchy.") or pid in installed

def walk(items):
    out = []
    for item in items:
        pid = item.get("id", "")
        if not present(pid):
            if pid in fallback:
                item = {"id": fallback[pid]}
            else:
                continue
        if isinstance(item.get("items"), list):
            item["items"] = walk(item["items"])
        out.append(item)
    return out

bar = data.get("bar", {})
# Intel/AMD/NVIDIA GPUs show up in the hardware monitor (Intel via the RC6 patch in patches/);
# the Apple GPU has no usable counter there.
if sys.argv[4] != "1":
    for side in bar.get("layout", {}).values():
        for item in side:
            if item.get("id") == "meviusisback.hw-monitor":
                item["showGpu"] = True
for side, items in bar.get("layout", {}).items():
    bar["layout"][side] = walk(items)
if not present(bar.get("id", "omarchy.bar")):
    bar["id"] = "omarchy.bar"
data["plugins"] = [p for p in data.get("plugins", []) if present(p.get("id", ""))]
data["disabledPlugins"] = [p for p in data.get("disabledPlugins", []) if replaces.get(p, "") in installed]
data["cloneSourceRestores"] = [p for p in data.get("cloneSourceRestores", []) if p in installed]
dest.write_text(json.dumps(data, indent=1) + "\n")
PY
  python3 - "$src/extensions/omarchy-menu.jsonc" "$dest/extensions/omarchy-menu.jsonc" "$HOME" "$SETUP_DIR" <<'PY'
import re, sys
src, dest, home, setup_dir = sys.argv[1:5]
text = open(src).read().replace("/home/m1-max/", home + "/")
# Commands a row needs, from its action; rows of Omarchy's own commands need nothing.
def requirement(action):
    m = re.search(r"\$HOME/\.local/bin/([\w.+-]+)", action)
    if m:
        return f"test -x $HOME/.local/bin/{m.group(1)}"
    m = re.search(r"omarchy-shell shell toggle ([\w.-]+)", action)
    if m and not m.group(1).startswith("omarchy."):
        return f"test -e $HOME/.config/omarchy/plugins/{m.group(1)}"
    for cmd in ("aurora-utility", "x86-app", "lmdeck", "focus-lock"):
        if re.search(rf"(^|[\s'/]){cmd}\b", action):
            return f"command -v {cmd} >/dev/null"
    return None

def add_when(match):
    body = match.group(0)
    if '"when"' in body:
        return body
    action = re.search(r'"action"\s*:\s*"((?:[^"\\]|\\.)*)"', body)
    need = requirement(action.group(1)) if action else None
    if not need:
        return body
    return body[:-1].rstrip() + f', "when": "{need}"' + "}"

# Each row is a flat object (no nested braces) that follows "id":
text = re.sub(r'(?s)(?<=:)\s*\{[^{}]*"action"[^{}]*\}', add_when, text)
# The setup itself, reopenable from the menu.
if '"setup.my-setup"' not in text:
    row = ('  "setup.my-setup": {"icon":"󰒓","label":"My Setup","aliases":["omarchy-setup","my-setup","dotfiles"],'
           '"description":"Pick components, keyboard, hotkeys and credentials; health check; undo",'
           '"action":"xdg-terminal-exec --app-id=org.omarchy.terminal ' + setup_dir + '/setup.sh"},\n')
    brace = text.index("{")
    text = text[:brace + 1] + "\n" + row + text[brace + 1:]
open(dest, "w").write(text)
PY
  hyprctl reload >/dev/null 2>&1 || true
}
