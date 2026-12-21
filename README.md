# Personal Device Setup (`omarchy-setup`)

Reproducible setup scripts and dotfiles for **Windows 10/11 LTSC**, **Fedora**, and **Arch / Omarchy** (ThinkPad T480s & Apple Silicon / Asahi).

## Repository layout

```text
.
├── setup.sh              # Arch / Omarchy / Fedora interactive setup entrypoint
├── bootstrap.sh          # Fresh-machine bootstrapper
├── capture.sh            # Capture live system state back into git (scrubs secrets)
├── manifests/            # Package, extension, theme, and app lists
│   ├── apps.txt
│   ├── chromium-extensions.txt
│   ├── community-plugins.txt
│   ├── omarchy-look.conf
│   ├── omarchy-webapps-kept.txt
│   ├── r-packages.txt
│   ├── vscode-custom-extensions.txt
│   └── vscode-extensions.txt
├── windows/              # Windows LTSC: native Win32 C shell, GlazeWM, wpkg, panels
├── fedora/               # Fedora x86-64: standalone Hyprland, Waybar, dual-boot docs
├── modules/              # Arch / Omarchy modular setup steps
├── devices/              # Per-hardware overrides (ThinkPad T480s, MacBook Pro 14" M1 Max)
├── home/                 # Tracked dotfiles (~/.config, ~/.local/bin, etc.)
├── apps/                 # Custom desktop entries & icons
├── lib/                  # Shared shell/Python helpers
├── packages/             # Package lists by distro/source
├── patches/              # Local patches
├── system/               # System rules (e.g. udev)
└── docs/                 # Screenshots and ANSI renderer
```

## Choose your platform

### 1. Windows 10/11 LTSC — GlazeWM + Native C Shell + WSLg + `wpkg`
See **[windows/README.md](windows/README.md)** for full details and screenshots.

- **Companion tools repo:** standalone Windows C shell, extensions, icons, and helpers are also extracted to **`D:\Work\omalike-tools`** (`omalike-tools` — T480s Edition) so this repo stays focused on setup scripts, dotfiles, and manifests.
- **Native Win32 C shell (`omarchy-shell.exe`):** lightweight top bar, extension pills, on-demand CPU/RAM monitor, Exposé, G-Helper-style T480s Control, and instant Terminal Switcher.
- **`wpkg`:** 5-tier package manager (`winget → choco → scoop → github → WSL`) with a parallel, numbered interactive searcher (`wpkg ui`).
- **Tabacritty:** custom Alacritty fork with native tabs and a numbered inline shell picker.

```powershell
.\windows\gui.ps1          # Dark WinForms GUI installer
# or
.\windows\setup.ps1 guided # CLI guided walkthrough
```

### 2. Fedora (ThinkPad T480s, x86-64)
See **[fedora/README.md](fedora/README.md)** for dual-boot, shared storage, Hyprland, Waybar, Podman, and hardware notes.

```bash
sudo dnf install git gh
gh auth login --git-protocol https --web
gh repo clone Emefedez/omarchy-setup ~/Work/omarchy-setup
cd ~/Work/omarchy-setup
./setup.sh guided
```

### 3. Arch Linux / Omarchy (x86-64 & Apple Silicon / Asahi)
Run the menu-driven setup directly on a fresh Arch or Omarchy installation:

```bash
sudo pacman -S --needed git github-cli
gh auth login
gh repo clone Emefedez/omarchy-setup ~/Work/omarchy-setup
~/Work/omarchy-setup/setup.sh
```

Non-interactive flags: `setup.sh --yes`, `setup.sh dotfiles plugins`, `--skip <name>`, `--list`, `--dry-run`, `--check`, `--undo`.

| Group | Components |
|---|---|
| Base | `reset` (opt-in), `omarchy`, `credentials`, `packages`, `check` |
| Desktop | `webapps`, `preinstalls` (opt-in), `dotfiles`, `hotkeys`, `keyboard`, `device`, `plugins`, `community-plugins`, `browser-extensions`, `shell-layout` |
| Tools | `vscode`, `vm-manager`, `aur-resolver`, `lmdeck`, `apps`, `dev-repos` |
| Hardware | `fan-control`, `thinkpad`, `boot` |
| Asahi / ARM | `arm64`, `muvm`, `aurora` |

## Keeping it up to date

```bash
./capture.sh --commit
```

Copies live configs back into git (read-only on the system, scrubbing secrets) and commits them. Machine-specific paths are rewritten at install time.

## Secrets

Secrets are **never** stored in this repository. Private credentials live separately in a private `omarchy-secrets` repo (applied by `modules/05-credentials.sh`), and `.bashrc` sources `~/.bashrc.local` (`0600`).

> **Note:** Check `docs/screenshots/` for TUI previews (`1-menu.png` through `7-review.png`).
