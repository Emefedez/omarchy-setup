-- Keep only your personal keybinding overrides here. Add new bindings or
-- unbind defaults before replacing them.

-- See current bindings and descriptions:
--   omarchy menu keybindings --print

-- To disable every Omarchy default binding, set this in
-- ~/.config/hypr/hyprland.lua before require("default.hypr.omarchy"), then add
-- only the bindings you want below:
--   omarchy_default_bindings = false

-- To disable all preinstalled app/webapp bindings, set:
--   omarchy_preinstalled_bindings = false

-- Add a new binding.
-- o.bind("SUPER + SHIFT + R", "SSH", "alacritty -e ssh your-server")

-- Change an existing binding by unbinding it first, then binding the key again.
-- This example changes SUPER+SPACE from the launcher to the Omarchy root menu.
-- hl.unbind("SUPER + SPACE")
-- o.bind("SUPER + SPACE", "Omarchy menu", "omarchy-menu toggle root")

-- Disable a default binding without replacing it.
-- hl.unbind("SUPER + SHIFT + B")

-- Logitech MX Keys examples:
-- o.bind("SUPER + SHIFT + S", nil, "omarchy-capture-screenshot")
-- o.bind("SUPER + H", nil, "voxtype record toggle")
-- o.bind("SUPER + PERIOD", nil, "omarchy-shell shell toggle omarchy.emojis")

hl.bind("CTRL + SHIFT + 2", hl.dsp.global("com.t3tools.T3Code:capture-window"))

o.bind("SUPER + Q", "Close window", hl.dsp.window.close())
o.bind("SUPER + SHIFT + Q", "Force quit focused application", hl.dsp.window.kill())

-- Send forward Delete without the physically held modifiers.
o.bind("SUPER + ALT + BACKSPACE", "Delete forward", function()
  hl.dispatch(hl.dsp.send_key_state({ mods = "", key = "Delete", state = "down" }))
  hl.timer(function()
    hl.dispatch(hl.dsp.send_key_state({ mods = "", key = "Delete", state = "up" }))
  end, { timeout = 50, type = "oneshot" })
end)

-- Physical Apple ISO < key, immediately left of 1.
hl.unbind("SUPER + grave")
hl.unbind("SUPER + SHIFT + grave")
hl.unbind("SUPER + masculine")
hl.unbind("SUPER + SHIFT + masculine")
o.bind("SUPER + masculine", "Maximize window (keep top bar)", hl.dsp.window.fullscreen({ mode = "maximized" }))
o.bind("SUPER + SHIFT + masculine", "Full screen (cover top bar)", hl.dsp.window.fullscreen({ mode = "fullscreen" }))

-- Push-to-talk voice dictation via the voxtype systemd daemon.
-- On this keyboard the physical F5 arrives as XF86AudioMicMute (keycode 256),
-- so SHIFT + F5 is SHIFT + XF86AudioMicMute.
o.bind("SHIFT + XF86AudioMicMute", "VoxType: dictation toggle", "voxtype record toggle")

-- Omarchy Capture quick-access menu.
-- Note: SUPER + ALT + 5 was previously "Switch to group window 5".
hl.unbind("SUPER + ALT + 5")
o.bind("SUPER + ALT + 5", "Capture menu", "omarchy-menu toggle capture")

-- omaplug-shortcut-start: expose.switch
hl.unbind("SUPER + ALT + TAB")
o.bind("SUPER + ALT + TAB", "Omaplug: expose.switch", "omarchy-shell shell toggle expose.switch")
-- omaplug-shortcut-end: expose.switch

-- Toggle slight transparency on the focused window (replaces Omarchy's opaque toggle).
hl.unbind("SUPER + BACKSPACE")
o.bind("SUPER + BACKSPACE", "Toggle window transparency", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/toggle-transparency.sh"))

-- Plain terminal emulator launch opens/attaches the Work tmux session.
-- TUIs and SUPER + S keep using the untouched launcher.
hl.unbind("SUPER + RETURN")
o.bind("SUPER + RETURN", "Terminal (tmux)", { omarchy = "terminal-tmux" })

-- Display manager hardware controls (DDC/CI).
o.bind("SUPER + ALT + D", "External monitor brightness and contrast", "omarchy-shell omarchy.monitor ddc")

-- Replace the stock focused-display brightness commands with DDC/software fallback.
-- Alt retains the existing precise 1% steps; Shift controls the keyboard backlight.
hl.unbind("XF86MonBrightnessUp")
hl.unbind("XF86MonBrightnessDown")
hl.unbind("ALT + XF86MonBrightnessUp")
hl.unbind("ALT + XF86MonBrightnessDown")
local aurora_brightness = "python3 " .. os.getenv("HOME") .. "/.local/share/aurora-utility/brightness-key.py "
o.bind("XF86MonBrightnessUp", "Focused screen brightness up", aurora_brightness .. "+5%", { locked = true, repeating = true })
o.bind("XF86MonBrightnessDown", "Focused screen brightness down", aurora_brightness .. "5%-", { locked = true, repeating = true })
o.bind("ALT + XF86MonBrightnessUp", "Focused screen brightness up precise", aurora_brightness .. "+1%", { locked = true, repeating = true })
o.bind("ALT + XF86MonBrightnessDown", "Focused screen brightness down precise", aurora_brightness .. "1%-", { locked = true, repeating = true })

-- QEMU VM Manager: Paste host clipboard into active VM
o.bind("SUPER + ALT + V", "Paste clipboard to VM", "vm-paste")
