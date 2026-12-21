# Windows LTSC · GlazeWM + Native C Shell + WSLg + `wpkg`

## Screenshots

### Top Bar (`omarchy-shell.exe`, native Win32 C)
![Top Bar](screenshots/topbar.png)

### Desktop (GlazeWM tiling + native Top Bar)
![Desktop](screenshots/desktop.png)

### Full-Screen Multi-Workspace Exposé (`Win+Space` / `Win+Alt+Tab`)
![Exposé](screenshots/expose.png)

### T480s Control (`Win+Shift+O` / `☰` / `⚙`)
![T480s Control](screenshots/control.png)

### Terminal Switcher (`Win+Alt+Enter`)
![Terminal Switcher](screenshots/term-switcher.png)

Omarchy-inspired setup for an **already-installed Windows 10/11 LTSC** machine. Every step checks what is already installed first so it does not overwrite customized configs or reinstall existing tools (pass `-Force` to override).

## Core Stack

- **Unified Native Win32 C Shell (`windows/omarchy-shell.c` → `~/.config/omarchy-setup/omarchy-shell.exe`):**
  - Replaced Zebar + WebView2 + separate `.NET CLR` daemons (`topbar.exe`, `control.exe`, `expose.exe`) + `hotbar.ps1`.
  - Direct RFC 6455 WebSocket IPC with **GlazeWM** (`ws://127.0.0.1:6123`).
  - **TopBar:** AppBar with numeric workspaces, active window title, extension pills (`~/.config/omarchy-setup/extensions/*.ext`), on-demand top-10 CPU/RAM process popup, clock, and clickable battery/power widget.
  - **Exposé:** full-screen multi-workspace grid + compact right-side panel with persistent `All desktops` and `Group` toggles.
  - **T480s Control:** G-Helper-inspired numbered group tabs covering Power (`PowerSetActiveScheme`), Fans (`TPFanCtrl2`), Display, Apps/Terminals, System, and persisted Tools toggles.
  - **Instant Terminal Switcher (`Win+Alt+Enter`):** `PowerShell (User/Admin)`, `WSL (User/Root)`, `CMD (User/Admin)`, `Windows Terminal`.
- **GlazeWM** tiling WM styled with **Tokyo Night** (`manifests/omarchy-look.conf`), **JetBrainsMono Nerd Font**, and compact gaps.
- **`wpkg` (`windows/wpkg.ps1`):** 5-tier package manager (`winget → choco → scoop → github → WSL`) with a parallel, numbered interactive searcher (`wpkg ui`).
- **Tabacritty:** custom Alacritty fork with native tabs and a numbered inline shell picker (`Ctrl+Shift+T` new tab, `Ctrl+Shift+W` close, `Ctrl+Shift+S` shell picker `1`–`7`, `Ctrl+Tab`/`Ctrl+Shift+Tab` cycle, `Ctrl+Shift+1..9` jump).
- **WSL2 + WSLg:** ensures `guiApplications=true` in `~/.wslconfig`, runs `wsl --update`, and installs missing Wayland/GTK/X11/font runtime libs.
- **Helper scripts (`windows/`):** `actions.ps1`, `expose.ps1`, `focus-lock.ps1`, `monitor-panel.ps1`, `power-panel.ps1`, `taskbar-toggle.ps1`, `thinkpad-panel.ps1`, `transparency.ps1`.

## Quick start

```powershell
git clone https://github.com/Emefedez/omarchy-setup "$HOME\Work\omarchy-setup"
cd "$HOME\Work\omarchy-setup"
.\windows\gui.ps1          # Dark WinForms GUI installer
# or CLI guided walkthrough:
.\windows\setup.ps1 guided
```

Individual components (`-DryRun`, `-Force`, `-NoElevate`):

| Component | What it does |
|---|---|
| `gui` | Dark WinForms control panel |
| `guided` | Interactive walkthrough (base → WSLg → second disk → desktop → apps & AI CLIs → check) |
| `initial` | Runs `base` and `desktop` |
| `pkg` | Bootstraps `winget` if missing on LTSC and installs `wpkg` |
| `base` | Installs `pkg` plus core CLI tools (`git`, `gh`, `neovim`, `ripgrep`, `bat`, `jq`, `btop`, `7zip`, `starship`) |
| `wsl` | Enables/updates WSL2 + WSLg and checks Linux GUI deps |
| `disk` | Safely mounts or formats a second unused disk (explicit confirmation required) |
| `taskbar` | Configures minimal auto-hide taskbar, dark mode, clean Explorer, Tokyo Night background |
| `gestures` | Configures Precision Touchpad gestures |
| `desktop` | Installs GlazeWM, deploys shell helpers, configs, taskbar & gestures |
| `apps` | Installs apps from `packages.tsv` via `wpkg` |
| `agents` | Installs Node.js LTS and AI CLIs (skipping already installed) |
| `check` | Verifies tools, deployed files, `OMARCHY_DATA_DRIVE`, and WSLg readiness |
| `undo` | Restores normal taskbar, removes startup shortcut, and restores newest `.bak.*` backups |
| `update` | Fast-forwards a clean checkout (`git pull --ff-only`) |

## Using `wpkg`

```powershell
wpkg ui                            # Parallel interactive searcher + numbered installer
wpkg install neovim nmap tcpdump   # winget -> choco -> scoop -> github -> WSL fallback
wpkg search ripgrep                # Searches all available tiers
wpkg which wireshark               # Shows whether <pkg> resolves to winget or WSL
wpkg update                        # Upgrades winget and WSL packages
```

Inside WSL, the companion script lives at `~/.local/bin/wpkg` (`wpkg.sh`). Package overrides are in [`packages.tsv`](packages.tsv).

## Keybindings (GlazeWM)

| Action | Binding |
|---|---|
| Terminal (Tabacritty) | `Win+Enter` / `Alt+Enter` |
| WSL Terminal | `Win+Shift+Enter` / `Alt+Shift+Enter` |
| Terminal Switcher | `Win+Alt+Enter` |
| T480s Control | `Win+Shift+O` / `Alt+Ctrl+O` |
| Exposé | `Win+Space` / `Win+Alt+Tab` |
| Close window | `Alt+Q` / `Alt+W` |
| Focus window | `Alt` + Arrows or `H/J/K/L` |
| Move window | `Alt+Shift` + Arrows or `H/J/K/L` |
| Workspaces 1–10 | `Alt+1..9,0` |
| Move to workspace 1–10 | `Alt+Shift+1..9,0` |
| Toggle transparency | `Alt+Backspace` |
| Toggle Windows taskbar | `Win+B` / `Alt+Shift+Space` |
| Focus Lock / Exit | `Alt+Ctrl+9` / `Alt+Ctrl+Esc` |
| Power / Lock | `Alt+Esc` / `Alt+Ctrl+L` |
| Display / ThinkPad panel | `Alt+Ctrl+4` / `Alt+Ctrl+F` |
| Reload / Exit WM | `Alt+Shift+R` / `Alt+Shift+E` |

See [HANDOFF.md](HANDOFF.md) for current build state and polish items.
