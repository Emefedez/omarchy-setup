#!/bin/bash
# Toggle transparency on the focused window. Terminals are translucent by default
# (rule-applied), so they toggle a "solid" override; other windows toggle "translucent".
if hyprctl activewindow -j | jq -e '.tags | index("terminal*") or index("terminal")' >/dev/null; then
  tag=solid
else
  tag=translucent
fi
hyprctl dispatch "hl.dsp.window.tag({ tag = '$tag' })" >/dev/null
