# shellcheck shell=bash
# Apple Silicon / aarch64 only — never offered on x86_64.
register arm64 "Asahi / ARM" "ARM tools: x86 app support (FEX/Box64), STM32 on ARM, MLX launchers, Blender ARM build, CubeMX wrapper" \
  '((IS_APPLE))' '[[ $ARCH == aarch64 ]]'

run_arm64() {
  local repo f
  repo=$(ensure_repo omarchy-arm64) || return 1
  for f in x86-app box64 cube stm32-make stm32cubeide-fex omarchy-stlink-server omarchy-stlink-server-menu \
    omarchy-build-blender-arm64 blender omarchy-mlx-serve mlx-omarchy mlx-omarchy-chat mlx-omarchy-demo \
    mlx-omarchy-fixed mlx-omarchy-info mlx-omarchy-parakeet mlx-omarchy-serve jlcone ps5upload t3code-with-mise mangohud; do
    [[ -e $repo/bin/$f ]] && link "$repo/bin/$f" "$HOME/.local/bin/$f"
  done
  [[ -e /opt/stm32cubemx ]] && sys_install 755 "$repo/system/usr/local/bin/stm32cubemx" /usr/local/bin/stm32cubemx
  [[ -e $HOME/.config/omarchy/holds.json ]] || { backup "$HOME/.config/omarchy/holds.json"; cp "$repo/home/.config/omarchy/holds.json" "$HOME/.config/omarchy/holds.json"; }
  copy_tree "$repo/home/.config/fex-emu" "$HOME/.config/fex-emu"
  if [[ -e /usr/bin/omarchy-audio-asahi-mic-map ]]; then
    link "$repo/systemd-user/omarchy-asahi-mic.service" "$HOME/.config/systemd/user/omarchy-asahi-mic.service"
    systemctl --user daemon-reload && systemctl --user enable --now omarchy-asahi-mic.service || true
  fi
}
