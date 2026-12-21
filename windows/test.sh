#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

bash -n wpkg.sh ../setup.sh
jq empty zebar/zpack.json

python3 - <<'PY'
from pathlib import Path

# Validate packages.tsv format
lines = Path("packages.tsv").read_text().splitlines()
seen = set()
count = 0
for idx, raw in enumerate(lines, 1):
    s = raw.strip()
    if not s or s.startswith("#"):
        continue
    parts = raw.split("\t")
    assert len(parts) == 4, f"packages.tsv line {idx}: expected 4 tab-separated columns, got {len(parts)}"
    alias = parts[0].strip().lower()
    assert alias and alias not in seen, f"packages.tsv line {idx}: duplicate/empty alias {alias!r}"
    seen.add(alias)
    count += 1
assert count >= 20, f"expected >= 20 packages, got {count}"
print(f"packages.tsv OK ({count} entries)")

# Validate GlazeWM YAML including workspaces 1-10 and focus-lock mode
import yaml
cfg = yaml.safe_load(Path("glazewm/config.yaml").read_text())
assert len(cfg["workspaces"]) == 10, f"expected 10 workspaces, got {len(cfg['workspaces'])}"
mode_names = [m["name"] for m in cfg.get("binding_modes", [])]
assert "focus-lock" in mode_names and "resize" in mode_names
assert len(cfg["keybindings"]) >= 35
print(f"glazewm/config.yaml YAML OK ({len(cfg['workspaces'])} workspaces, modes: {mode_names})")

# Ensure no accidental PS7-only operators outside quoted bash strings
for ps in (
    "setup.ps1", "wpkg.ps1", "omarchy-tray.ps1", "focus-lock.ps1", "actions.ps1",
    "gui.ps1", "expose.ps1", "hotbar.ps1", "transparency.ps1", "taskbar-toggle.ps1",
    "power-panel.ps1", "monitor-panel.ps1", "thinkpad-panel.ps1",
):
    text = Path(ps).read_text()
    assert "?." not in text and "??" not in text, f"PS7-only operator found in {ps}"
print("PowerShell 5.1 operator check OK")
PY

# Mock tests for wpkg.sh: skip-installed, winget hit, winget miss -> WSL fallback, --force, --wsl-only, --winget-only
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/bin"

cat >"$tmp/bin/winget.exe" <<'MOCK'
#!/usr/bin/env bash
if [[ $1 == list ]]; then
  # Pretend Git.Git is already installed
  [[ $* == *Git.Git* ]] && { echo "Git.Git"; exit 0; }
  exit 1
fi
if [[ $1 == search ]]; then
  if [[ $* == *Git.Git* || $* == *Neovim.Neovim* ]]; then
    echo "$3"
    exit 0
  fi
  exit 1
fi
echo "MOCK_WINGET:$*"
exit 0
MOCK
chmod +x "$tmp/bin/winget.exe"

cat >"$tmp/bin/sudo" <<'MOCK'
#!/usr/bin/env bash
echo "MOCK_SUDO:$*"
exit 0
MOCK
chmod +x "$tmp/bin/sudo"

cat >"$tmp/bin/pacman" <<'MOCK'
#!/usr/bin/env bash
if [[ $1 == -Q ]]; then
  # Pretend tmux is already installed in WSL
  [[ $2 == tmux ]] && exit 0
  exit 1
fi
echo "MOCK_PACMAN:$*"
exit 0
MOCK
chmod +x "$tmp/bin/pacman"

export PATH="$tmp/bin:$PATH"

out=$(./wpkg.sh install git)
[[ $out == *"[skip] Already installed via winget: Git.Git"* ]] || {
  echo "Unexpected skip(git) output: $out" >&2; exit 1
}

out=$(./wpkg.sh install --force git)
[[ $out == *"winget -> Git.Git"* && $out == *"MOCK_WINGET:install --id Git.Git"* ]] || {
  echo "Unexpected force(git) output: $out" >&2; exit 1
}

out=$(./wpkg.sh install tmux)
[[ $out == *"[skip] Already installed in WSL/Linux: tmux"* ]] || {
  echo "Unexpected skip(tmux) output: $out" >&2; exit 1
}

out=$(./wpkg.sh install neovim)
[[ $out == *"winget -> Neovim.Neovim"* && $out == *"MOCK_WINGET:install --id Neovim.Neovim"* ]] || {
  echo "Unexpected winget-hit(neovim) output: $out" >&2; exit 1
}

out=$(./wpkg.sh install tcpdump)
[[ $out == *"falling back to WSL/Linux: tcpdump"* && $out == *"MOCK_SUDO:pacman -S --needed tcpdump"* ]] || {
  echo "Unexpected fallback output: $out" >&2; exit 1
}

out=$(./wpkg.sh which neovim)
[[ $out == "winget:Neovim.Neovim" ]] || { echo "Unexpected which(neovim): $out" >&2; exit 1; }

out=$(./wpkg.sh which tcpdump)
[[ $out == "wsl:tcpdump" ]] || { echo "Unexpected which(tcpdump): $out" >&2; exit 1; }

out=$(./wpkg.sh install --dry-run --wsl-only --force git)
[[ $out == *"[dry-run] sudo pacman -S --needed git"* ]] || { echo "Unexpected wsl-only output: $out" >&2; exit 1; }

if ./wpkg.sh install --winget-only tcpdump >/dev/null 2>&1; then
  echo "Expected --winget-only to fail for tcpdump" >&2
  exit 1
fi

echo "wpkg.sh mock tests OK"
