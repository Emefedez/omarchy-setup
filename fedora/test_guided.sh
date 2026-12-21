#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export LOG=$tmp/log
simulate() {
  bash -c '
    VERSION_ID=test
    sudo() { [[ $* == -v ]]; }
    dnf() { return 1; }
    lsblk() { :; }
    gh() { echo "$*" >>"$LOG"; [[ $* != "auth status"* ]]; }
    podman() { [[ ${existing:-} == yes ]]; }
    bash() { echo "$2" >>"$LOG"; [[ $2 != "${fail:-}" ]]; }
    check_install() { echo "check $*" >>"$LOG"; }
    source ./guided.sh
  '
}
core=$'base\nauth status --hostname github.com\nauth login --hostname github.com --git-protocol https --web\nauth setup-git\nnotecomplete\ndesktop'
simulate < <(printf '\n%.0s' {1..8})
[[ $(cat "$LOG") == "$core"$'\ncheck ' ]]
: >"$LOG"
simulate < <(printf 'yes\n%.0s' {1..8})
expected=$core$'\npersonal\nagents\nbox\ncapture\nopendisplay\nwindows'
if [[ -d /sys/firmware/efi/efivars ]]; then expected+=$'\nboot\nboot-clean'; fi
[[ $(head -n -1 "$LOG") == "$expected" ]]
grep -q '^check virt-viewer easyeffects codex claude opencode ' "$LOG"
: >"$LOG"
if existing=yes fail=personal simulate < <(printf 'yes\n%.0s' {1..8}); then exit 1; fi
! grep -qx box "$LOG" || exit 1
grep -q '^check codex' "$LOG"
: >"$LOG"
if fail=base simulate </dev/null; then exit 1; fi
[[ $(cat "$LOG") == base ]]
echo 'Guided setup tests passed'
