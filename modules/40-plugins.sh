# shellcheck shell=bash
register plugins Desktop "My Omarchy plugins: docker dropdown, focus lock (app locker), display manager, power, transparency, polkit, bar" true true

run_plugins() {
  local repo id
  repo=$(ensure_repo omarchy-plugins) || return 1
  mkdir -p "$HOME/.config/omarchy/plugins" "$HOME/.local/bin" "$HOME/.local/share" "$HOME/.config/systemd/user"
  for id in "$repo"/plugins/*/; do
    id=$(basename "$id")
    # muvm boost only means something where muvm runs (Asahi).
    [[ $id == m1-max.muvm-boost ]] && ((!NEEDS_MUVM)) && continue
    link "$repo/plugins/$id" "$HOME/.config/omarchy/plugins/$id"
  done
  local f
  for f in "$repo"/bin/*; do link "$f" "$HOME/.local/bin/$(basename "$f")"; done
  link "$repo/plugins/m1-max.focus-lock/bin/focus-lock" "$HOME/.local/bin/focus-lock"
  link "$repo/share/kali-terminal" "$HOME/.local/share/kali-terminal"
  link "$repo/share/aurora-utility" "$HOME/.local/share/aurora-utility"

  # Software brightness dimmer (Hyprland CTM protocol client), built for this machine.
  local sb=$repo/share/aurora-utility/software-brightness
  if [[ ! -x $sb/dimmer || $sb/dimmer.c -nt $sb/dimmer ]]; then
    (cd "$sb" &&
      wayland-scanner client-header hyprland-ctm-control-v1.xml hyprland-ctm-control-v1-client.h &&
      wayland-scanner private-code hyprland-ctm-control-v1.xml hyprland-ctm-control-v1-protocol.c &&
      cc -std=c11 -O2 -Wall -Wextra dimmer.c hyprland-ctm-control-v1-protocol.c -o dimmer $(pkg-config --cflags --libs wayland-client)) ||
      warn "software brightness dimmer did not build (needs wayland, wayland-protocols, pkgconf)"
  fi
  link "$repo/systemd-user/aurora-software-brightness.service" "$HOME/.config/systemd/user/aurora-software-brightness.service"
  systemctl --user daemon-reload
  systemctl --user enable --now aurora-software-brightness.service 2>/dev/null || warn "aurora-software-brightness did not start (normal outside a Hyprland session)"
}
