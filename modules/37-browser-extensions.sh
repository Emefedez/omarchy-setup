# shellcheck shell=bash
# Chromium extensions (chromium-extensions.txt, Chrome Web Store ids) installed through Chromium's
# managed policy, the way Omarchy configures its browser: they install on the next start and stay
# installed (you can disable them; removing them is done by taking them off the list).
register browser-extensions Desktop "Chromium extensions: uBlock Origin Lite, Claude, Showdex, PiP, Global Speed (from my list)" true \
  'have chromium || pacman -Q chromium >/dev/null 2>&1'

run_browser_extensions() {
  local list=$SETUP_DIR/manifests/chromium-extensions.txt tmp
  [[ -r $list ]] || { warn "no chromium-extensions.txt"; return 1; }
  tmp=$(mktemp)
  python3 - "$list" "$tmp" <<'PY'
import json, sys
ids = [l.split("|")[0].strip() for l in open(sys.argv[1]) if l.strip() and not l.startswith("#")]
update = "https://clients2.google.com/service/update2/crx"
json.dump({"ExtensionSettings": {i: {"installation_mode": "normal_installed", "update_url": update} for i in ids}},
          open(sys.argv[2], "w"), indent=2)
PY
  sys_install 644 "$tmp" /etc/chromium/policies/managed/omarchy-setup-extensions.json
  rm -f "$tmp"
  info "$(grep -cvE '^\s*(#|$)' "$list") extensions install on Chromium's next start"
  grep '^# unpacked' "$list" | sed 's/^# unpacked (load by hand): /    load by hand (chrome:\/\/extensions → Load unpacked): /' || true
}
