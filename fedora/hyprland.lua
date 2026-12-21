hl.config({ input = { kb_layout = "es", touchpad = { tap_to_click = true } } })
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
hl.on("hyprland.start", function()
  hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP HYPRLAND_INSTANCE_SIGNATURE")
  hl.exec_cmd("waybar -c ~/.config/waybar/config.jsonc -s ~/.config/waybar/t480s.css")
  hl.exec_cmd("mako")
  hl.exec_cmd("hypridle")
end)
local function bind(keys, description, action, opts)
  opts = opts or {}
  opts.description = description
  if type(action) == "string" then action = hl.dsp.exec_cmd(action) end
  hl.bind(keys, action, opts)
end
-- Native actions from the source desktop's tiling.lua, with personal overrides applied.
bind("SUPER + W", "Close window", hl.dsp.window.close())
bind("SUPER + Q", "Close window", hl.dsp.window.close())

bind("SUPER + J", "Toggle window split", hl.dsp.layout("togglesplit"))
bind("SUPER + P", "Pseudo window", hl.dsp.window.pseudo())
bind("SUPER + T", "Toggle window floating/tiling", hl.dsp.window.float({ action = "toggle" }))
bind("SUPER + ALT + F", "Full width", hl.dsp.window.fullscreen({ mode = "maximized" }))

bind("SUPER + LEFT", "Focus on left window", hl.dsp.focus({ direction = "l" }))
bind("SUPER + RIGHT", "Focus on right window", hl.dsp.focus({ direction = "r" }))
bind("SUPER + UP", "Focus on above window", hl.dsp.focus({ direction = "u" }))
bind("SUPER + DOWN", "Focus on below window", hl.dsp.focus({ direction = "d" }))

for workspace = 1, 10 do
  local key = "code:" .. tostring(workspace + 9)
  bind("SUPER + " .. key, "Switch to workspace " .. workspace, hl.dsp.focus({ workspace = tostring(workspace) }))
  bind("SUPER + SHIFT + " .. key, "Move window to workspace " .. workspace, hl.dsp.window.move({ workspace = tostring(workspace) }))
  bind("SUPER + SHIFT + ALT + " .. key, "Move window silently to workspace " .. workspace, hl.dsp.window.move({ workspace = tostring(workspace), follow = false }))
end

bind("SUPER + S", "Toggle scratchpad", hl.dsp.workspace.toggle_special("scratchpad"))
bind("SUPER + ALT + S", "Move window to scratchpad", hl.dsp.window.move({ workspace = "special:scratchpad", follow = false }))

bind("SUPER + TAB", "Next workspace", hl.dsp.focus({ workspace = "e+1" }))
bind("SUPER + SHIFT + TAB", "Previous workspace", hl.dsp.focus({ workspace = "e-1" }))
bind("SUPER + CTRL + TAB", "Former workspace", hl.dsp.focus({ workspace = "previous" }))

bind("SUPER + SHIFT + ALT + LEFT", "Move workspace to left monitor", hl.dsp.workspace.move({ monitor = "l" }))
bind("SUPER + SHIFT + ALT + RIGHT", "Move workspace to right monitor", hl.dsp.workspace.move({ monitor = "r" }))
bind("SUPER + SHIFT + ALT + UP", "Move workspace to up monitor", hl.dsp.workspace.move({ monitor = "u" }))
bind("SUPER + SHIFT + ALT + DOWN", "Move workspace to down monitor", hl.dsp.workspace.move({ monitor = "d" }))

bind("SUPER + SHIFT + LEFT", "Swap window to the left", hl.dsp.window.swap({ direction = "l" }))
bind("SUPER + SHIFT + RIGHT", "Swap window to the right", hl.dsp.window.swap({ direction = "r" }))
bind("SUPER + SHIFT + UP", "Swap window up", hl.dsp.window.swap({ direction = "u" }))
bind("SUPER + SHIFT + DOWN", "Swap window down", hl.dsp.window.swap({ direction = "d" }))

bind("ALT + TAB", "Focus on next window", hl.dsp.window.cycle_next())
bind("ALT + SHIFT + TAB", "Focus on previous window", hl.dsp.window.cycle_next({ next = false }))
bind("ALT + TAB", "Reveal active window on top", hl.dsp.window.bring_to_top())
bind("ALT + SHIFT + TAB", "Reveal active window on top", hl.dsp.window.bring_to_top())

bind("CTRL + ALT + TAB", "Focus on next monitor", hl.dsp.focus({ monitor = "+1" }))
bind("CTRL + ALT + SHIFT + TAB", "Focus on previous monitor", hl.dsp.focus({ monitor = "-1" }))

bind("SUPER + code:20", "Expand window left", hl.dsp.window.resize({ x = -100, y = 0, relative = true }))
bind("SUPER + code:21", "Shrink window left", hl.dsp.window.resize({ x = 100, y = 0, relative = true }))
bind("SUPER + SHIFT + code:20", "Shrink window up", hl.dsp.window.resize({ x = 0, y = -100, relative = true }))
bind("SUPER + SHIFT + code:21", "Expand window down", hl.dsp.window.resize({ x = 0, y = 100, relative = true }))

bind("SUPER + ALT + code:20", "Expand window left a little", hl.dsp.window.resize({ x = -25, y = 0, relative = true }))
bind("SUPER + ALT + code:21", "Shrink window left a little", hl.dsp.window.resize({ x = 25, y = 0, relative = true }))
bind("SUPER + SHIFT + ALT + code:20", "Shrink window up a little", hl.dsp.window.resize({ x = 0, y = -25, relative = true }))
bind("SUPER + SHIFT + ALT + code:21", "Expand window down a little", hl.dsp.window.resize({ x = 0, y = 25, relative = true }))

bind("SUPER + CTRL + code:20", "Expand window left a lot", hl.dsp.window.resize({ x = -300, y = 0, relative = true }))
bind("SUPER + CTRL + code:21", "Shrink window left a lot", hl.dsp.window.resize({ x = 300, y = 0, relative = true }))
bind("SUPER + CTRL + SHIFT + code:20", "Shrink window up a lot", hl.dsp.window.resize({ x = 0, y = -300, relative = true }))
bind("SUPER + CTRL + SHIFT + code:21", "Expand window down a lot", hl.dsp.window.resize({ x = 0, y = 300, relative = true }))

bind("SUPER + mouse_down", "Scroll active workspace forward", hl.dsp.focus({ workspace = "e+1" }))
bind("SUPER + mouse_up", "Scroll active workspace backward", hl.dsp.focus({ workspace = "e-1" }))

bind("SUPER + mouse:272", "Move window", hl.dsp.window.drag(), { mouse = true })
bind("SUPER + mouse:273", "Resize window", hl.dsp.window.resize(), { mouse = true })

bind("SUPER + G", "Toggle window grouping", hl.dsp.group.toggle())
bind("SUPER + ALT + G", "Move active window out of group", hl.dsp.window.move({ out_of_group = true }))

bind("SUPER + ALT + LEFT", "Move window to group on left", hl.dsp.window.move({ into_group = "l" }))
bind("SUPER + ALT + RIGHT", "Move window to group on right", hl.dsp.window.move({ into_group = "r" }))
bind("SUPER + ALT + UP", "Move window to group on top", hl.dsp.window.move({ into_group = "u" }))
bind("SUPER + ALT + DOWN", "Move window to group on bottom", hl.dsp.window.move({ into_group = "d" }))

bind("SUPER + ALT + SHIFT + TAB", "Previous window in group", hl.dsp.group.prev())

bind("SUPER + CTRL + LEFT", "Move grouped window focus left", hl.dsp.group.prev())
bind("SUPER + CTRL + RIGHT", "Move grouped window focus right", hl.dsp.group.next())

bind("SUPER + ALT + mouse_down", "Next window in group", hl.dsp.group.next())
bind("SUPER + ALT + mouse_up", "Previous window in group", hl.dsp.group.prev())

for index = 1, 4 do
  bind("SUPER + ALT + code:" .. tostring(index + 9), "Switch to group window " .. index, hl.dsp.group.active({ index = index }))
end

hl.bind("CTRL + SHIFT + 2", hl.dsp.global("com.t3tools.T3Code:capture-window"))
bind("SUPER + SHIFT + Q", "Force quit focused application", hl.dsp.window.kill())
bind("SUPER + code:49", "Maximize window (keep top bar) [º key]", hl.dsp.window.fullscreen({ mode = "maximized" }))
bind("SUPER + SHIFT + code:49", "Full screen (cover top bar) [º key]", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
bind("SUPER + ALT + code:49", "Move window to next monitor [º key]", hl.dsp.window.move({ monitor = "+1" }))
bind("SHIFT + XF86AudioMicMute", "VoxType: dictation toggle", "voxtype record toggle")
bind("SHIFT + F5", "VoxType: dictation toggle", "voxtype record toggle")
bind("SUPER + ALT + V", "Paste clipboard to VM", "vm-paste")
bind("SUPER + RETURN","Terminal","foot")
bind("SUPER + SHIFT + RETURN","Work","foot tmux new-session -A -s Work")
bind("SUPER + F","Browser","firefox")
bind("SUPER + SHIFT + B","Browser","firefox")
bind("SUPER + SHIFT + F","Files","nautilus")
bind("SUPER + SPACE","Launcher","fuzzel")
bind("SUPER + ALT + SPACE","Apps","fuzzel")
bind("SUPER + SHIFT + SPACE","Toggle bar","pkill -USR1 -x waybar")
bind("SUPER + CTRL + L","Lock","hyprlock")
bind("SUPER + SHIFT + CTRL + A","Agent","foot codex")
bind("SUPER + ALT + TAB","Window picker",[[hyprctl clients -j | jq -r '.[] | "\(.address) \(.title)"' | fuzzel -d | cut -d' ' -f1 | xargs -r -I% hyprctl dispatch "hl.dsp.focus({window='address:%'})"]])
local region = [[area=$(slurp) && grim -g "$area" - | wl-copy]]
bind("SUPER + SHIFT + S","Screenshot",region)
bind("SUPER + F11","Region",region)
bind("SUPER + F12","Display","grim - | wl-copy")
bind("PRINT","Screenshot",region)
bind("SUPER + ALT + 5","Capture","~/.config/hypr/actions capture")
bind("SUPER + CTRL + C","Capture","~/.config/hypr/actions capture")
bind("SUPER + BACKSPACE","Transparency",hl.dsp.window.tag({tag="translucent"}))
hl.window_rule({name="translucent",match={tag="translucent"},opacity="0.98 0.97"})
for key,cmd in pairs({
  XF86AudioRaiseVolume="wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+",
  XF86AudioLowerVolume="wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-",
  XF86AudioMute="wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle",
  XF86AudioMicMute="wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle",
  XF86MonBrightnessUp="~/.config/hypr/actions brightness +5%",
  XF86MonBrightnessDown="~/.config/hypr/actions brightness 5%-",
  XF86AudioPlay="playerctl play-pause", XF86AudioPrev="playerctl previous", XF86AudioNext="playerctl next"
}) do bind(key,key,cmd,{locked=true,repeating=key:match("Up$")~=nil or key:match("Down$")~=nil}) end
local function send_shortcut_once(mods, key)
  return function()
    hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "down" }))
    hl.timer(function()
      hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "up" }))
    end, { timeout = 50, type = "oneshot" })
  end
end

local function active_is_terminal()
  local w = hl.get_active_window()
  if w and (w.class == "foot" or w.class == "kitty") then return true end
  for _, tag in ipairs((w and w.tags) or {}) do
    if tag:gsub("%*$", "") == "terminal" then return true end
  end
  return false
end

local function clipboard(mods, key, terminal_mods, terminal_key)
  return function()
    if active_is_terminal() then
      send_shortcut_once(terminal_mods, terminal_key)()
    else
      send_shortcut_once(mods, key)()
    end
  end
end

bind("SUPER + C","Copy",clipboard("CTRL","C","CTRL","Insert"))
bind("SUPER + V","Paste",clipboard("CTRL","V","SHIFT","Insert"))
bind("SUPER + X","Cut",send_shortcut_once("CTRL","X"))
bind("SUPER + ALT + BACKSPACE","Forward delete",send_shortcut_once("","Delete"))
bind("F9","Start dictation","voxtype record start")
bind("F9","Stop dictation","voxtype record stop",{release=true})
bind("SUPER + CTRL + X","Dictation","voxtype record toggle")
bind("ALT + XF86MonBrightnessUp","Other display brighter","~/.config/hypr/actions brightness --unfocused +5%",{locked=true,repeating=true})
bind("ALT + XF86MonBrightnessDown","Other display dimmer","~/.config/hypr/actions brightness --unfocused 5%-",{locked=true,repeating=true})
local commands = {
  ["SUPER + F10"]="~/.config/hypr/actions window",
  ["SUPER + ALT + D"]="~/.config/hypr/actions ddc",
  ["SUPER + ESCAPE"]="~/.config/hypr/actions power",
  ["SUPER + CTRL + A"]="pavucontrol", ["SUPER + CTRL + B"]="blueman-manager",
  ["SUPER + CTRL + T"]="foot btop", ["SUPER + CTRL + W"]="foot nmtui",
  ["SUPER + CTRL + P"]="~/.config/hypr/actions power",
  ["SUPER + CTRL + D"]="wdisplays",
  ["SUPER + CTRL + Q"]="gnome-calculator", XF86Calculator="gnome-calculator",
  ["SUPER + K"]=[[hyprctl -j binds | jq -r '.[] | select(.description!="") | "\(.modmask) \(.key)  \(.description)"' | fuzzel -d]],
  ["SUPER + ALT + K"]="foot sh -c 'tmux list-keys | less'",
  ["SUPER + comma"]="makoctl dismiss", ["SUPER + SHIFT + comma"]="makoctl dismiss -a",
  ["SUPER + CTRL + comma"]="makoctl mode -t do-not-disturb",
  ["SUPER + ALT + comma"]="makoctl invoke", ["SUPER + ALT + SHIFT + comma"]="makoctl restore",
  ["SUPER + SHIFT + ALT + B"]="firefox --private-window",
  ["SUPER + SHIFT + N"]="foot vim", ["SUPER + ALT + RETURN"]="foot tmux",
  ["SUPER + SHIFT + W"]="~/.local/share/notecomplete/NoteComplete.AppImage",
  ["SUPER + SHIFT + D"]="foot sh -c 'podman ps -a; exec bash'",
  ["SUPER + SHIFT + G"]="signal-desktop", ["SUPER + SHIFT + O"]="obsidian",
  ["SUPER + SHIFT + SLASH"]="keepassxc", ["SUPER + SHIFT + M"]="spotify",
  ["SUPER + SHIFT + E"]="xdg-email", ["SUPER + SHIFT + ALT + E"]="xdg-email mailto:",
  ["ALT + XF86AudioPlay"]="playerctl next", ["ALT + SHIFT + XF86AudioPlay"]="playerctl previous",
  XF86AudioPause="playerctl pause",
  ["ALT + XF86AudioRaiseVolume"]="wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 1%+",
  ["ALT + XF86AudioLowerVolume"]="wpctl set-volume @DEFAULT_AUDIO_SINK@ 1%-",
  ["SHIFT + XF86AudioMute"]="pavucontrol", ["SHIFT + XF86AudioPlay"]="pavucontrol",
  ["SHIFT + XF86AudioPause"]="pavucontrol"
}
for key,cmd in pairs(commands) do bind(key,cmd,cmd) end
for key,url in pairs({
  A="chatgpt.com", ["ALT + A"]="grok.com", C="calendar.google.com",
  Y="youtube.com", ["ALT + G"]="web.whatsapp.com", ["CTRL + G"]="messages.google.com/web",
  P="photos.google.com", X="x.com", ["ALT + X"]="x.com/compose/post"
}) do bind("SUPER + SHIFT + "..key,url,"xdg-open https://"..url) end
for i,cmd in ipairs({"foot codex","pavucontrol","blueman-manager","wdisplays","gnome-calendar",
  "foot nmtui","~/.config/hypr/actions power","foot btop","~/.config/hypr/focus-lock"}) do
  bind("SUPER + CTRL + code:"..(9+i),"Panel "..i,cmd)
end
for _,key in ipairs({"XF86KbdBrightness","SHIFT + XF86MonBrightness"}) do
  bind(key.."Up","Keyboard brighter","brightnessctl -d '*kbd_backlight' set +1")
  bind(key.."Down","Keyboard dimmer","brightnessctl -d '*kbd_backlight' set 1-")
end
dofile(os.getenv("HOME").."/.config/hypr/focus-lock.lua")
bind("SUPER + CTRL + F","Maximize",hl.dsp.window.fullscreen({mode="maximized"}))
bind("SUPER + ALT + F12","Record display","~/.config/hypr/actions record")
bind("ALT + PRINT","Record display","~/.config/hypr/actions record")
bind("SUPER + PRINT","Pick color","hyprpicker -a")
bind("SUPER + CTRL + PRINT","OCR","~/.config/hypr/actions ocr")
bind("SUPER + CTRL + V","Clipboard history","~/.config/hypr/actions clipboard")
bind("SUPER + CTRL + ALT + T","Time",[[notify-send "$(date)"]])
bind("SUPER + CTRL + ALT + B","Battery",[[notify-send Battery "$(cat /sys/class/power_supply/BAT*/capacity)%"]])
bind("SUPER + CTRL + ALT + D","Calendar","gnome-calendar")
bind("SUPER + CTRL + H","Hardware","foot btop")
bind("SUPER + CTRL + Delete","Display controls","wdisplays")
bind("SUPER + CTRL + ALT + Delete","Mirror controls","wdisplays")
bind("SUPER + SLASH","Display scale","wdisplays")
bind("SUPER + ALT + SLASH","Display scale","wdisplays")
bind("SUPER + SHIFT + ALT + F","Files in active directory",function()
  local win = hl.get_active_window()
  if win and tonumber(win.pid) then hl.exec_cmd("nautilus /proc/"..tonumber(win.pid).."/cwd") end
end)
local gaps = true
bind("SUPER + SHIFT + BACKSPACE","Toggle gaps",function()
  gaps = not gaps
  hl.config({general={gaps_in=gaps and 5 or 0,gaps_out=gaps and 10 or 0}})
end)
bind("SUPER + CTRL + Z","Zoom",function()
  hl.config({cursor={zoom_factor=(hl.get_config("cursor.zoom_factor") or 1)+1}})
end)
bind("SUPER + CTRL + ALT + Z","Reset zoom",function() hl.config({cursor={zoom_factor=1}}) end)
bind("SUPER + O","Float and pin",function()
  local win=hl.get_active_window()
  if not win then return end
  local was_tiled = not win.pinned and not win.floating
  if win.pinned then hl.dispatch(hl.dsp.window.pin({})) end
  hl.dispatch(hl.dsp.window.float({action="toggle"}))
  if was_tiled then hl.dispatch(hl.dsp.window.pin({})) end
end)
bind("SUPER + ALT + Home","Save width","~/.config/hypr/actions save-width")
bind("SUPER + Home","Restore width","~/.config/hypr/actions restore-width")
bind("SUPER + CTRL + RETURN","Herdr","foot herdr")
bind("SUPER + CTRL + K","Herdr help","foot sh -c 'herdr --help | less'")
bind("SUPER + SHIFT + ALT + M","Music TUI","foot cliamp")
bind("SUPER + CTRL + N","Night light","pkill -x hyprsunset || hyprsunset -t 4200")
bind("SUPER + CTRL + I","Idle lock","~/.config/hypr/actions idle")
bind("SUPER + CTRL + O","Desktop controls","~/.config/hypr/actions controls")
bind("XF86PowerOff","Power","~/.config/hypr/actions power")
bind("XF86Eject","Eject","eject")
bind("SUPER + CTRL + R","Reminder","~/.config/hypr/actions reminder")
bind("SUPER + CTRL + ALT + R","List reminders","~/.config/hypr/actions reminders")
bind("SUPER + SHIFT + CTRL + R","Clear reminders","~/.config/hypr/actions clear-reminders")
