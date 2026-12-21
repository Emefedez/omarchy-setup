<!-- lmdeck:auto 14 tools abcf8c55125f4568 -->
# hypruse

Call with call_tool(name, arguments). Names below are the full tool names.

## binds

- mcp__hypruse__binds(): The user's own Hyprland keybinds: combo, action, arg, and a description when the config provides one

## click

- mcp__hypruse__click_ui(allow_auth?: boolean, button?: string, double?: boolean, index?: integer, mark?: integer, name?: string, then?: string, window?: string): Click a control by its accessible NAME, or by a `mark` number from the last `marks` capture, in ONE call: the exact coordinate comes from th…

## desktop

- mcp__hypruse__desktop(): Semantic desktop snapshot: monitors, workspaces, windows (address, class, title, `at` + `size` in global coords), active window, cursor, and…

## hypr

- mcp__hypruse__hypr(action: string, target?: string, then?: string, workspace?: string): Window/workspace ops over IPC (instant, no vision). action='workspace' (workspace: number/name/'special:name') | 'focus_window' (target: add…

## keyboard

- mcp__hypruse__keyboard(action: string, allow_auth?: boolean, keys?: string, text?: string, then?: string, window?: string): Keyboard to the focused app

## launch

- mcp__hypruse__launch(command: string, wait_s?: number, workspace?: string): Open an app: run `command` via Hyprland exec

## marks

- mcp__hypruse__marks(name?: string, window?: string): Set-of-Marks capture: a screenshot of the window WITH its accessible controls drawn as numbered red marks, plus a JSON legend mapping each n…

## pointer

- mcp__hypruse__pointer(action: string, allow_auth?: boolean, button?: string, double?: boolean, scroll_dx?: number, scroll_dy?: number, then?: string, to_x?: any, to_y?: any, x?: any, y?: any): Mouse in global coordinates

## screenshot

- mcp__hypruse__screenshot(lossless?: boolean, region?: string, scale?: number, stable?: boolean, window?: string): Capture the focused monitor, a window (`window`: "active" or an address from desktop, cheapest for reading one app), or a `region` "x,y,WxH"

## sequence

- mcp__hypruse__sequence(steps: array, stop_on_change?: boolean, then?: string): Run an ordered list of actions in ONE call, so a click/type/enter micro-sequence costs one round-trip instead of several

## ui

- mcp__hypruse__ui(actionable?: boolean, name?: string, window?: string): Read a window's accessibility tree (AT-SPI) and return its elements with GLOBAL click points, so you can target a control by NAME with no sc…

## use

- mcp__hypruse__use_bind(combo: string, then?: string): Run one of the user's own Hyprland keybinds by its combo (from the `binds` tool), e.g

## wait

- mcp__hypruse__wait_for(event: string, match?: string, timeout_s?: number): Block until a desktop event happens (real compositor events, not polling)

## zoom

- mcp__hypruse__zoom(lossless?: boolean, size?: string, stable?: boolean, window?: string, x: number, y: number): Native-resolution re-capture around a point: the precision step of the coarse-to-fine loop
