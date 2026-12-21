# ThinkPad T480s

- **Speakers**: my EasyEffects setup (presets/convolver impulses mostly taken from GitHub). The
  presets themselves are captured from the machine: `capture.sh` (on the T480s) or, on a reset, the
  `device` component imports them from `~/pre-reset-*/` and commits them here (`home/`).
- `packages.txt`: EasyEffects and the plugin packs its presets use.
- Fan/throttling/battery thresholds/fingerprint: the `fan-control` and `thinkpad` components.
- Monitors: no `monitors.lua` yet: Omarchy's automatic scaling is used (FHD or WQHD panel).
- `post.sh`: Chromium at `--force-device-scale-factor=1` (its UI is oversized on this panel at Hyprland's fractional scale).
