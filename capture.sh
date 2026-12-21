#!/usr/bin/env bash
# capture.sh — copy this machine's live tools and dotfiles into the repo checkouts.
#
# Read-only on the live system: it only reads from $HOME, /usr/local and /etc and
# writes into the checkouts below (default ~/Work/<repo>). Review with
# `git -C <repo> diff` and commit as usual. Secrets never go into the tool repos: files
# that hold them are scrubbed here (see scrub_*); the values go only to the private
# omarchy-secrets repo (target `secrets`), which setup.sh's credentials step applies.
#
#   ./capture.sh            capture every repo
#   ./capture.sh plugins    capture one (setup|plugins|aur|vmm|arm64|secrets|device)
#   ./capture.sh --commit   commit each repo as "capture from <host>" (then review and push)
#   ./capture.sh --force    take this machine's files even where the repo changed elsewhere
#   WORK=~/src ./capture.sh capture into another parent directory
set -euo pipefail

WORK=${WORK:-$HOME/Work}
here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

declare -A REPO=(
  [setup]="$here"
  [plugins]="$WORK/omarchy-plugins"
  [aur]="$WORK/omarchy-aur-resolver"
  [vmm]="$WORK/qemu-vm-manager"
  [arm64]="$WORK/omarchy-arm64"
  [secrets]="$WORK/omarchy-secrets"
)

EXCLUDES=(--exclude '__pycache__' --exclude '*.pyc' --exclude '*.bak' --exclude '*.bak.*' --exclude '*.bak-*'
  --exclude '*.before-*' --exclude '*.before_*' --exclude '.omaplug-*' --exclude '*.lock' --exclude '.git')

# put REPO SRC DEST [rsync args...] — SRC may be a file or a directory; missing
# sources are reported and skipped, so the script runs on any machine.
put() {
  local repo=${REPO[$1]} src=$2 dest=$3
  shift 3
  if [[ ! -e $src ]]; then
    printf '  skip (missing) %s\n' "$src"
    return 0
  fi
  mkdir -p "$repo/$(dirname "$dest")"
  if [[ -d $src ]]; then
    mkdir -p "$repo/$dest"
    rsync -a --delete "${EXCLUDES[@]}" "$@" "$src/" "$repo/$dest/"
  else
    rsync -a "$src" "$repo/$dest"
  fi
}

# Make captured text portable: absolute home paths become $HOME-relative.
portable() {
  local file
  for file in "$@"; do
    [[ -f $file ]] && sed -i "s#$HOME/#\$HOME/#g; s#$HOME\b#\$HOME#g" "$file"
  done
}

b=$HOME/.local/bin
p=$HOME/.config/omarchy/plugins

capture_setup() {
  local r=${REPO[setup]}/home
  echo "==> omarchy-setup (dotfiles)"
  for f in hyprland.lua bindings.lua input.lua looknfeel.lua autostart.lua hyprlock.conf hyprsunset.conf xdph.conf .luarc.json transparency.lua; do
    put setup "$HOME/.config/hypr/$f" "home/.config/hypr/$f"
  done
  put setup "$HOME/.config/hypr/scripts" home/.config/hypr/scripts
  capture_device

  put setup "$HOME/.config/nvim" home/.config/nvim --exclude 'lazy-lock.json.*'
  put setup "$HOME/.config/tmux/tmux.conf" home/.config/tmux/tmux.conf
  put setup "$HOME/.tmux.conf" home/.tmux.conf
  put setup "$HOME/.config/starship.toml" home/.config/starship.toml
  put setup "$HOME/.config/foot/foot.ini" home/.config/foot/foot.ini
  put setup "$HOME/.config/ghostty/config" home/.config/ghostty/config
  put setup "$HOME/.config/xdg-terminals.list" home/.config/xdg-terminals.list
  put setup "$HOME/.config/git/ignore" home/.config/git/ignore

  for f in settings.json keybindings.json mcp.json chatLanguageModels.json; do
    put setup "$HOME/.config/Code/User/$f" "home/.config/Code/User/$f"
  done
  put setup "$HOME/.config/Code/User/snippets" home/.config/Code/User/snippets
  if command -v code >/dev/null; then
    # Marketplace extensions; my own ones are built from vscode-custom-extensions.txt.
    local installed custom
    installed=$(code --list-extensions 2>/dev/null || true)
    custom=$(grep -vE '^\s*(#|$)' "$here/manifests/vscode-custom-extensions.txt" | cut -d'|' -f1 | xargs -n1)
    grep -vixF -f <(printf '%s\n' $custom) <<<"$installed" | grep -v '^local' >"$here/manifests/vscode-extensions.txt" || true
    for ext in $(grep '^local' <<<"$installed"); do
      grep -qixF "$ext" <<<"$custom" || echo "  note: $ext is a local VS Code extension missing from vscode-custom-extensions.txt"
    done
  fi

  # Omarchy shell: menu additions, bar layout, agents panel order, hooks, branding.
  put setup "$HOME/.config/omarchy/extensions/omarchy-menu.jsonc" home/.config/omarchy/extensions/omarchy-menu.jsonc
  put setup "$HOME/.config/omarchy/shell.json" home/.config/omarchy/shell.json
  put setup "$HOME/.config/omarchy/shell.toml" home/.config/omarchy/shell.toml
  put setup "$HOME/.config/omarchy/agents/providers.json" home/.config/omarchy/agents/providers.json
  # Default agent: what SUPER + S (the scratchpad console) and omarchy-agent start.
  put setup "$HOME/.config/omarchy/defaults" home/.config/omarchy/defaults
  put setup "$HOME/.config/omarchy/branding" home/.config/omarchy/branding
  put setup "$HOME/.config/omarchy/themed" home/.config/omarchy/themed
  put setup "$HOME/.config/omarchy/hooks" home/.config/omarchy/hooks

  for f in md2pdf omarchy-app-scale-menu supertux-advance rcommander orbit-queue; do
    put setup "$b/$f" "home/.local/bin/$f"
  done
  put setup "$HOME/.local/share/rcommander" home/.local/share/rcommander
  # Keyboard: Spanish Apple ISO layout (xkb) and the `keys` cheat sheet; the keyboard module picks the layout.
  put setup "$HOME/.config/xkb" home/.config/xkb
  put setup "$HOME/.local/share/keyboard" home/.local/share/keyboard
  put setup "$HOME/.local/share/omarchy/configs-guide.md" home/.local/share/omarchy-setup/configs-guide.md

  # Configs the audit found changed from Omarchy's defaults or not from Omarchy at all.
  put setup "$HOME/.config/fish" home/.config/fish
  put setup "$HOME/.config/mise/config.toml" home/.config/mise/config.toml
  put setup "$HOME/.config/voxtype/config.toml" home/.config/voxtype/config.toml
  put setup "$HOME/.config/zed" home/.config/zed
  put setup "$HOME/.config/kitty/kitty.conf" home/.config/kitty/kitty.conf
  put setup "$HOME/.config/fcitx5/profile" home/.config/fcitx5/profile
  put setup "$HOME/.config/mimeapps.list" home/.config/mimeapps.list
  put setup "$HOME/.config/user-dirs.dirs" home/.config/user-dirs.dirs
  put setup "$HOME/.config/t1code/prefs.json" home/.config/t1code/prefs.json
  put setup "$HOME/.config/imhex/config" home/.config/imhex/config
  put setup "$HOME/.config/spotifast/settings.json" home/.config/spotifast/settings.json
  put setup "$HOME/.config/rcmdr" home/.config/rcmdr
  put setup "$HOME/.config/tensaku/config.toml" home/.config/tensaku/config.toml
  put setup "$HOME/.config/lmdeck/tool-groups" home/.config/lmdeck/tool-groups
  put setup "$HOME/.ssh/config" home/.ssh/config
  scrub_opencode "$HOME/.config/opencode/opencode.json" "$r/.config/opencode/opencode.json"
  # My own web apps (Omarchy's shipped ones are offered by the webapps component instead).
  local f
  mkdir -p "$r/.local/share/applications" "$r/.local/share/icons/hicolor/256x256/apps"
  for f in "$HOME"/.local/share/applications/*.desktop; do
    grep -q 'Exec=omarchy-launch-webapp' "$f" 2>/dev/null || continue
    [[ -e /usr/share/omarchy/applications/$(basename "$f") ]] && continue
    put setup "$f" "home/.local/share/applications/$(basename "$f")"
    local icon
    icon=$(sed -n 's/^Icon=//p' "$f" | head -1)
    [[ -n $icon && -e $HOME/.local/share/icons/hicolor/256x256/apps/$icon.png ]] &&
      put setup "$HOME/.local/share/icons/hicolor/256x256/apps/$icon.png" "home/.local/share/icons/hicolor/256x256/apps/$icon.png"
  done
  # Omarchy's own web apps I kept (the webapps component preselects these).
  ls "$HOME"/.local/share/applications/*.desktop 2>/dev/null | while read -r f; do
    [[ -e /usr/share/omarchy/applications/$(basename "$f") ]] && grep -q 'Exec=omarchy-launch-webapp' "$f" && basename "$f" .desktop
  done >"$here/manifests/omarchy-webapps-kept.txt"
  # App launchers for the apps component.
  for f in rcommander notecomplete "T1 Code"; do
    put setup "$HOME/.local/share/applications/$f.desktop" "apps/desktop/$f.desktop"
  done
  put setup "$HOME/.local/share/icons/hicolor/256x256/apps/t1-code.png" apps/icons/t1-code.png
  # Theme and font in use.
  { echo "THEME=$(omarchy theme current 2>/dev/null)"; echo "FONT=$(omarchy font current 2>/dev/null)"; } >"$here/manifests/omarchy-look.conf"
  # System files that are mine (udev rules for WebHID keyboards and ST-LINK probes).
  for f in /etc/udev/rules.d/70-keychron-k3-max.rules /etc/udev/rules.d/49-stlinkv1.rules /etc/udev/rules.d/49-stlinkv2.rules \
    /etc/udev/rules.d/49-stlinkv2-1.rules /etc/udev/rules.d/49-stlinkv3.rules; do
    put setup "$f" "system/udev/$(basename "$f")"
  done
  portable "$r/.config/t1code/prefs.json" "$r/.config/zed/settings.json" "$here"/apps/desktop/*.desktop

  capture_chromium_extensions
  # R packages in my user library (R Commander, TeachStat and what its menus use).
  if command -v Rscript >/dev/null; then
    Rscript -e 'cat(sort(rownames(installed.packages(lib.loc = .libPaths()[1]))), sep = "\n")' >"$here/manifests/r-packages.txt" 2>/dev/null || true
  fi
  scrub_bashrc "$HOME/.bashrc" "$r/.bashrc"
  scrub_gitconfig "$HOME/.config/git/config" "$r/.config/git/config"

  portable "$r/.config/Code/User/settings.json" "$r/.config/omarchy/extensions/omarchy-menu.jsonc" \
    "$r/.config/hypr/bindings.lua" "$r/.config/hypr/hyprland.lua"
}

capture_plugins() {
  local r=${REPO[plugins]}
  echo "==> omarchy-plugins"
  for id in m1-max.bar m1-max.docker m1-max.focus-lock m1-max.monitor m1-max.power m1-max.transparency m1-max.muvm-boost m1-max.polkit; do
    put plugins "$p/$id" "plugins/$id"
  done
  for f in omarchy-docker-menu docker-container-terminal docker-image-terminal kali-terminal kali-fallback; do
    put plugins "$b/$f" "bin/$f"
  done
  # Display tooling used by m1-max.monitor and the brightness keys (generic Hyprland:
  # backlight, DDC/CI, CTM software dimming). Installed path keeps the historical
  # aurora-utility name; the dimmer binary is rebuilt from dimmer.c on install.
  put plugins "$HOME/.local/share/aurora-utility" share/aurora-utility --exclude monitor-ui-staging \
    --exclude patches --exclude 'software-brightness/dimmer'
  put plugins "$HOME/.config/systemd/user/aurora-software-brightness.service" systemd-user/aurora-software-brightness.service
  # commands.json is generated inside the image (export-commands.py).
  put plugins "$HOME/.local/share/kali-terminal" share/kali-terminal --exclude commands.json --exclude '*.before-fallbacks'
}

capture_aur() {
  echo "==> omarchy-aur-resolver"
  for f in omarchy-aur-resolve omarchy-aur-install omarchy-holds omarchy-holds-menu; do
    put aur "$b/$f" "bin/$f"
  done
  put aur "$HOME/.config/omarchy/aur-resolver.json" config/aur-resolver.json
  portable "${REPO[aur]}/config/aur-resolver.json"
}

capture_vmm() {
  echo "==> qemu-vm-manager"
  for f in qemu-vm-manager.py qemu-vm-manager-args omarchy-qemu-vm-manager omarchy-windows-vm-manager windows-vm-manager.py vm-paste; do
    put vmm "$b/$f" "bin/$f"
  done
  put vmm "$HOME/.local/lib/qemu-vm-manager" lib/qemu-vm-manager
  put vmm "$HOME/.local/share/applications/qemu-vm-manager.desktop" applications/qemu-vm-manager.desktop
  # VM runner scripts only — never disks, firmware vars or logs.
  local vm
  for vm in "$HOME"/VMs/*/; do
    vm=${vm%/}
    put vmm "$vm" "examples/$(basename "$vm")" --exclude 'build/' --exclude 'share/' --exclude 'iso/' --include '*/' \
      --include '*.sh' --include '*.py' --include 'vm.conf' --include 'devices.json' --exclude '*' --prune-empty-dirs
  done
  portable "${REPO[vmm]}/applications/qemu-vm-manager.desktop"
}

capture_arm64() {
  local r=${REPO[arm64]}
  echo "==> omarchy-arm64 (Apple Silicon / aarch64 only)"
  for f in muvm muvm-run muvm-profile-run omarchy-muvm-governor-menu omarchy-muvm-governor-toggle omarchy-muvm-gpu-menu \
    omarchy-muvm-profile-menu omarchy-muvm-stop x86-app box64 cube stm32-make stm32cubeide-fex omarchy-stlink-server \
    omarchy-stlink-server-menu omarchy-build-blender-arm64 blender omarchy-mlx-serve mlx-omarchy mlx-omarchy-chat \
    mlx-omarchy-demo mlx-omarchy-fixed mlx-omarchy-info mlx-omarchy-parakeet mlx-omarchy-serve jlcone ps5upload \
    t3code-with-mise mangohud; do
    put arm64 "$b/$f" "bin/$f"
  done
  put arm64 "$HOME/aurora-utility.sh" aurora/aurora-utility.sh
  put arm64 "$HOME/aurora-kernel.legacy.sh" aurora/aurora-kernel.legacy.sh
  put arm64 "$HOME/fix-omarchy-qt6.sh" system/fix-omarchy-qt6.sh
  put arm64 /usr/local/bin/muvm-perf-governor system/usr/local/bin/muvm-perf-governor
  put arm64 /usr/local/bin/stm32cubemx system/usr/local/bin/stm32cubemx
  put arm64 /etc/default/muvm-perf-governor system/etc/default/muvm-perf-governor
  local unit
  for unit in muvm-perf-governor.service aurora-grub-order.path aurora-grub-order.service aurora-previous-modules.service \
    asahi-btsync.service omarchy-wifi-resume-fix.service; do
    put arm64 "/etc/systemd/system/$unit" "system/etc/systemd/system/$unit"
  done
  for unit in omarchy-asahi-mic.service mlx-omarchy-chat.service; do
    put arm64 "$HOME/.config/systemd/user/$unit" "systemd-user/$unit"
  done
  put arm64 "$HOME/.config/omarchy/holds.json" home/.config/omarchy/holds.json
  for f in muvm-governor-mode muvm-gpu-mode muvm-profile; do
    put arm64 "$HOME/.config/omarchy/$f" "home/.config/omarchy/$f"
  done
  put arm64 "$HOME/.config/fex-emu" home/.config/fex-emu
  # Asahi GPU/Chromium and hardware tweaks.
  put arm64 "$HOME/.config/chromium-flags.conf" home/.config/chromium-flags.conf
  put arm64 "$HOME/.config/wireplumber/wireplumber.conf.d/asahi-headset-mic.conf" home/.config/wireplumber/wireplumber.conf.d/asahi-headset-mic.conf
  put arm64 /etc/modprobe.d/hid_apple.conf system/etc/modprobe.d/hid_apple.conf
  put arm64 /etc/mkinitcpio.conf.d/apple_hid_modules.conf system/etc/mkinitcpio.conf.d/apple_hid_modules.conf
  put arm64 /etc/udev/rules.d/71-win-arm-usb.rules system/etc/udev/rules.d/71-win-arm-usb.rules
  put arm64 /etc/binfmt.d/FEX-x86.conf system/etc/binfmt.d/FEX-x86.conf
  put arm64 /etc/binfmt.d/FEX-x86_64.conf system/etc/binfmt.d/FEX-x86_64.conf
  put arm64 /etc/grub.d/42_aurora system/etc/grub.d/42_aurora
  put arm64 /etc/grub.d/43_aurora_previous system/etc/grub.d/43_aurora_previous
  put arm64 /etc/default/update-m1n1 system/etc/default/update-m1n1
  # Locally built Tktable for R Commander on aarch64.
  put arm64 "$HOME/.local/lib/Tktable2.12" lib/Tktable2.12
  # omarchy-mac installer additions that are not in its git history.
  put arm64 "$HOME/.local/share/omarchy/configs-guide.md" omarchy-mac/configs-guide.md
  put arm64 "$HOME/.local/share/omarchy/app-scale" omarchy-mac/app-scale
  local app
  for app in "$HOME"/.local/share/omarchy/aur-apps/*/; do
    app=$(basename "$app")
    put arm64 "$HOME/.local/share/omarchy/aur-apps/$app" "omarchy-mac/aur-apps/$app" --include '*/' --include 'manifest.json' \
      --include 'PKGBUILD' --include '*.patch' --exclude '*'
  done
  # Source-only snapshots of ARM porting work (build trees excluded).
  put arm64 "$WORK/asahi-storage" tools/asahi-storage --exclude build/ --exclude ram/
  put arm64 "$WORK/blender-arm64" tools/blender-arm64 --exclude build/ --exclude build-native/ --exclude source/ \
    --exclude '*.log' --exclude '*.wav' --exclude '*.aac' --exclude '*.png'
  portable "$r"/systemd-user/*.service "$r/bin/t3code-with-mise" "$r/bin/blender" "$r/bin/cube" "$r/bin/ps5upload" \
    "$r/bin/stm32cubeide-fex" "$r/bin/omarchy-mlx-serve" "$r/aurora/aurora-utility.sh"
}

# Chromium extensions from the Chrome Web Store that are enabled (Omarchy's built-in ones and
# unpacked ones are listed as notes: policies can only install store extensions).
capture_chromium_extensions() {
  local prefs=$HOME/.config/chromium/Default
  [[ -r $prefs/Preferences ]] || return 0
  python3 - "$prefs" "$here/manifests/chromium-extensions.txt" <<'PY'
import json, sys
from pathlib import Path
prefs, out = Path(sys.argv[1]), Path(sys.argv[2])
settings = {}
for name in ("Preferences", "Secure Preferences"):
    try:
        settings.update(json.loads((prefs / name).read_text()).get("extensions", {}).get("settings", {}))
    except (OSError, ValueError):
        pass
store, unpacked = [], []
for ext_id, s in sorted(settings.items()):
    name = (s.get("manifest") or {}).get("name") or ""
    if s.get("from_webstore") and not s.get("disable_reasons") and s.get("state", 1) != 0:
        store.append(f"{ext_id} | {name}")
    elif s.get("location") == 4:
        unpacked.append(f"# unpacked (load by hand): {s.get('path', '')}")
lines = ["# Chromium extensions installed by the browser-extensions component (Chrome Web Store ids).",
         "# id | name"] + store + unpacked
out.write_text("\n".join(lines) + "\n")
PY
}

# This machine's own configs: devices/<model>/ (monitors.lua + the paths in import.txt → home/).
capture_device() {
  local dir=${REPO[setup]}/devices/$(machine_profile) path
  echo "==> devices/$(machine_profile)"
  mkdir -p "$dir"
  [[ -e $dir/import.txt ]] || printf '# Paths (relative to $HOME) that belong to this machine.\n.config/hypr/monitors.lua\n' >"$dir/import.txt"
  put setup "$HOME/.config/hypr/monitors.lua" "devices/$(machine_profile)/monitors.lua"
  while read -r path; do
    [[ -z $path || $path == \#* || $path == .config/hypr/monitors.lua ]] && continue
    put setup "$HOME/$path" "devices/$(machine_profile)/home/$path"
  done <"$dir/import.txt"
}

# Private secrets repo: everything the credentials step would otherwise ask for.
# secrets.env holds KEY=value lines; files/ is copied into $HOME (0600) on setup.
capture_secrets() {
  local r=${REPO[secrets]}
  echo "==> omarchy-secrets (private)"
  mkdir -p "$r/files"
  python3 - "$r/secrets.env" "$HOME" <<'PY'
import json, re, shlex, subprocess, sys
from pathlib import Path
out, home = Path(sys.argv[1]), Path(sys.argv[2])
env = {}
def git(key):
    return subprocess.run(["git", "config", "--global", key], capture_output=True, text=True).stdout.strip()
env["GIT_NAME"], env["GIT_EMAIL"], env["GIT_PASSWORD"] = git("user.name"), git("user.email"), git("user.password")
bashrc = (home / ".bashrc").read_text() if (home / ".bashrc").exists() else ""
m = re.search(r'local user="([^"]+)".*?local host="([^"]+)".*?sshpass -p \'([^\']+)\'', bashrc, re.S)
if m:
    env["EIXE_USER"], env["EIXE_HOST"], env["EIXE_PASSWORD"] = m.groups()
local = home / ".config/omarchy-setup/secrets/eixe.pass"
if "EIXE_PASSWORD" not in env and local.exists():
    env["EIXE_PASSWORD"] = local.read_text().strip()
oc = home / ".config/opencode/opencode.json"
if oc.exists():
    def walk(node, path):
        if isinstance(node, dict):
            for k, v in node.items():
                if k.lower() in ("apikey", "api_key", "token", "key") and isinstance(v, str) and v and not v.startswith("{"):
                    env[("OPENCODE_" + "_".join(path + [k])).upper().replace("-", "_")] = v
                else:
                    walk(v, path + [k])
    walk(json.loads(oc.read_text()), [])
for cred in sorted((home / "VMs").glob("*/credentials")):
    vm = re.sub(r"[^A-Za-z0-9]", "_", cred.parent.name).upper()
    for line in cred.read_text().splitlines():
        if line.startswith(("user=", "password=")):
            k, v = line.split("=", 1)
            env[f"VM_{vm}_{k.upper()}"] = v
lines = ["# Generated by omarchy-setup/capture.sh. Private; personal machines only.",
         "# Applied by setup.sh's credentials step; missing values are asked for."]
# Empty VM passwords are real values (passwordless Windows accounts); other empties are dropped.
lines += [f"{k}={shlex.quote(v)}" for k, v in env.items() if v or (k.startswith("VM_") and k.endswith("_PASSWORD"))]
out.write_text("\n".join(lines) + "\n")
out.chmod(0o600)
print(f"  {len([v for v in env.values() if v])} values: " + ", ".join(k for k, v in env.items() if v))
PY
  put secrets "$HOME/.claude/.credentials.json" files/.claude/.credentials.json
  put secrets "$HOME/.codex/auth.json" files/.codex/auth.json
  put secrets "$HOME/.ssh/known_hosts" files/.ssh/known_hosts
  put secrets "$HOME/.config/rclone/rclone.conf" files/.config/rclone/rclone.conf
  [[ -e $r/.gitignore ]] || printf '*.bak\n' >"$r/.gitignore"
  [[ -e $r/README.md ]] || cat >"$r/README.md" <<'MD'
# omarchy-secrets (private)

Credentials for my own machines, applied by omarchy-setup's `credentials` component right after
`gh auth login`: `secrets.env` (git identity, SSH/VM passwords, API keys) and `files/` (agent logins,
known_hosts), copied into `$HOME` with mode 0600. Missing values are asked for.

Never make this repository public or add collaborators. Refresh: `omarchy-setup/capture.sh secrets`.
MD
}

machine_profile() {
  local model=""
  if [[ -r /proc/device-tree/model ]]; then
    model=$(tr -d '\0' </proc/device-tree/model)
  elif [[ -r /sys/class/dmi/id/product_version ]]; then
    model=$(cat /sys/class/dmi/id/product_version)
  fi
  model=$(printf '%s' "${model:-generic}" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9]\+/-/g; s/^-//; s/-$//')
  printf '%s' "${model:-generic}"
}

# The live .bashrc keeps machine secrets inline; the repo copy sources
# ~/.bashrc.local instead (written by setup.sh's credentials step).
scrub_bashrc() {
  local src=$1 dest=$2
  [[ -f $src ]] || return 0
  mkdir -p "$(dirname "$dest")"
  python3 - "$src" "$dest" <<'PY'
import re, sys
text = open(sys.argv[1]).read()
# Drop any shell function that embeds a password (sshpass -p '...').
text = re.sub(r"\n[A-Za-z0-9_]+\(\) \{\n(?:(?!\n\}).)*sshpass -p '[^']*'(?:(?!\n\}).)*\n\}\n", "\n", text, flags=re.S)
text = re.sub(r"(?i)(password|passwd|token|secret)=\S+", r"\1=", text)
# Unconditional `. "file"` lines break a fresh machine where the file does not exist yet.
text = re.sub(r'(?m)^\. "([^"]+)"$', r'[[ -r "\1" ]] && . "\1"', text)
if 'bashrc.local' not in text:
    text = text.rstrip('\n') + '\n\n# Machine-local settings and secrets (not in git; written by omarchy-setup).\n[[ -r ~/.bashrc.local ]] && source ~/.bashrc.local\n'
open(sys.argv[2], 'w').write(text)
PY
}

# opencode.json: provider API keys become placeholders (setup.sh asks for them).
scrub_opencode() {
  local src=$1 dest=$2
  [[ -f $src ]] || return 0
  mkdir -p "$(dirname "$dest")"
  python3 - "$src" "$dest" <<'PY'
import json, sys
data = json.load(open(sys.argv[1]))
def walk(node, path):
    if isinstance(node, dict):
        for k, v in node.items():
            if k.lower() in ("apikey", "api_key", "token", "key") and isinstance(v, str) and v and not v.startswith("{"):
                node[k] = "{env:" + ("OPENCODE_" + "_".join(path + [k])).upper().replace("-", "_") + "}"
            else:
                walk(v, path + [k])
walk(data, [])
json.dump(data, open(sys.argv[2], "w"), indent=2)
open(sys.argv[2], "a").write("\n")
PY
}

# Identity and passwords are per machine: setup.sh asks for them.
scrub_gitconfig() {
  local src=$1 dest=$2
  [[ -f $src ]] || return 0
  mkdir -p "$(dirname "$dest")"
  python3 - "$src" "$dest" "$HOME" <<'PY'
import re, sys
out, section = [], ''
for line in open(sys.argv[1]):
    m = re.match(r'\s*\[(.+?)\]', line)
    if m:
        section = m.group(1)
    if section == 'user' or section.startswith('credential'):
        continue
    out.append(line)
text = ''.join(out).rstrip('\n') + '\n[include]\n\tpath = ~/.config/git/local\n'
open(sys.argv[2], 'w').write(text.replace(sys.argv[3] + '/', '~/'))
PY
}

# Files edited on another machine (or by hand) since this machine last captured them are not
# overwritten: the repo keeps that version and this machine's copy is saved as <file>.<host> to merge.
# "Last captured here" = the newest commit touching the file says "capture from <host>".
protect_other_edits() {
  local repo=$1 host f last kept=()
  host=$(hostname)
  git -C "$repo" rev-parse --verify -q HEAD >/dev/null || return 0
  while IFS= read -r f; do
    [[ -n $f ]] || continue
    last=$(git -C "$repo" log -1 --format=%s -- "$f")
    [[ $last == "capture from $host"* ]] && continue
    cp -a "$repo/$f" "$repo/$f.$host"
    git -C "$repo" checkout -q -- "$f"
    kept+=("$f")
  done < <(git -C "$repo" diff --name-only)
  ((${#kept[@]})) || return 0
  echo "  kept the repo's version (changed elsewhere since this machine captured it); yours is <file>.$host:"
  printf '    %s\n' "${kept[@]}"
}

main() {
  local targets=() force=0 commit=0 arg
  for arg in "$@"; do
    case $arg in --force) force=1 ;; --commit) commit=1 ;; *) targets+=("$arg") ;; esac
  done
  (( ${#targets[@]} )) || targets=(setup plugins aur vmm arm64 secrets)
  [[ " ${targets[*]} " == *" device "* ]] && { capture_device; targets=("${targets[@]/device/}"); }
  local t repos=()
  for t in "${targets[@]}"; do
    [[ -z $t ]] && continue
    [[ -n ${REPO[$t]:-} ]] || { echo "unknown repo: $t" >&2; exit 2; }
    if ((!force)) && [[ -n $(git -C "${REPO[$t]}" status --porcelain --untracked-files=no 2>/dev/null) ]]; then
      echo "  skip $t: ${REPO[$t]} has uncommitted changes (commit or stash them first, or --force)"
      continue
    fi
    git -C "${REPO[$t]}" pull -q --ff-only 2>/dev/null || true
    "capture_$t"
    [[ " ${repos[*]} " == *" ${REPO[$t]} "* ]] || repos+=("${REPO[$t]}")
  done
  local r host
  host=$(hostname)
  for r in "${repos[@]}"; do
    git -C "$r" rev-parse >/dev/null 2>&1 || continue
    ((force)) || protect_other_edits "$r"
    if ((commit)) && [[ -n $(git -C "$r" status --porcelain -- . ":!*.$host") ]]; then
      git -C "$r" add -A -- . ":!*.$host"
      git -C "$r" commit -qm "capture from $host ($(date +%F))" && echo "  committed $(basename "$r")"
    fi
  done
  echo "Done. Review with: git -C <repo> status (push when happy)"
}

main "$@"
