-- Focus Lock, compositor side.
--
-- Loaded from ~/.config/hypr/hyprland.lua on every config (re)load. While a
-- lock is active you are kept inside the locked apps, one per workspace:
--   * every keybind is swapped for the "focus-lock" submap, which only keeps
--     copy/paste, media/brightness keys, the lid switch, the screen locker,
--     SUPER+1..0 / SUPER+TAB between the locked workspaces, and the power key
--     (which asks to power off, the only way out);
--   * unrelated windows are parked and restored when the timer expires.
--   * workspace, special workspace and focus changes snap back;
--   * a locked app that dies is relaunched on its workspace.
--
-- The lock lives until its minutes run out (if set) or the kernel boot id
-- changes: a power off (or reboot) ends it, logging out or reloading Hyprland
-- does not.
--
-- State is written to ~/.local/state/t480s-focus-lock/: state.lua for this
-- module, state.json for the shell service (banner, DND, panel blocking).

local M = {}

local HOME = os.getenv("HOME") or ""
local STATE_DIR = HOME .. "/.local/state/t480s-focus-lock"
local STATE_LUA = STATE_DIR .. "/state.lua"
local STATE_JSON = STATE_DIR .. "/state.json"
local SUBMAP = "focus-lock"
local PARKING = "special:focus-lock-parked"
local FOCUS_LOCK_BIN = HOME .. "/.config/hypr/focus-lock"

-- Windows any app may need while locked: file pickers, screen-share picker,
-- password prompts. Lua patterns matched against the window class.
local HELPER_CLASSES = {
  "^xdg%-desktop%-portal",
  "^org%.freedesktop%.impl%.portal",
  "^hyprland%-share%-picker$",
  "^pinentry",
}

local S = nil          -- active lock state, nil when unlocked

---------------------------------------------------------------- utilities

local function read_file(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local data = f:read("a")
  f:close()
  return data
end

local function write_atomic(path, data)
  local tmp = path .. ".tmp"
  local f = io.open(tmp, "w")
  if not f then return false end
  f:write(data)
  f:close()
  return os.rename(tmp, path)
end

local function boot_id()
  return ((read_file("/proc/sys/kernel/random/boot_id") or ""):gsub("%s+", ""))
end

local function shell_quote(value)
  return "'" .. tostring(value):gsub("'", "'\\''") .. "'"
end

local function parent_pid(pid)
  local stat = read_file("/proc/" .. pid .. "/stat")
  if not stat then return nil end
  -- comm may contain spaces/parens; fields resume after the last ')'.
  local ppid = stat:match(".*%)%s+%S+%s+(%d+)")
  return ppid and tonumber(ppid) or nil
end

-- True when `pid` is `ancestor` or one of its descendants.
local function in_tree(pid, ancestor)
  if not pid or not ancestor or pid <= 1 or ancestor <= 1 then return false end
  local current = pid
  for _ = 1, 64 do
    if current == ancestor then return true end
    if not current or current <= 1 then return false end
    current = parent_pid(current)
  end
  return false
end

local function read_cmdline(pid)
  local raw = read_file("/proc/" .. pid .. "/cmdline") or ""
  local argv = {}
  for arg in raw:gmatch("([^%z]*)%z") do table.insert(argv, arg) end
  return argv
end

local function read_cwd(pid)
  local pipe = io.popen("readlink " .. shell_quote("/proc/" .. pid .. "/cwd") .. " 2>/dev/null")
  if not pipe then return HOME end
  local cwd = (pipe:read("a") or ""):gsub("%s+$", "")
  pipe:close()
  return cwd ~= "" and cwd or HOME
end

local function later(fn, ms)
  hl.timer(fn, { timeout = ms or 1, type = "oneshot" })
end

local function notify(text, color)
  hl.notification.create({ text = "Focus Lock: " .. text, timeout = 4000, color = color or "rgb(c0caf5)" })
end

---------------------------------------------------------------- persistence

local function lua_literal(value)
  local kind = type(value)
  if kind == "string" then return string.format("%q", value) end
  if kind == "number" or kind == "boolean" then return tostring(value) end
  if kind == "table" then
    local parts = {}
    if #value > 0 then
      for _, item in ipairs(value) do table.insert(parts, lua_literal(item)) end
    else
      for key, item in pairs(value) do
        table.insert(parts, "[" .. string.format("%q", key) .. "] = " .. lua_literal(item))
      end
    end
    return "{ " .. table.concat(parts, ", ") .. " }"
  end
  return "nil"
end

local function json_string(value)
  local escaped = value:gsub('[%c"\\]', function(c)
    local map = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
    return map[c] or string.format("\\u%04x", c:byte())
  end)
  return '"' .. escaped .. '"'
end

local function json(value, as_array)
  local kind = type(value)
  if kind == "string" then return json_string(value) end
  if kind == "number" or kind == "boolean" then return tostring(value) end
  if kind == "table" then
    local parts = {}
    if as_array or #value > 0 then
      for _, item in ipairs(value) do table.insert(parts, json(item)) end
      return "[" .. table.concat(parts, ",") .. "]"
    end
    for key, item in pairs(value) do table.insert(parts, json_string(key) .. ":" .. json(item)) end
    return "{" .. table.concat(parts, ",") .. "}"
  end
  return "null"
end

local function public_state(active)
  local s = S or {}
  local slots = {}
  for _, slot in ipairs(s.slots or {}) do
    table.insert(slots, {
      class = slot.class,
      title = slot.title,
      workspace = slot.ws_name,
      relaunching = slot.relaunching or false,
      relaunch_count = slot.relaunch_count or 0,
    })
  end
  return {
    active = active,
    boot_id = s.boot_id or boot_id(),
    started = s.started or 0,
    expires = s.expires or 0,
    current = s.current or 1,
    slots = slots,
    dnd_before = s.dnd_before or "off",
  }
end

local function encode_public(active)
  local state = public_state(active)
  local slots = json(state.slots, true)
  state.slots = nil
  return json(state):gsub("}$", ',"slots":' .. slots .. "}")
end

local function save()
  os.execute("mkdir -p " .. shell_quote(STATE_DIR))
  write_atomic(STATE_LUA, "return " .. lua_literal(S) .. "\n")
  write_atomic(STATE_JSON, encode_public(true) .. "\n")
end

local function load_state()
  local ok, state = pcall(dofile, STATE_LUA)
  if not ok or type(state) ~= "table" or type(state.slots) ~= "table" or #state.slots == 0 then return nil end
  if state.boot_id ~= boot_id() then
    -- Powered off since this lock started: it is over. state.json stays for
    -- the shell service, which restores Do Not Disturb and removes it.
    os.remove(STATE_LUA)
    return nil
  end
  state.parked = state.parked or {}
  state.current = state.current or 1
  return state
end

---------------------------------------------------------------- slots

local function sel(address)
  return "address:" .. address
end

local function ws_selector(slot)
  if slot.ws_id and slot.ws_id > 0 then return tostring(slot.ws_id) end
  return "name:" .. slot.ws_name
end

local function launch_pid_file(index)
  return STATE_DIR .. "/launch-" .. index .. ".pid"
end

local function is_helper(w)
  local class = w.class or ""
  for _, pattern in ipairs(HELPER_CLASSES) do
    if class:find(pattern) then return true end
  end
  return false
end

local function slot_for_ws(name)
  for index, slot in ipairs(S.slots) do
    if slot.ws_name == name then return index, slot end
  end
  return nil
end

-- Does window `w` belong to the app locked in `slot`? Same window, same app
-- class, or a process in the app's tree (its children may open windows).
local function slot_owns(index, slot, w)
  if w.address == slot.address then return true end
  if slot.class ~= "" and (w.class == slot.class or w.initial_class == slot.class) then return true end
  if slot.pid and in_tree(w.pid, slot.pid) then return true end
  if slot.relaunching then
    local pid = tonumber(((read_file(launch_pid_file(index)) or ""):gsub("%s+", "")))
    if pid and in_tree(w.pid, pid) then return true end
  end
  return false
end

-- The slot a window belongs to. When several locked apps could own it (say,
-- two windows of one single-instance terminal), prefer the slot of the
-- workspace the window is on, then the slot you are in.
local function owner(w)
  if not S or not w then return nil end
  local found = {}
  for index, slot in ipairs(S.slots) do
    if slot.address == w.address then return index, slot end
    if slot_owns(index, slot, w) then table.insert(found, index) end
  end
  if #found == 0 then return nil end
  local ws = w.workspace and w.workspace.name
  for _, index in ipairs(found) do
    if S.slots[index].ws_name == ws then return index, S.slots[index] end
  end
  for _, index in ipairs(found) do
    if index == S.current then return index, S.slots[index] end
  end
  return found[1], S.slots[found[1]]
end

-- A window may stay where it is: a helper dialog on a locked workspace, or a
-- locked app's window on that app's workspace.
local function in_place(w)
  local ws = w.workspace and w.workspace.name
  local index = slot_for_ws(ws)
  if not index then return false end
  if is_helper(w) then return true end
  local owner_index = owner(w)
  return owner_index == index
end

local function slot_window(slot)
  if not slot.address or slot.address == "" then return nil end
  return hl.get_window(sel(slot.address))
end

local function current_slot()
  return S.slots[S.current] or S.slots[1]
end

local function focus_slot(slot)
  local w = slot_window(slot)
  if w then
    hl.dispatch(hl.dsp.focus({ window = sel(w.address) }))
  else
    hl.dispatch(hl.dsp.focus({ workspace = ws_selector(slot) }))
  end
end

local function focus_current()
  focus_slot(current_slot())
end

local function move_to_slot(w, slot)
  if not (w.workspace and w.workspace.name == slot.ws_name) then
    hl.dispatch(hl.dsp.window.move({ workspace = ws_selector(slot), follow = false, window = sel(w.address) }))
  end
end

local function maximize(w)
  if w and (w.fullscreen or 0) == 0 then
    hl.dispatch(hl.dsp.window.fullscreen_state({ internal = 1, client = -1, window = sel(w.address) }))
  end
end

local function park(w)
  if w.pinned then hl.dispatch(hl.dsp.window.pin({ action = "disable", window = sel(w.address) })) end
  hl.dispatch(hl.dsp.window.move({ workspace = PARKING, follow = false, window = sel(w.address) }))
  for _, address in ipairs(S.parked) do
    if address == w.address then return end
  end
  table.insert(S.parked, w.address)
  save()
end


local function adopt(index, w, why)
  local slot = S.slots[index]
  slot.address = w.address
  slot.pid = w.pid
  slot.class = (w.class ~= "" and w.class) or slot.class
  slot.title = w.title or slot.title
  slot.relaunching = false
  os.remove(launch_pid_file(index))
  save()
  later(function()
    local current = hl.get_window(sel(w.address))
    if not current then return end
    move_to_slot(current, slot)
    if S.current == index then focus_slot(slot) end
    maximize(current)
  end, 50)
  if why then notify(why) end
end

---------------------------------------------------------------- relaunch

local function relaunch_backoff(slot)
  return math.min(60, 10 * 2 ^ math.max(0, (slot.relaunch_count or 1) - 1))
end

local function relaunch(index)
  local slot = S.slots[index]
  slot.relaunching = true
  slot.relaunch_count = (slot.relaunch_count or 0) + 1
  slot.relaunch_at = os.time()
  if #slot.cmd == 0 then
    slot.relaunch_at = os.time() + 3600
    save()
    notify(slot.class .. " is gone and can't be relaunched", "rgb(f7768e)")
    return
  end
  save()
  local argv = {}
  for _, arg in ipairs(slot.cmd) do table.insert(argv, shell_quote(arg)) end
  local script = "echo $$ > " .. shell_quote(launch_pid_file(index))
    .. "; cd " .. shell_quote(slot.cwd or HOME) .. " 2>/dev/null"
    .. "; exec " .. table.concat(argv, " ")
  -- Launch from the slot's workspace so the window opens there, then go back
  -- to where you were.
  local back = S.current
  hl.dispatch(hl.dsp.focus({ workspace = ws_selector(slot) }))
  hl.exec_cmd("sh -c " .. shell_quote(script))
  if back ~= index then
    later(guard(function()
      S.current = back
      focus_current()
    end), 300)
  end
  notify("relaunching " .. (slot.class ~= "" and slot.class or slot.cmd[1]))
end

-- A locked window is gone: take over another window of the same app, or
-- relaunch it.
local function check_slot(index)
  local slot = S.slots[index]
  if slot_window(slot) then return end
  if slot.relaunching then
    if os.time() - (slot.relaunch_at or 0) >= relaunch_backoff(slot) then relaunch(index) end
    return
  end
  local fallback = nil
  for _, w in ipairs(hl.get_windows() or {}) do
    if not is_helper(w) and slot_owns(index, slot, w) then
      local taken = false
      for other_index, other in ipairs(S.slots) do
        if other_index ~= index and other.address == w.address then taken = true end
      end
      if not taken then
        if w.workspace and w.workspace.name == slot.ws_name then
          adopt(index, w)
          return
        end
        fallback = fallback or w
      end
    end
  end
  if fallback then
    adopt(index, fallback)
    return
  end
  relaunch(index)
end

local function check_slots()
  for index = 1, #S.slots do check_slot(index) end
end

---------------------------------------------------------------- lock lifecycle

local function enforce_submap()
  if hl.get_current_submap() ~= SUBMAP then
    hl.dispatch(hl.dsp.submap(SUBMAP))
  end
end

local function hide_special()
  local special = hl.get_active_special_workspace()
  if special then
    local name = (special.name or ""):gsub("^special:?", "")
    hl.dispatch(hl.dsp.workspace.toggle_special(name))
  end
end

-- Anything that is not where it belongs: a locked app's stray window goes to
-- its workspace, foreign windows on locked workspaces (or pinned over them)
-- get parked.
local function sweep()
  for _, w in ipairs(hl.get_windows() or {}) do
    local ws = w.workspace and w.workspace.name or ""
    local special = ws:find("^special") ~= nil
    if not special and (slot_for_ws(ws) or w.pinned) and not in_place(w) then
      local index = owner(w)
      if index and not w.pinned then
        local slot = S.slots[index]
        if slot.address == w.address then move_to_slot(w, slot) end
      elseif not is_helper(w) then
        park(w)
      end
    end
  end
end

local function guard_focus()
  local ws = hl.get_active_workspace()
  local index = ws and slot_for_ws(ws.name)
  if not index then
    focus_current()
    return
  end
  if index ~= S.current then
    S.current = index
    save()
  end
  local aw = hl.get_active_window()
  if aw and not in_place(aw) then focus_current() end
end

local function apply()
  if not S then return end
  enforce_submap()
  hide_special()
  sweep()
  check_slots()
  for _, slot in ipairs(S.slots) do
    local w = slot_window(slot)
    if w then
      move_to_slot(w, slot)
      maximize(w)
    end
  end
  focus_current()
end

local function finish()
  local parked = S.parked or {}
  local back = ws_selector(current_slot())
  local final = encode_public(false)
  for index = 1, #S.slots do os.remove(launch_pid_file(index)) end
  S = nil
  os.remove(STATE_LUA)
  write_atomic(STATE_JSON, final .. "\n")
  hl.dispatch(hl.dsp.submap("reset"))
  for _, address in ipairs(parked) do
    if hl.get_window(sel(address)) then
      hl.dispatch(hl.dsp.window.move({ workspace = back, follow = false, window = sel(address) }))
    end
  end
  notify("time's up, you're free")
end

local function new_slot(w)
  return {
    address = w.address,
    pid = w.pid,
    class = w.class or "",
    title = w.title or "",
    ws_id = w.workspace and w.workspace.id or 0,
    ws_name = w.workspace and w.workspace.name or "",
    cmd = read_cmdline(w.pid),
    cwd = read_cwd(w.pid),
    relaunching = false,
    relaunch_count = 0,
  }
end

-- opts: { dnd_before = "on"|"off", trial_seconds = n (0 = until power off),
--         addresses = "0x..,0x.." }
-- One app per workspace: a later window on an already used workspace is
-- skipped. With no usable address the focused window is locked.
function M.start(opts)
  opts = opts or {}
  if S then
    notify("already locked")
    return
  end
  local slots, used = {}, {}
  local function add(w)
    local ws = w and w.workspace
    if not ws or ws.special or (ws.name or ""):find("^special") or used[ws.name] then return end
    used[ws.name] = true
    table.insert(slots, new_slot(w))
  end
  for address in tostring(opts.addresses or ""):gmatch("[^,%s]+") do
    add(hl.get_window(sel(address)))
  end
  if #slots == 0 then add(hl.get_active_window()) end
  if #slots == 0 then
    notify("no window to lock to", "rgb(f7768e)")
    return
  end

  local active = hl.get_active_workspace()
  local current = 1
  for index, slot in ipairs(slots) do
    if active and slot.ws_name == active.name then current = index end
  end
  local trial = tonumber(opts.trial_seconds) or 0
  S = {
    boot_id = boot_id(),
    started = os.time(),
    expires = trial > 0 and (os.time() + trial) or 0,
    current = current,
    slots = slots,
    dnd_before = opts.dnd_before == "on" and "on" or "off",
    parked = {},
  }
  save()
  apply()
end

function M.stop() if S then finish() end end
function M.active()
  return S ~= nil
end

-- Power off closes every window first; hold off relaunching them while it
-- does. If the power off never happens, enforcement resumes after a minute.
local powering_off_until = 0
function M.powering_off()
  powering_off_until = os.time() + 60
end

-- Switch to the n-th workspace key (1..10) if it holds a locked app.
local function goto_workspace(name)
  if not S then return end
  local index = slot_for_ws(name)
  if index then
    S.current = index
    save()
    focus_slot(S.slots[index])
  end
end

local function cycle(step)
  if not S then return end
  local total = #S.slots
  S.current = ((S.current - 1 + step) % total) + 1
  save()
  focus_slot(S.slots[S.current])
end

---------------------------------------------------------------- submap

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

-- Only what you need to work in the locked apps. Everything else (launchers,
-- menus, window management, panels, other workspaces) is absent.
hl.define_submap(SUBMAP, function()
  local function cmd(command) return hl.dsp.exec_cmd(command) end
  local held = { locked = true, repeating = true }
  local locked = { locked = true }

  for n = 1, 10 do
    local name = tostring(n % 10 == 0 and 10 or n)
    hl.bind("SUPER + code:" .. (9 + n), function() goto_workspace(name) end)
  end
  hl.bind("SUPER + TAB", function() cycle(1) end)
  hl.bind("SUPER + SHIFT + TAB", function() cycle(-1) end)

  hl.bind("SUPER + C", clipboard("CTRL", "C", "CTRL", "Insert"))
  hl.bind("SUPER + V", clipboard("CTRL", "V", "SHIFT", "Insert"))
  hl.bind("SUPER + X", send_shortcut_once("CTRL", "X"))

  hl.bind("XF86AudioRaiseVolume", cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), held)
  hl.bind("XF86AudioLowerVolume", cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), held)
  hl.bind("XF86AudioMute", cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), locked)
  hl.bind("XF86AudioMicMute", cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), locked)
  local brightness = "~/.config/hypr/actions brightness "
  hl.bind("XF86MonBrightnessUp", cmd(brightness .. "+5%"), held)
  hl.bind("XF86MonBrightnessDown", cmd(brightness .. "5%-"), held)
  hl.bind("ALT + XF86MonBrightnessUp", cmd(brightness .. "--unfocused +5%"), held)
  hl.bind("ALT + XF86MonBrightnessDown", cmd(brightness .. "--unfocused 5%-"), held)
  hl.bind("SHIFT + XF86MonBrightnessUp", cmd("brightnessctl -d '*kbd_backlight' set +1"), held)
  hl.bind("SHIFT + XF86MonBrightnessDown", cmd("brightnessctl -d '*kbd_backlight' set 1-"), held)
  hl.bind("XF86AudioPlay", cmd("playerctl play-pause"), locked)
  hl.bind("XF86AudioPause", cmd("playerctl play-pause"), locked)
  hl.bind("XF86AudioNext", cmd("playerctl next"), locked)
  hl.bind("XF86AudioPrev", cmd("playerctl previous"), locked)


  hl.bind("SUPER + CTRL + L", cmd("hyprlock"))
  hl.bind("SUPER + CTRL + ESCAPE", function() M.stop() end)
  hl.bind("XF86PowerOff", cmd(shell_quote(FOCUS_LOCK_BIN) .. " power"), locked)
  hl.bind("SUPER + ESCAPE", cmd(shell_quote(FOCUS_LOCK_BIN) .. " power"))
end)

---------------------------------------------------------------- events

local function guard(fn)
  return function(...)
    if not S or os.time() < powering_off_until then return end
    local ok, err = pcall(fn, ...)
    if not ok then notify("error: " .. tostring(err), "rgb(f7768e)") end
  end
end

local function deferred(fn)
  return function() later(guard(fn)) end
end

local handles = rawget(_G, "__focus_lock_handles")
if handles then
  for _, sub in ipairs(handles.subs) do pcall(function() sub:remove() end) end
  if handles.timer then pcall(function() handles.timer:set_enabled(false) end) end
end
handles = { subs = {} }
_G.__focus_lock_handles = handles

local function on(event, fn)
  table.insert(handles.subs, hl.on(event, guard(fn)))
end

on("window.open", function(w)
  if not w then return end
  if is_helper(w) then return end
  local index, slot = owner(w)
  if not index then
    park(w)
    return
  end
  if slot.relaunching then
    adopt(index, w, "relaunched " .. (w.class or "app"))
    return
  end
  later(guard(function()
    local current = hl.get_window(sel(w.address))
    if current then move_to_slot(current, slot) end
  end))
end)

on("window.active", deferred(guard_focus))
on("workspace.active", deferred(guard_focus))
on("workspace.special_active", deferred(hide_special))
on("window.move_to_workspace", deferred(sweep))
on("window.pin", deferred(sweep))

local function on_gone(w)
  if not w then return end
  for _, slot in ipairs(S.slots) do
    if slot.address == w.address then
      later(guard(check_slots), 50)
      return
    end
  end
end
on("window.close", on_gone)
on("window.destroy", on_gone)

on("keybinds.submap", function(name)
  if name ~= SUBMAP then later(guard(enforce_submap)) end
end)

-- Watchdog: catches anything an event missed and runs trial expiry, relaunch
-- backoff.
handles.timer = hl.timer(guard(function()
  if S.expires > 0 and os.time() >= S.expires then
    finish()
    return
  end
  enforce_submap()
  hide_special()
  check_slots()
  sweep()
  guard_focus()
end), { timeout = 1000, type = "repeat" })

---------------------------------------------------------------- boot

S = load_state()
_G.focus_lock = M
if S then later(guard(apply), 200) end

return M
