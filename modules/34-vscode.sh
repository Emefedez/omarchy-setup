# shellcheck shell=bash
register vscode Tools "VS Code: settings, keybindings, snippets, MCP servers, marketplace + my own extensions" true true

run_vscode() {
  have code || install_packages visual-studio-code-bin
  local user=$HOME/.config/Code/User
  copy_tree "$SETUP_DIR/home/.config/Code/User" "$user"
  # Paths captured on the Mac: ARM binaries of the STM32 extension.
  if [[ $ARCH == x86_64 ]]; then
    sed -i 's#/linux/aarch64#/linux/x86_64#g' "$user/settings.json"
  fi
  local ext installed
  installed=$(code --list-extensions 2>/dev/null || true)
  while read -r ext; do
    [[ -z $ext || $ext == \#* ]] && continue
    grep -qix "$ext" <<<"$installed" && continue
    code --install-extension "$ext" --force >/dev/null 2>&1 || warn "VS Code extension $ext failed"
  done <"$SETUP_DIR/manifests/vscode-extensions.txt"
  install_custom_extensions
}

# Build and install the extensions listed in vscode-custom-extensions.txt.
install_custom_extensions() {
  local id repo folder build glob dir vsix
  while IFS='|' read -r id repo folder build glob; do
    id=$(xargs <<<"$id"); [[ -z $id || $id == \#* ]] && continue
    repo=$(xargs <<<"$repo"); folder=$(xargs <<<"$folder"); glob=$(xargs <<<"$glob")
    build=$(sed 's/^ *//; s/ *$//' <<<"$build")
    dir=$(ensure_repo "$repo") || { warn "$id: repo $repo not available"; continue; }
    dir=$dir/$folder
    case $build in
      bun*) have bun || install_packages bun-bin ;;
      npm*) have npm || install_packages npm ;;
    esac
    (cd "$dir" && bash -c "$build") >/dev/null 2>&1 || warn "$id: build failed; using a prebuilt .vsix if there is one"
    # shellcheck disable=SC2086
    vsix=$(cd "$dir" && ls -t $glob 2>/dev/null | head -1)
    if [[ -n $vsix ]]; then
      code --install-extension "$dir/$vsix" --force >/dev/null 2>&1 && info "installed $id ($(basename "$vsix"))" ||
        warn "$id: install failed"
    else
      warn "$id: no .vsix produced"
    fi
  done <"$SETUP_DIR/manifests/vscode-custom-extensions.txt"
}
