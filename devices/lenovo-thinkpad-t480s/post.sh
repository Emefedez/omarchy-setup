#!/usr/bin/env bash
# T480s extras, run last by the device component.
# Chromium: the 1080p panel runs at a fractional Hyprland scale and Chromium's own UI gets too big on
# top of it; render it at scale 1 (change the number to taste: 1.1, 1.25, ...).
flags=$HOME/.config/chromium-flags.conf
if ! grep -q '^--force-device-scale-factor' "$flags" 2>/dev/null; then
  mkdir -p "$(dirname "$flags")"
  printf '%s\n' '--force-device-scale-factor=1' >>"$flags"
fi
