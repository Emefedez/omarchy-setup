# Windows Desktop Setup — Clean Session Handoff

Everything below reflects the live, verified state of `omarchy-setup` (branch `main`) and `D:\Work\alacritty` (branch `omarchy-tabs`).

## What Is Built & Running Live

- **Unified Native Win32 C Shell (`windows/omarchy-shell.c` → `\.config\omarchy-setup\omarchy-shell.exe`, `166 KB`):**
  - Replaced `Zebar` + 12 `msedgewebview2.exe` processes + 3 separate `.NET CLR` daemons (`topbar.exe`, `control.exe`, `expose.exe`) + `hotbar.ps1`.
  - **Measured RAM drop:** `898.32 MB` / `18 procs` (original) → `161.76 MB WS` / `83.47 MB Priv` (C#) → **`~66 MB WS` / `~14 MB Priv` / `4 procs`** (`glazewm`, `glazewm-watcher`, `AltSnap`, `omarchy-shell`).
  - **Zero `glazewm.exe` forks/sec** via persistent RFC 6455 WebSocket IPC (`ws://127.0.0.1:6123`, `TCP_NODELAY`).
  - **TopBar:** Win32 AppBar (`24px` logical / `36px` physical @ 150% DPI), numeric workspace sorting (`1, 2, ..., 10` → named → `scratch` as compact `◆` pill only when active), click-by-name `hitRect`, `TaskbarCreated` + `WM_DISPLAYCHANGE` + auto `wm-redraw` reconnect resilience.
  - **Extension System (`\.config\omarchy-setup\extensions\*.ext`):** async background worker thread, sleek compact pill left of clock (`cloudflare-warp.ext` shipped).
  - **On-Demand CPU / RAM Process Monitor:** click `CPU %` or `RAM` in TopBar for top-10 ranked popup with `×` kill buttons (protected system PIDs). Timer runs **only while open** (`0%` overhead when closed).
  - **Dual Exposé Modes:**
    - Full-screen multi-workspace responsive grid (`--toggle-expose` / `Win+Space` / `Win+Alt+Tab` / `Apps` button) — zero right-edge clipping at 150% DPI.
    - Compact right-side panel (auto-shows on Start Menu) with persistent **`All desktops`** (default OFF = current desktop) and **`Group`** (default ON, inline expandable groups) checkboxes stored in `HKCU\Software\OmarchyShell`.
  - **T480s Control (`--toggle-control` / `Win+Shift+O` / `☰` / `⚙`):** DPI-aware, 6 pages, native `PowerSetActiveScheme` (`SCHEME_MIN` on AC / `SCHEME_BALANCED` on battery), `TPFanCtrl2` `WM_COMMAND` + INI fallback controls, absorbed top-center hotbar dwell trigger.
  - **Instant Terminal Switcher (`--toggle-term` / `Win+Alt+Enter`):** `PowerShell (User/Admin)`, `WSL (User/Root)`, `CMD (User/Admin)`, `Windows Terminal`.
  - **Native <3 ms Hotkeys:** `--toggle-transparency`, `--toggle-taskbar`, `--open-control <0..5>`, `--launch-term <id>`.
- **Zero-CLR Shims (`windows/shim.c` → `control.exe`, `expose.exe`):** backward-compatible named-event signal shims.
- **Tabacritty (Alacritty fork, `D:\Work\alacritty`, branch `omarchy-tabs`):**
  - Renamed binary & default title to **Tabacritty** (`D:\Work\alacritty\target\release\tabacritty.exe`, `5.51 MB`).
  - Toolchain installed: Rust `1.100.1` (`stable-x86_64-pc-windows-msvc`) + VS 2022 Build Tools `17.14.47`.
  - Custom multi-res Tokyo Night `alacritty/windows/alacritty.ico` (`16–256 px`, `18.5 KB`) embedded.
  - **Native tabs + inline shell picker implemented:**
    - `alacritty/src/tabs.rs`: `ShellProfile` (`pwsh`, `ps5`, `wsl`, `wsl-root`, `cmd`, `pwsh*` admin, `cmd*` admin), `TabCommand`, `TabBarHit`, `ShellExecuteW(..., "runas", ...)` for admin shells.
    - `alacritty/src/window_context.rs`: `TabSession` vector with shared GL/`Display`/`Window`, per-tab PTY & search state, clean `Drop` shutdown, tab-bar hit-testing.
    - `alacritty/src/display/mod.rs`: Tokyo Night bottom tab bar (`1` reserved line, active highlight, `×` close, `+` new tab, `v` shell picker strip).
    - Default Windows bindings: `Ctrl+Shift+T` (new tab), `Ctrl+Shift+W` (close tab), `Ctrl+Shift+S` (toggle shell picker), `Ctrl+Tab` / `Ctrl+Shift+Tab` / `Ctrl+PgDn` / `Ctrl+PgUp` (cycle tabs), `Ctrl+Shift+1..9` (jump to tab).
  - Set as default in GlazeWM (`config.yaml` reloaded), `Tabacritty.lnk`, `wpkg.lnk`, and `omarchy-shell.c`.
- **`wpkg.ps1` (5-tier AUR-like helper + parallel interactive `wpkg ui`):** `1. winget` → `2. choco` → `3. scoop` → `4. github` (prefers `x86_64`/`x64`/`amd64`) → `5. wsl` (root/no-sudo safe + missing pacman db handling). `wpkg.lnk` launches `wpkg ui` in Tabacritty with a numbered selectable list.
- **TPFanCtrl2 v2.3.3:** installed/configured at `D:\Apps\TPFanCtrl2\` (`Active=2` Smart quiet-to-cool curve, `ManModeExit=78`, `Hotkeys=0`).
- **Cloudflare WARP `26.9.4083.0`:** installed at `C:\Program Files\Cloudflare\Cloudflare WARP\warp-cli.exe`.
- **Custom Icons & Start Menu Shortcuts:** `windows/icons/{control,expose,focus-lock,term}.ico` assigned to `T480s Control`, `Expose`, `Focus Lock`, `Terminal Switcher`, plus `GlazeWM`, `Alacritty`, and `R Commander Studio` (NoteComplete portable exe).
- **README Screenshots:** `windows/screenshots/{topbar,desktop,expose,control,term-switcher}.png`.

## What Needs Polish Next (Prioritized)

1. **Cloudflare `1.1.1.1` pill toggle (`windows/extensions/cloudflare-warp.ext`):**
   - `warp-cli connect` returned `Success` in direct test, then reported `Disconnected (Reason: Settings Changed)` right after. Check `warp-cli mode` (e.g. `warp` vs `doh`) and `warp-cli status` inside a short `cmd`/script helper so toggling reliably switches between `Connected` and `Disconnected`, and wait ~1–2s before re-polling so the dot updates cleanly.
   - Check pill padding on `1920x1080` @ 150% DPI if the user still finds the box slightly large.
2. **Alacritty fork (`D:\Work\alacritty`, branch `omarchy-tabs`) — implement native tabs + built-in shell switcher:**
   - Extract `TabSession` in `alacritty/src/window_context.rs` (`tabs: Vec<TabSession>`, `active_tab: usize`, shared `Display`/GL/`Window`).
   - Reserve `tab_bar_lines` and render `draw_tab_bar()` + click/close/new hit-testing in `alacritty/src/display/mod.rs`.
   - Enable existing `Action::CreateNewTab` / `SelectNextTab` / `SelectPreviousTab` / `SelectTab1..9` on Windows in `alacritty/src/input/mod.rs` and `alacritty/src/event.rs`.
   - Add inline shell picker (`pwsh`, `powershell`, `wsl`, `wsl -u root`, `cmd`, `ShellExecuteW(..., "runas", ...)` for Admin).
   - Point `config.yaml` and `Alacritty.lnk` at `D:\Work\alacritty\target\release\alacritty.exe` once tabs work.
3. **TPFanCtrl2 `TVicPort` driver (manual admin step):**
   - `tvicport.sys` is not bundled in `TPFC_2.3.3.zip`. Install TVicPort (or original TPFanControl driver), then run `D:\Apps\TPFanCtrl2\TPFanControl.exe` elevated (or `-i` as service).
   - Note UIPI: if `TPFanControl.exe` runs elevated and `omarchy-shell.exe` is standard user, `WM_COMMAND` messages need either an elevated helper task or matching integrity level.
4. **Workspace hotkeys & 3-finger horizontal swipe:**
   - `Win+1..0` is hard-reserved by Windows Explorer for pinned taskbar apps; `Alt+1..0` switches GlazeWM workspaces reliably. If pure `Win+1..0` is desired, check disabling Windows taskbar hotkey interception via Explorer policy / AHK / WH_KEYBOARD_LL.
   - `ThreeFingerSlideEnabled = 2` is already set in registry + `setup.ps1` (horizontal swipe → Switch desktops). Sign out/in once to apply; for GlazeWM workspace switching instead of Windows Virtual Desktops, map custom 3-finger swipe left/right to `Win+Shift+Tab` / `Win+Tab` in Windows Settings → Touchpad → Advanced gestures.
5. **Focus-on-hover reliability:**
   - GlazeWM's `focus_follows_cursor: true` can miss elevated/admin windows (UIPI) or yield briefly after closing popups. Test if a tiny delay or hover re-arm after popup hide improves consistency.
6. **NoteComplete / EuroOffice in WSL (`archlinux`):**
   - `archlinux` currently has WSLg ready (`DISPLAY=:0 WAYLAND=wayland-0`) but no `soffice`/`libreoffice`/`eurooffice`, `R`/`Rscript`, `tmux`, or `which` installed yet. Ask user which EuroOffice package/repo they want installed.
7. **Repo housekeeping:**
   - Add `windows/*.exe` to `.gitignore` if you want to keep compiled binaries untracked (`control.exe`, `expose.exe`, `omarchy-shell.exe`).
   - Update `windows/setup.ps1` to copy `windows/icons/*.ico`, `windows/extensions/*.ext`, and build/deploy `omarchy-shell.exe` cleanly on fresh machines.
   - Update the prose body of `windows/README.md` to reflect `omarchy-shell.exe` replacing Zebar / PowerShell daemons.
