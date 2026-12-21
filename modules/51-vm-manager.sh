# shellcheck shell=bash
register vm-manager Tools "QEMU VM Manager (GUI + guest kits) and its MCP server for Claude Code" true true

run_vm_manager() {
  local repo f
  repo=$(ensure_repo qemu-vm-manager) || return 1
  for f in "$repo"/bin/*; do link "$f" "$HOME/.local/bin/$(basename "$f")"; done
  link "$repo/lib/qemu-vm-manager" "$HOME/.local/lib/qemu-vm-manager"
  link "$repo/windows" "$HOME/.local/share/qemu-vm-manager/windows"
  mkdir -p "$HOME/.local/share/applications"
  if [[ -e $repo/applications/qemu-vm-manager.desktop ]]; then
    backup "$HOME/.local/share/applications/qemu-vm-manager.desktop"
    sed "s#\\\$HOME#$HOME#g" "$repo/applications/qemu-vm-manager.desktop" >"$HOME/.local/share/applications/qemu-vm-manager.desktop"
  fi
  # MCP server for Claude Code (only registered if Claude Code is installed).
  if have claude && ! claude mcp get qemu-vm >/dev/null 2>&1; then
    claude mcp add --scope user qemu-vm -- "$HOME/.local/bin/qemu-vm-mcp" >/dev/null && info "MCP server qemu-vm registered"
  fi
}
