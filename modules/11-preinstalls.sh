# shellcheck shell=bash
register preinstalls Desktop "Also remove other preinstalled apps and TUI wrappers (Obsidian, LibreOffice, Kdenlive, ...)" false true

run_preinstalls() {
  have omarchy-remove-preinstalls || { warn "omarchy-remove-preinstalls not found"; return 1; }
  # The Omarchy command asks with gum; answer it here so the checklist choice is the confirmation.
  yes | omarchy-remove-preinstalls || true
}
