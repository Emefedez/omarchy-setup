#!/usr/bin/env bash
# Called from the Fedora dispatcher after platform checks.
set -euo pipefail

printf 'Fedora %s on %s\n' "$VERSION_ID" "$(uname -m)"
lsblk -o NAME,SIZE,MODEL,FSTYPE,MOUNTPOINTS
for tool in sudo dnf git python3; do
  command -v "$tool" >/dev/null || { echo "Missing prerequisite $tool" >&2; exit 1; }
done
echo 'Installing base tools, NoteComplete and the Hyprland desktop in order.'
echo 'DNF will show package transactions. Optional components follow.'
sudo -v
bash ./setup.sh base
if ! gh auth status --hostname github.com >/dev/null 2>&1; then
  gh auth login --hostname github.com --git-protocol https --web
  gh auth setup-git
fi
bash ./setup.sh notecomplete
bash ./setup.sh desktop

failed=()
checks=()
offer() {
  local component=$1 description=$2 reply
  shift 2
  while true; do
    read -r -p "$description [y/N] " reply
    case ${reply,,} in
      y|yes) break ;;
      n|no|'') return 0 ;;
    esac
  done
  if bash ./setup.sh "$component"; then
    checks+=("$@")
  else
    echo "Failed. Retry separately with ./setup.sh $component" >&2
    failed+=("$component")
  fi
}

offer personal 'Set up QEMU, ThinkPad audio, orbit-queue and NoteComplete skills?' virt-viewer easyeffects
offer agents 'Install Codex, Claude Code and OpenCode?' codex claude opencode
if podman container exists dev; then
  echo 'Keeping the existing dev container.'
else
  offer box 'Create the dev Distrobox container?'
fi
offer capture 'Install recording, OCR, color picker and clipboard tools?' wf-recorder tesseract hyprpicker cliphist
offer opendisplay 'Build OpenDisplay and install its launcher?' od-sender
offer windows 'Scan for Windows volumes to mount?'
if [[ -d /sys/firmware/efi/efivars ]]; then
  offer boot 'Add Windows to an existing GRUB or Limine menu?'
  offer boot-clean 'Review old UEFI boot registrations for removal?'
else
  echo 'Skipping boot tools because UEFI variables are unavailable.'
fi

echo 'Checking installed components.'
check_install "${checks[@]}" || failed+=("health checks")
if (( ${#failed[@]} )); then
  printf 'Review failed steps: %s\n' "${failed[*]}" >&2
  exit 1
fi
echo 'Guided setup complete. Select Hyprland at your next login.'
