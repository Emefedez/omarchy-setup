# shellcheck shell=bash
register packages Base "Extra packages: dev tools, editors, VM tools (+ x86_64 or aarch64 set, AUR)" true true

run_packages() {
  local -a pkgs
  mapfile -t pkgs < <(read_list "$SETUP_DIR/packages/common.txt"; read_list "$SETUP_DIR/packages/$ARCH.txt"
    read_list "$SETUP_DIR/packages/aur.txt")
  install_packages "${pkgs[@]}"
  # Faster AUR builds (yay): every core, and no -debug split packages or LTO (Arch's defaults).
  local tmp_conf
  tmp_conf=$(mktemp)
  cat >"$tmp_conf" <<'CONF'
MAKEFLAGS="-j$(nproc)"
OPTIONS=(strip docs !libtool !staticlibs emptydirs zipman purge !debug !lto)
CONF
  [[ -d /etc/makepkg.conf.d ]] && sys_install 644 "$tmp_conf" /etc/makepkg.conf.d/omarchy-setup.conf
  rm -f "$tmp_conf"
  # ble.sh: fish-style suggestions in bash (sourced by ~/.bashrc from ~/.local/share/blesh).
  if [[ ! -r $HOME/.local/share/blesh/ble.sh ]]; then
    local tmp
    tmp=$(mktemp -d)
    if git clone -q --recursive --depth 1 --shallow-submodules https://github.com/akinomyoga/ble.sh.git "$tmp/ble.sh"; then
      make -C "$tmp/ble.sh" install PREFIX="$HOME/.local" >/dev/null || warn "ble.sh build failed"
    fi
    rm -rf "$tmp"
  fi
}
