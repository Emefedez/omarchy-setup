-- See https://wiki.hypr.land/Configuring/Basics/Monitors/
-- List current monitors and supported resolutions with: hyprctl monitors all

-- Monitor scale is Hyprland's scale for the output. It sizes everything
-- Wayland-native, accepts fractions (1.6, 1.75), and applies immediately.
-- "auto" lets Hyprland pick per display.
local omarchy_monitor_scale = 2
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = omarchy_monitor_scale })

-- Configure a specific monitor.
-- hl.monitor({ output = "DP-2", mode = "2560x1440@144", position = "0x0", scale = 1 })

-- Portrait/rotated secondary monitor (transform: 1 = 90°, 3 = 270°).
-- hl.monitor({ output = "DP-2", mode = "preferred", position = "auto", scale = 1, transform = 1 })

-- GDK scale is GDK_SCALE, the factor GTK draws its own UI at. It's what
-- sizes X11/XWayland windows, which Omarchy leaves unscaled so they stay
-- crisp instead of being stretched by the compositor. GTK only honors whole
-- numbers, so use the nearest integer to the monitor scale, and restart an
-- app for a change to reach it.
local omarchy_gdk_scale = 2
hl.env("GDK_SCALE", tostring(omarchy_gdk_scale))

-- Qt Wayland UI already follows the monitor scale. An additional global
-- QT_SCALE_FACTOR multiplies it again, making the Omarchy shell too large.
hl.env("QT_SCALE_FACTOR", "1")

hl.monitor({ output = "HDMI-A-1", mode = "2560x1440@144.002", position = "1512x0", scale = 1.3333334, transform = 0, cm = "srgb", sdrbrightness = 1, sdrsaturation = 1, sdr_min_luminance = 0.2, sdr_max_luminance = 80, vrr = 0 }) -- Display manager: HDMI-A-1

hl.monitor({ output = "eDP-1", mode = "3024x1964@120.0", position = "0x98", scale = 2, transform = 0, cm = "srgb", sdrbrightness = 1, sdrsaturation = 1, sdr_min_luminance = 0.2, sdr_max_luminance = 80, vrr = 0 }) -- Display manager: eDP-1
