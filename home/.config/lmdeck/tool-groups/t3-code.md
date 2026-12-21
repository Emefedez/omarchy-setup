<!-- lmdeck:auto 21 tools 2da9ef3a954d4f1b -->
# t3-code

Call with call_tool(name, arguments). Names below are the full tool names.

## device

- mcp__t3-code__device_close(deviceId?: any, hostId?: any, shutdown?: any): Remove a device from this thread's Device panel
- mcp__t3-code__device_list(hostId?: any): List iOS Simulators and Android Emulators on this environment's device hosts, which platforms each host can run, and which devices are alrea…
- mcp__t3-code__device_open(deviceId?: any, hostId?: any, platform?: any): Open a simulator or emulator for this thread: boots it if needed, starts its live stream, and shows it in the user's Device panel so they ca…
- mcp__t3-code__device_screenshot(deviceId?: any, hostId?: any): Capture the current screen of an open device as a PNG image

## link

- mcp__t3-code__link_pull_request(host?: any, number?: any, repository?: any, url?: any): Register every pull request you open for this thread, including each layer of a stack, right after creating it

## list

- mcp__t3-code__list_thread_pull_requests(): List the pull requests linked to this thread with their last known host state, and how they chain into stacks (bottom to top)

## preview

- mcp__t3-code__preview_click(locator?: any, selector?: any, tabId?: any, timeoutMs?: any, x?: any, y?: any): Click exactly one target in the tab selected by tabId, or this agent session's current tab when omitted
- mcp__t3-code__preview_evaluate(awaitPromise?: any, expression: string, returnByValue?: any, tabId?: any): Evaluate JavaScript in the tab selected by tabId, or this agent session's current tab when omitted
- mcp__t3-code__preview_navigate(readiness?: any, tabId?: any, target?: any, timeoutMs?: any, url?: any): Navigate a collaborative browser tab
- mcp__t3-code__preview_open(open?: any, reuseExistingTab?: any, show?: any, tabId?: any, url?: any): Initialize a collaborative browser tab and open its thread-bound inline preview by default
- mcp__t3-code__preview_press(key: string, modifiers?: any, tabId?: any): Press one keyboard key in the tab selected by tabId, or this agent session's current tab when omitted
- mcp__t3-code__preview_recording_start(tabId?: any): Start recording the collaborative browser tab selected by tabId, or this agent session's current tab when omitted.
- mcp__t3-code__preview_recording_stop(tabId?: any): Stop recording the collaborative browser tab selected by tabId, or this agent session's current tab when omitted, and transfer the compresse…
- mcp__t3-code__preview_resize(height?: any, mode: string, orientation?: any, preset?: any, tabId?: any, timeoutMs?: any, width?: any): Resize a collaborative browser tab, optionally selected by tabId
- mcp__t3-code__preview_scroll(deltaX?: any, deltaY?: any, locator?: any, selector?: any, tabId?: any): Scroll the tab selected by tabId, or this agent session's current tab when omitted
- mcp__t3-code__preview_set_appearance(colorScheme: string, tabId?: any): Emulate prefers-color-scheme in a collaborative browser tab, optionally selected by tabId
- mcp__t3-code__preview_snapshot(includeImage?: any, save?: any, tabId?: any): Inspect a page before interacting
- mcp__t3-code__preview_status(tabId?: any): Report whether a collaborative browser tab is automation-capable, including its URL, title, visibility, loading state, viewport mode, and me…
- mcp__t3-code__preview_type(clear?: any, locator?: any, selector?: any, tabId?: any, text: string, timeoutMs?: any): Insert literal text into one input in the tab selected by tabId, or this agent session's current tab when omitted
- mcp__t3-code__preview_wait_for(locator?: any, selector?: any, tabId?: any, text?: any, timeoutMs?: any, urlIncludes?: any): Wait in the tab selected by tabId, or this agent session's current tab when omitted, until all supplied locator, selector, text, and URL con…

## unlink

- mcp__t3-code__unlink_pull_request(host?: any, number?: any, repository?: any, url?: any): Remove a pull request link from this thread, for example after closing a pull request you opened by mistake
