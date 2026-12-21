-- Learn how to configure Hyprland: https://wiki.hypr.land/Configuring/Start/

-- Omarchy's bootstrap keeps path setup out of this user config.
dofile((os.getenv("OMARCHY_PATH") or "/usr/share/omarchy") .. "/default/hypr/bootstrap.lua")

-- Disable all Omarchy default bindings. Add your own in hypr/bindings.lua.
-- omarchy_default_bindings = false
--
-- Or disable only bindings for Omarchy's preinstalled apps/web apps while
-- keeping core window-manager bindings:
-- omarchy_preinstalled_bindings = false

-- Load Omarchy defaults.
require("default.hypr.omarchy")

-- Put your personal overrides in these files. They're loaded after Omarchy's
-- defaults so package updates can improve the defaults without rewriting your
-- ~/.config/hypr files.
require("hypr.monitors")
require("hypr.input")
require("hypr.bindings")
require("hypr.looknfeel")
require("hypr.autostart")

-- Toggle config flags dynamically.
require("default.hypr.toggles")

-- Add any other personal Hyprland configuration below.

-- Transparency is opt-in: windows are opaque unless tagged "translucent".
-- Terminals start translucent; SUPER + BACKSPACE toggles it (scripts/toggle-transparency.sh).
o.window({ tag = "default-opacity" }, { opacity = "1 1" })
o.window({ tag = "chromium-based-browser" }, { opacity = "1 1" })
o.window({ tag = "firefox-based-browser" }, { opacity = "1 1" })
do
  local amount = dofile(os.getenv("HOME") .. "/.config/hypr/transparency.lua")
  local opacity = string.format("%.2f %.2f", 1 - amount.focused / 100, 1 - amount.unfocused / 100)
  o.window({ tag = "terminal" }, { opacity = opacity })
  o.window({ tag = "translucent" }, { opacity = opacity })
end
o.window({ tag = "solid" }, { opacity = "1 1" })
-- o.window("qemu", { workspace = "5" })

-- R Commander's Tk dialogs and data viewer open as class "Toplevel" at coordinates beside the
-- Commander window, which can be off-screen: float and center them instead.
hl.window_rule({ name = "rcmdr-toplevel", match = { class = "^Toplevel$" }, float = true, center = true })

-- Helper window with the "Recargar script" button (Tk class RcmdrReload): floating, pinned so it
-- stays above other windows on every workspace, top-right corner, without taking focus.
hl.window_rule({ name = "rcmdr-reload", match = { class = "^RcmdrReload$" },
  float = true, pin = true, no_initial_focus = true, size = { 220, 70 },
  move = { "(monitor_w-window_w-20)", 50 } })

-- SuperTux Advance (brux engine) draws a fixed 400x240 picture into a non-resizable window that
-- lands floating at an odd size, letterboxed. 1200x720 is 6x that picture in physical pixels on
-- the 2x panel: crisp pixels, no bars. Fullscreen is still available from the game options.
hl.window_rule({ name = "supertux-advance", match = { class = "^brux$" }, float = true, center = true, size = { 1200, 720 } })

-- Focus Lock (m1-max.focus-lock plugin): keeps an active focus lock enforced.
do
  local focus_lock = os.getenv("HOME") .. "/.config/omarchy/plugins/m1-max.focus-lock/hypr/focus-lock.lua"
  local probe = io.open(focus_lock, "r")
  if probe then
    probe:close()
    local ok, err = pcall(dofile, focus_lock)
    if not ok then hl.notification.create({ text = "Focus Lock failed to load: " .. tostring(err), timeout = 10000 }) end
  end
end
