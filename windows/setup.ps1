<#
.SYNOPSIS
    omarchy-setup for an already-installed Windows 10/11 LTSC machine.
.DESCRIPTION
    Checks what is already installed so it does not overwrite existing configs
    or reinstall tools (pass -Force to replace deployed configs/shortcuts).

    Sets up:
      - `wpkg`: winget-first package manager with automatic WSL fallback
      - `wsl`: WSL2 + WSLg graphical interface (`guiApplications=true`)
      - `disk`: guided setup for the second big unused disk (non-destructive unless confirmed)
      - `desktop`: GlazeWM (Hyprland-inspired shortcuts + focus-lock mode), Zebar,
                   Flow Launcher, plus ported `focus-lock.ps1` & `actions.ps1`
      - `apps` / `agents`: optional app bundle & AI CLIs
.EXAMPLE
    .\windows\setup.ps1 guided
    .\windows\setup.ps1 disk
    .\windows\setup.ps1 wsl
    .\windows\setup.ps1 desktop
    .\windows\setup.ps1 check
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [string]$Component = '--list',

    [string]$WslDistro = 'Ubuntu',

    [switch]$DryRun,
    [switch]$Force,
    [switch]$NoElevate
)

$ErrorActionPreference = 'Stop'

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$LocalBin = Join-Path $env:USERPROFILE '.local\bin'
$ConfigRoot = Join-Path $env:USERPROFILE '.config\omarchy-setup'
$Usage = 'Choose one component: gui guided initial pkg base wsl disk taskbar gestures desktop apps agents undo update check --list'

function Write-Step {
    param([string]$Message)
    Write-Host "==> $Message" -ForegroundColor Cyan
}

function Write-Skip {
    param([string]$Message)
    Write-Host "[skip] $Message" -ForegroundColor DarkGray
}

function Test-IsAdmin {
    return ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator
    )
}

function Request-AdminElevation {
    param([string]$Reason)
    if ($DryRun -or $NoElevate -or (Test-IsAdmin)) { return }
    Write-Step "Requesting Administrator privileges ($Reason)..."
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", $Component)
    if ($WslDistro) { $argList += @('-WslDistro', "`"$WslDistro`"") }
    if ($Force) { $argList += '-Force' }
    $proc = Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argList -PassThru -Wait
    exit $proc.ExitCode
}

function Set-RegDword {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][int]$Value
    )
    if (Test-Path $Path) {
        $cur = (Get-ItemProperty -Path $Path -Name $Name -ErrorAction SilentlyContinue).$Name
        if ($cur -eq $Value) { return $false }
    }
    if ($DryRun) {
        Write-Host "[dry-run] Set $Path\$Name = $Value"
        return $false
    }
    try {
        if (-not (Test-Path $Path)) {
            New-Item -Path $Path -Force | Out-Null
        }
        New-ItemProperty -Path $Path -Name $Name -PropertyType DWord -Value $Value -Force | Out-Null
        return $true
    } catch [System.UnauthorizedAccessException] {
        Write-Warning "Skipping protected registry value: $Path\$Name"
        return $false
    }
}

function Ensure-UserPath {
    param([string]$Dir)
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    if (-not $userPath) { $userPath = '' }
    $parts = $userPath -split ';' | Where-Object { $_ }
    if ($parts -notcontains $Dir) {
        if ($DryRun) {
            Write-Host "[dry-run] Add to User PATH: $Dir"
            return
        }
        $newPath = ($parts + $Dir) -join ';'
        [Environment]::SetEnvironmentVariable('Path', $newPath, 'User')
        $env:Path = "$Dir;$env:Path"
        Write-Host "Added $Dir to User PATH." -ForegroundColor Green
    } else {
        Write-Skip "Already in User PATH: $Dir"
    }
}

function Deploy-File {
    param(
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$Destination,
        [switch]$PreserveExisting
    )
    if (-not (Test-Path $Source)) {
        throw "Source file missing: $Source"
    }
    if (Test-Path $Destination) {
        $srcHash = (Get-FileHash -Path $Source -Algorithm SHA256).Hash
        $dstHash = (Get-FileHash -Path $Destination -Algorithm SHA256).Hash
        if ($srcHash -eq $dstHash) {
            Write-Skip "Already up to date: $Destination"
            return
        }
        if ($PreserveExisting -and -not $Force) {
            Write-Skip "Keeping existing customized file: $Destination (pass -Force to replace)"
            return
        }
        if ($DryRun) {
            Write-Host "[dry-run] Backup and update $Destination"
            return
        }
        $backup = "$Destination.bak.$([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds())"
        Move-Item -Force -Path $Destination -Destination $backup
        Write-Host "Backed up existing file to $backup" -ForegroundColor DarkGray
    } elseif ($DryRun) {
        Write-Host "[dry-run] Deploy $Source -> $Destination"
        return
    }
    $destDir = Split-Path -Parent $Destination
    if (-not (Test-Path $destDir)) {
        New-Item -ItemType Directory -Force -Path $destDir | Out-Null
    }
    Copy-Item -Force -Path $Source -Destination $Destination
}

function Ensure-Winget {
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        Write-Skip 'winget is already installed.'
        return
    }
    Write-Step 'winget not found (common on Windows LTSC). Attempting bootstrap via Microsoft.WinGet.Client...'
    if ($DryRun) {
        Write-Host '[dry-run] Install-PackageProvider NuGet; Install-Module Microsoft.WinGet.Client; Repair-WinGetPackageManager -Force -Latest'
        return
    }
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force -Scope CurrentUser | Out-Null
        Install-Module -Name Microsoft.WinGet.Client -Force -Scope CurrentUser -AllowClobber | Out-Null
        Repair-WinGetPackageManager -Force -Latest | Out-Null
    } catch {
        Write-Warning "Automatic winget bootstrap failed: $_"
        Write-Warning 'Install App Installer (Microsoft.DesktopAppInstaller) from https://github.com/microsoft/winget-cli/releases and re-run.'
        throw
    }
}

function Invoke-Wpkg {
    param([string[]]$WpkgArgs)
    $wpkg = Join-Path $LocalBin 'wpkg.ps1'
    if (-not (Test-Path $wpkg)) { $wpkg = Join-Path $ScriptDir 'wpkg.ps1' }
    if ($DryRun) { $WpkgArgs = @('--dry-run') + $WpkgArgs }
    if ($Force) { $WpkgArgs = @('--force') + $WpkgArgs }
    & $wpkg @WpkgArgs
    if ($LASTEXITCODE -ne 0) {
        throw "wpkg $($WpkgArgs -join ' ') failed with exit code $LASTEXITCODE"
    }
}

function Install-PkgComponent {
    Write-Step 'Installing wpkg (winget with WSL fallback)'
    Ensure-Winget
    Deploy-File (Join-Path $ScriptDir 'wpkg.ps1') (Join-Path $LocalBin 'wpkg.ps1')
    Deploy-File (Join-Path $ScriptDir 'wpkg.cmd') (Join-Path $LocalBin 'wpkg.cmd')
    Deploy-File (Join-Path $ScriptDir 'packages.tsv') (Join-Path $LocalBin 'packages.tsv')
    Deploy-File (Join-Path $ScriptDir 'packages.tsv') (Join-Path $ConfigRoot 'packages.tsv')
    Ensure-UserPath $LocalBin

    if (Get-Command wsl -ErrorAction SilentlyContinue) {
        if ($DryRun) {
            Write-Host '[dry-run] Deploy wpkg.sh and packages.tsv into WSL ~/.local/bin/'
        } else {
            $winDir = $ScriptDir -replace '\\', '/'
            $drive = $winDir.Substring(0, 1).ToLowerInvariant()
            $wslDir = "/mnt/$drive" + $winDir.Substring(2)
            $installCmd = "mkdir -p ~/.local/bin ~/.config/omarchy-setup && cp '$wslDir/wpkg.sh' ~/.local/bin/wpkg && chmod +x ~/.local/bin/wpkg && cp '$wslDir/packages.tsv' ~/.config/omarchy-setup/packages.tsv"
            $prevEap = $ErrorActionPreference
            $ErrorActionPreference = 'Continue'
            try {
                & wsl -- sh -lc $installCmd 2>$null
            } finally {
                $ErrorActionPreference = $prevEap
            }
            if ($LASTEXITCODE -eq 0) {
                Write-Host 'Installed wpkg bash shim inside WSL (~/.local/bin/wpkg).' -ForegroundColor Green
            } else {
                Write-Host 'Skipping WSL wpkg shim (no default distro initialized yet). Re-run ".\windows\setup.ps1 pkg" after WSL setup.' -ForegroundColor Yellow
            }
        }
    }
}

function Install-BaseComponent {
    Write-Step 'Installing base CLI tools via wpkg (skipping already-installed)'
    Install-PkgComponent
    $basePkgs = @('git', 'gh', 'neovim', 'ripgrep', 'bat', 'jq', 'btop', '7zip', 'terminal', 'starship')
    Invoke-Wpkg (@('install') + $basePkgs)
}

function Ensure-WslGuiConfig {
    $wslCfg = Join-Path $env:USERPROFILE '.wslconfig'
    if (Test-Path $wslCfg) {
        $content = Get-Content -Raw -Path $wslCfg
        if ($content -match '(?im)^\s*guiApplications\s*=\s*true\s*$') {
            Write-Skip "WSLg guiApplications=true already set in $wslCfg"
            return
        }
        if ($DryRun) {
            Write-Host "[dry-run] Ensure guiApplications=true in $wslCfg"
            return
        }
        $backup = "$wslCfg.bak.$([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds())"
        Copy-Item -Force -Path $wslCfg -Destination $backup
        if ($content -match '(?im)^\s*\[wsl2\]\s*$') {
            $updated = $content -replace '(?im)^(\s*\[wsl2\]\s*)$', "`$1`r`nguiApplications=true"
        } else {
            $updated = "[wsl2]`r`nguiApplications=true`r`n`r`n" + $content
        }
        Set-Content -Path $wslCfg -Value $updated -Encoding UTF8
        Write-Host "Added guiApplications=true to $wslCfg (backup: $backup)" -ForegroundColor Green
    } else {
        if ($DryRun) {
            Write-Host "[dry-run] Write $wslCfg with guiApplications=true"
            return
        }
        @"
[wsl2]
# WSLg graphical Linux apps enabled
guiApplications=true
networkingMode=mirrored
dnsTunneling=true
"@ | Set-Content -Path $wslCfg -Encoding UTF8
        Write-Host "Wrote $wslCfg with WSLg GUI enabled." -ForegroundColor Green
    }
}

function Test-WslGuiReady {
    if (-not (Get-Command wsl -ErrorAction SilentlyContinue)) { return $false }
    $probe = 'test -d /mnt/wslg && echo "WSLG=ok" || echo "WSLG=missing"; echo "DISPLAY=${DISPLAY:-none}"; echo "WAYLAND=${WAYLAND_DISPLAY:-none}"'
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = & wsl -- sh -lc $probe 2>$null
    } finally {
        $ErrorActionPreference = $prevEap
    }
    if ($LASTEXITCODE -ne 0) { return $false }
    foreach ($line in $out) { Write-Host "  $line" }
    return (($out -join "`n") -match 'WSLG=ok')
}

function Install-WslComponent {
    Write-Step "Setting up WSL2 + WSLg graphical interface (default distro: $WslDistro)"
    Ensure-WslGuiConfig

    if ($DryRun) {
        Write-Host "[dry-run] wsl --update; ensure distro $WslDistro; verify /mnt/wslg & GUI libs"
        return
    }

    if (-not (Test-CommandAvailable 'wsl')) {
        if (-not (Test-IsAdmin)) {
            Write-Warning 'Enabling WSL2 requires elevated PowerShell (Run as Administrator).'
            Write-Warning "Run: wsl --install -d $WslDistro"
            return
        }
        & wsl --install -d $WslDistro
        Write-Host 'Reboot if prompted, complete Linux user setup, then re-run ".\windows\setup.ps1 wsl".' -ForegroundColor Yellow
        return
    }

    $distros = @((& wsl --list --quiet 2>$null) -replace "`0", '' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    if ($distros.Count -eq 0) {
        if (-not (Test-IsAdmin)) {
            Write-Warning "No WSL distro installed yet. Run from Admin PowerShell: wsl --install -d $WslDistro"
            return
        }
        & wsl --install -d $WslDistro
        Write-Host 'Complete Linux user setup, then re-run ".\windows\setup.ps1 wsl" to verify WSLg.' -ForegroundColor Yellow
        return
    }
    Write-Skip "Existing WSL distros: $($distros -join ', ')"

    Write-Host 'Updating WSL / WSLg runtime...' -ForegroundColor Cyan
    & wsl --update 2>$null | Out-Null

    Write-Host 'Checking WSLg graphical environment...' -ForegroundColor Cyan
    if (-not (Test-WslGuiReady)) {
        Write-Warning 'WSLg socket (/mnt/wslg) not detected yet. Try: wsl --shutdown, then re-run ".\windows\setup.ps1 wsl".'
    } else {
        Write-Host 'WSLg is ready! Linux GUI apps (e.g., x11-apps, gtk, qt, wayland) can launch directly.' -ForegroundColor Green
    }

    # Ensure basic GUI runtime libraries inside WSL without clobbering existing packages
    $guiPrep = '
if command -v apt-get >/dev/null 2>&1; then
  missing=""
  for p in libwayland-client0 libgtk-3-0 x11-apps dbus-x11 fonts-dejavu-core; do
    dpkg-query -W -f="${Status}" "$p" 2>/dev/null | grep -q "install ok installed" || missing="$missing $p"
  done
  [ -z "$missing" ] && echo "GUI deps already installed" || (sudo apt-get update && sudo apt-get install -y $missing)
elif command -v dnf >/dev/null 2>&1; then
  sudo dnf install -y --skip-unavailable wayland-client gtk3 xorg-x11-apps dbus-x11 dejavu-sans-fonts
elif command -v pacman >/dev/null 2>&1; then
  sudo pacman -S --needed wayland gtk3 xorg-xclock dbus ttf-dejavu
fi'
    & wsl -- sh -lc ($guiPrep -replace "`r", '')
}

function Test-CommandAvailable {
    param([string]$Name)
    return [bool](Get-Command $Name -ErrorAction SilentlyContinue)
}

function Setup-SecondDisk {
    Write-Step 'Inspecting disks for a second big unused drive'
    $disks = @(Get-Disk | Sort-Object Number)
    if ($disks.Count -lt 2) {
        Write-Warning 'Only one disk detected. Nothing to configure for a second disk.'
        return
    }
    $disks | Format-Table Number, FriendlyName, @{n='SizeGB';e={[math]::Round($_.Size / 1GB, 1)}}, PartitionStyle, OperationalStatus, IsBoot, IsSystem -AutoSize

    $candidates = @($disks | Where-Object { -not $_.IsBoot -and -not $_.IsSystem } | Sort-Object Size -Descending)
    if ($candidates.Count -eq 0) {
        Write-Warning 'No non-boot/non-system disk found.'
        return
    }
    $best = $candidates[0]
    $bestGB = [math]::Round($best.Size / 1GB, 1)
    Write-Host "Suggested second big disk: Disk $($best.Number) ($($best.FriendlyName), $bestGB GB, $($best.PartitionStyle))" -ForegroundColor Cyan

    $existingParts = @(Get-Partition -DiskNumber $best.Number -ErrorAction SilentlyContinue | Where-Object { $_.Type -ne 'Reserved' })
    if ($existingParts.Count -gt 0) {
        Write-Host "Existing partitions on Disk $($best.Number):" -ForegroundColor Yellow
        $existingParts | Format-Table PartitionNumber, DriveLetter, @{n='SizeGB';e={[math]::Round($_.Size / 1GB, 1)}}, Type -AutoSize
        $mounted = @($existingParts | Where-Object { $_.DriveLetter })
        if ($mounted.Count -gt 0) {
            $driveRoot = "$($mounted[0].DriveLetter):\"
            Write-Skip "Disk $($best.Number) is already mounted at $driveRoot."
            if (-not $DryRun) {
                foreach ($sub in @('Work', 'Downloads', 'WSL', 'VMs')) {
                    $p = Join-Path $driveRoot $sub
                    if (-not (Test-Path $p)) { New-Item -ItemType Directory -Force -Path $p | Out-Null }
                }
                [Environment]::SetEnvironmentVariable('OMARCHY_DATA_DRIVE', $driveRoot, 'User')
                Write-Host "Ensured Work/Downloads/WSL/VMs on $driveRoot and set OMARCHY_DATA_DRIVE." -ForegroundColor Green
            }
            return
        }
    }

    if ($DryRun) {
        Write-Host "[dry-run] Would prompt for FORMAT $($best.Number) or MOUNT $($best.Number) to initialize/assign a drive letter and create Work/Downloads/WSL/VMs."
        return
    }

    if (-not (Test-IsAdmin)) {
        Write-Warning 'Initializing/formatting or assigning a drive letter requires an elevated PowerShell (Run as Administrator).'
        return
    }

    Write-Host ''
    Write-Host "To assign a letter to an existing partition without erasing data, type: MOUNT $($best.Number)" -ForegroundColor Green
    Write-Host "To wipe and format Disk $($best.Number) ($bestGB GB) as NTFS labeled 'Data', type: FORMAT $($best.Number)" -ForegroundColor Yellow
    $confirm = Read-Host 'Action (or press Enter to skip)'
    if (-not $confirm) {
        Write-Skip 'Skipped second disk setup.'
        return
    }

    $letter = $null
    if ($confirm -match "^MOUNT\s+$($best.Number)$") {
        $part = Get-Partition -DiskNumber $best.Number | Where-Object { $_.Type -ne 'Reserved' } | Sort-Object Size -Descending | Select-Object -First 1
        if (-not $part) { throw "No usable partition found on Disk $($best.Number)." }
        $part | Add-PartitionAccessPath -AssignDriveLetter
        $part = Get-Partition -DiskNumber $best.Number -PartitionNumber $part.PartitionNumber
        $letter = "$($part.DriveLetter):\"
    } elseif ($confirm -match "^FORMAT\s+$($best.Number)$") {
        $diskObj = Get-Disk -Number $best.Number
        if ($diskObj.IsBoot -or $diskObj.IsSystem) {
            throw 'Refusing to format a boot or system disk!'
        }
        if ($diskObj.IsOffline) { Set-Disk -Number $best.Number -IsOffline $false }
        if ($diskObj.IsReadOnly) { Set-Disk -Number $best.Number -IsReadOnly $false }
        if ($diskObj.PartitionStyle -eq 'RAW') {
            Initialize-Disk -Number $best.Number -PartitionStyle GPT
        } else {
            Clear-Disk -Number $best.Number -RemoveData -Confirm:$false
            Initialize-Disk -Number $best.Number -PartitionStyle GPT
        }
        $part = New-Partition -DiskNumber $best.Number -UseMaximumSize -AssignDriveLetter
        Format-Volume -Partition $part -FileSystem NTFS -NewFileSystemLabel 'Data' -Confirm:$false | Out-Null
        $letter = "$($part.DriveLetter):\"
    } else {
        Write-Skip 'Confirmation did not match; leaving disks untouched.'
        return
    }

    foreach ($sub in @('Work', 'Downloads', 'WSL', 'VMs')) {
        New-Item -ItemType Directory -Force -Path (Join-Path $letter $sub) | Out-Null
    }
    [Environment]::SetEnvironmentVariable('OMARCHY_DATA_DRIVE', $letter, 'User')
    Write-Host "Ready! Second disk mounted at $letter with Work, Downloads, WSL and VMs folders." -ForegroundColor Green
    Write-Host "Tip: move an existing WSL distro to it with: wsl --manage <Distro> --move ${letter}WSL\<Distro>" -ForegroundColor Cyan
}

function Configure-TaskbarAndLook {
    Write-Step 'Configuring Tokyo Night theme, minimal auto-hide taskbar and clean Explorer (from dotfiles)'
    $changed = $false
    $changed = (Set-RegDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'AppsUseLightTheme' 0) -or $changed
    $changed = (Set-RegDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'SystemUsesLightTheme' 0) -or $changed
    $changed = (Set-RegDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'SearchboxTaskbarMode' 0) -or $changed
    $changed = (Set-RegDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowTaskViewButton' 0) -or $changed
    $changed = (Set-RegDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarDa' 0) -or $changed
    $changed = (Set-RegDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarMn' 0) -or $changed
    $changed = (Set-RegDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowCopilotButton' 0) -or $changed
    $changed = (Set-RegDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'HideFileExt' 0) -or $changed
    $changed = (Set-RegDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Hidden' 1) -or $changed
    $changed = (Set-RegDword 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'LaunchTo' 1) -or $changed

    # Auto-hide taskbar so Zebar serves as the clean top bar
    $stuckPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StuckRects3'
    if (Test-Path $stuckPath) {
        $settings = (Get-ItemProperty -Path $stuckPath -Name Settings -ErrorAction SilentlyContinue).Settings
        if ($settings -and $settings.Length -gt 8 -and $settings[8] -ne 3) {
            if ($DryRun) {
                Write-Host '[dry-run] Enable taskbar auto-hide (StuckRects3 Settings[8] = 3)'
            } else {
                $settings[8] = 3
                Set-ItemProperty -Path $stuckPath -Name Settings -Value $settings
                $changed = $true
            }
        }
    }

    # Matching Tokyo Night background (#1a1b26 -> RGB 26 27 38, from omarchy-look.conf)
    $colorsPath = 'HKCU:\Control Panel\Colors'
    if (Test-Path $colorsPath) {
        $curBg = (Get-ItemProperty -Path $colorsPath -Name Background -ErrorAction SilentlyContinue).Background
        if ($curBg -ne '26 27 38') {
            if ($DryRun) {
                Write-Host '[dry-run] Set desktop background color to Tokyo Night #1a1b26 (26 27 38)'
            } else {
                Set-ItemProperty -Path $colorsPath -Name Background -Value '26 27 38'
            }
        }
    }

    if ($changed -and -not $DryRun) {
        Write-Host 'Restarting Explorer to apply taskbar changes...' -ForegroundColor Cyan
        Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
        Start-Process explorer.exe
    } elseif (-not $DryRun) {
        Write-Skip 'Taskbar and dark theme already match.'
    }
}

function Configure-Gestures {
    Write-Step 'Configuring Precision Touchpad gestures (mirrors Hyprland tap-to-click & workspace swipe)'
    $ptp = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\PrecisionTouchPad'
    # Tap to click enabled; 3-finger horizontal swipe switches desktops/apps; 4-finger swipe switches desktops
    [void](Set-RegDword $ptp 'TapsEnabled' 1)
    [void](Set-RegDword $ptp 'TwoFingerTapEnabled' 1)
    [void](Set-RegDword $ptp 'ThreeFingerSlideEnabled' 2)
    [void](Set-RegDword $ptp 'FourFingerSlideEnabled' 2)
    [void](Set-RegDword $ptp 'ThreeFingerTapEnabled' 2)
    Write-Host 'Touchpad gestures configured (3-finger swipe: switch workspace/app, 4-finger swipe: switch desktop, tap-to-click on).' -ForegroundColor Green
}

function Install-DesktopComponent {
    Write-Step 'Installing GlazeWM, Zebar and Flow Launcher (skipping already-installed)'
    Install-PkgComponent
    Invoke-Wpkg @('install', 'glazewm', 'zebar', 'flow-launcher')

    Write-Step 'Deploying ported Hyprland/Omarchy utilities (omarchy-tray, focus-lock, actions, expose, hotbar, transparency, taskbar-toggle, docker, power, monitor, thinkpad)'
    foreach ($util in @('omarchy-tray.ps1', 'focus-lock.ps1', 'actions.ps1', 'expose.ps1', 'hotbar.ps1', 'transparency.ps1', 'taskbar-toggle.ps1', 'power-panel.ps1', 'monitor-panel.ps1', 'thinkpad-panel.ps1')) {
        Deploy-File (Join-Path $ScriptDir $util) (Join-Path $ConfigRoot $util)
    }

    Write-Step 'Deploying Omarchy-styled GlazeWM and Zebar configs'
    $glazeDest = Join-Path $env:USERPROFILE '.glzr\glazewm\config.yaml'
    Deploy-File (Join-Path $ScriptDir 'glazewm\config.yaml') $glazeDest -PreserveExisting

    $zebarDir = Join-Path $env:USERPROFILE '.glzr\zebar\omarchy-ltsc'
    Deploy-File (Join-Path $ScriptDir 'zebar\zpack.json') (Join-Path $zebarDir 'zpack.json') -PreserveExisting
    Deploy-File (Join-Path $ScriptDir 'zebar\index.html') (Join-Path $zebarDir 'index.html') -PreserveExisting
    Deploy-File (Join-Path $ScriptDir 'zebar\styles.css') (Join-Path $zebarDir 'styles.css') -PreserveExisting

    # Configure minimal auto-hide taskbar, dark theme and touchpad gestures
    Configure-TaskbarAndLook
    Configure-Gestures

    # Add GlazeWM startup shortcut only if missing
    $startupDir = [Environment]::GetFolderPath('Startup')
    $lnkPath = Join-Path $startupDir 'GlazeWM.lnk'
    if (Test-Path $lnkPath) {
        Write-Skip "Startup shortcut already exists: $lnkPath"
    } else {
        $glazeGui = 'C:\Program Files\glzr.io\GlazeWM\glazewm.exe'
        $glazeCmd = Get-Command glazewm -ErrorAction SilentlyContinue
        $glazeExe = if (Test-Path $glazeGui) { $glazeGui } elseif ($glazeCmd) { $glazeCmd.Source } else { $null }
        if ($glazeExe -and -not $DryRun) {
            $shell = New-Object -ComObject WScript.Shell
            $shortcut = $shell.CreateShortcut($lnkPath)
            $shortcut.TargetPath = $glazeExe
            if ($glazeExe -match '\\cli\\glazewm\.exe$') { $shortcut.Arguments = 'start' }
            $shortcut.Save()
            Write-Host "Created Startup shortcut: $lnkPath" -ForegroundColor Green
        }
    }
}

function Install-AppsComponent {
    Write-Step 'Installing desktop & engineering apps via wpkg (skipping already-installed)'
    Install-PkgComponent
    $apps = @(
        'vscode', 'zed', 'imhex', 'arduino-ide', 'betterbird',
        'wireshark', 'ghidra', '1password', 'blender', 'steam', 'prismlauncher'
    )
    Invoke-Wpkg (@('install') + $apps)
}

function Install-AgentsComponent {
    Write-Step 'Installing Node.js and AI CLIs'
    Install-PkgComponent
    Invoke-Wpkg @('install', 'nodejs')
    if ($DryRun) {
        Write-Host '[dry-run] npm install -g @openai/codex @anthropic-ai/claude-code opencode-ai (skipping installed)'
        return
    }
    $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        foreach ($pkg in @('@openai/codex', '@anthropic-ai/claude-code', 'opencode-ai')) {
            & npm list -g --depth=0 $pkg 2>$null | Out-Null
            if ($LASTEXITCODE -eq 0 -and -not $Force) {
                Write-Skip "npm global already installed: $pkg"
                continue
            }
            & npm install -g $pkg
        }
    } finally {
        $ErrorActionPreference = $prevEap
    }
}

function Invoke-Check {
    $missing = 0
    foreach ($cmd in @('winget', 'wsl', 'git', 'gh', 'nvim', 'wt', 'wpkg', 'glazewm', 'zebar')) {
        $found = Get-Command $cmd -ErrorAction SilentlyContinue
        if ($found) {
            Write-Host "[ok]      $cmd -> $($found.Source)" -ForegroundColor Green
        } else {
            Write-Host "[missing] $cmd" -ForegroundColor Yellow
            $missing++
        }
    }
    foreach ($file in @(
        (Join-Path $LocalBin 'wpkg.ps1'),
        (Join-Path $ConfigRoot 'omarchy-tray.ps1'),
        (Join-Path $ConfigRoot 'focus-lock.ps1'),
        (Join-Path $ConfigRoot 'actions.ps1'),
        (Join-Path $ConfigRoot 'expose.ps1'),
        (Join-Path $ConfigRoot 'hotbar.ps1'),
        (Join-Path $ConfigRoot 'transparency.ps1'),
        (Join-Path $ConfigRoot 'taskbar-toggle.ps1'),
        (Join-Path $ConfigRoot 'power-panel.ps1'),
        (Join-Path $ConfigRoot 'monitor-panel.ps1'),
        (Join-Path $ConfigRoot 'thinkpad-panel.ps1'),
        (Join-Path $env:USERPROFILE '.glzr\glazewm\config.yaml'),
        (Join-Path $env:USERPROFILE '.glzr\zebar\omarchy-ltsc\zpack.json')
    )) {
        if (Test-Path $file) {
            Write-Host "[ok]      $file" -ForegroundColor Green
        } else {
            Write-Host "[missing] $file" -ForegroundColor Yellow
            $missing++
        }
    }
    $dataDrive = [Environment]::GetEnvironmentVariable('OMARCHY_DATA_DRIVE', 'User')
    if ($dataDrive) {
        Write-Host "[ok]      OMARCHY_DATA_DRIVE -> $dataDrive" -ForegroundColor Green
    } else {
        Write-Host '[info]    OMARCHY_DATA_DRIVE not set (run .\windows\setup.ps1 disk)' -ForegroundColor DarkGray
    }
    if (Test-WslGuiReady) {
        Write-Host '[ok]      WSLg graphical interface ready' -ForegroundColor Green
    } else {
        Write-Host '[info]    WSLg not verified yet (run .\windows\setup.ps1 wsl)' -ForegroundColor DarkGray
    }
    return $missing
}

function Invoke-Undo {
    Write-Step 'Undoing omarchy-setup changes (restoring backups, taskbar & stopping hotbar)'
    $hotbar = Join-Path $ConfigRoot 'hotbar.ps1'
    if (Test-Path $hotbar) {
        if ($DryRun) { Write-Host '[dry-run] hotbar.ps1 stop' }
        else { & $hotbar stop 2>$null | Out-Null }
    }
    $tray = Join-Path $ConfigRoot 'omarchy-tray.ps1'
    if (Test-Path $tray) {
        if ($DryRun) { Write-Host '[dry-run] omarchy-tray.ps1 stop' }
        else { & $tray stop 2>$null | Out-Null }
    }

    $tbToggle = Join-Path $ConfigRoot 'taskbar-toggle.ps1'
    if (Test-Path $tbToggle) {
        if ($DryRun) { Write-Host '[dry-run] taskbar-toggle.ps1 normal' }
        else { & $tbToggle normal 2>$null | Out-Null }
    }

    $lnkPath = Join-Path ([Environment]::GetFolderPath('Startup')) 'GlazeWM.lnk'
    if (Test-Path $lnkPath) {
        if ($DryRun) { Write-Host "[dry-run] Remove $lnkPath" }
        else { Remove-Item -Force -Path $lnkPath; Write-Host "Removed Startup shortcut: $lnkPath" -ForegroundColor Green }
    }

    $targets = @(
        (Join-Path $env:USERPROFILE '.glzr\glazewm\config.yaml'),
        (Join-Path $env:USERPROFILE '.glzr\zebar\omarchy-ltsc\zpack.json'),
        (Join-Path $env:USERPROFILE '.glzr\zebar\omarchy-ltsc\index.html'),
        (Join-Path $env:USERPROFILE '.glzr\zebar\omarchy-ltsc\styles.css'),
        (Join-Path $env:USERPROFILE '.wslconfig')
    )
    foreach ($t in $targets) {
        $dir = Split-Path -Parent $t
        $name = Split-Path -Leaf $t
        if (-not (Test-Path $dir)) { continue }
        $latest = Get-ChildItem -Path $dir -Filter "$name.bak.*" -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1
        if ($latest) {
            if ($DryRun) {
                Write-Host "[dry-run] Restore $($latest.FullName) -> $t"
            } else {
                Move-Item -Force -Path $latest.FullName -Destination $t
                Write-Host "Restored $t from $($latest.Name)" -ForegroundColor Green
            }
        }
    }
    Write-Host 'Undo complete. Commercial Vantage services can be re-enabled in thinkpad-panel.ps1 if needed.' -ForegroundColor Cyan
}

function Invoke-Update {
    $root = (& git -C $ScriptDir rev-parse --show-toplevel).Trim()
    $changes = & git -C $root status --porcelain
    if ($changes) {
        Write-Error 'Save local changes before updating.'
        exit 1
    }
    & git -C $root pull --ff-only
    Write-Host 'Setup checkout updated. Re-run the components you want to refresh.' -ForegroundColor Green
}

function Offer-Component {
    param([string]$Name, [string]$Prompt)
    $reply = Read-Host "$Prompt [y/N]"
    if ($reply -match '^(y|yes)$') {
        switch ($Name) {
            'wsl'    { Install-WslComponent }
            'disk'   { Setup-SecondDisk }
            'apps'   { Install-AppsComponent }
            'agents' { Install-AgentsComponent }
        }
    }
}

switch ($Component.ToLowerInvariant()) {
    '--list'  { Write-Host $Usage }
    '--help'  { Write-Host $Usage }
    '-h'      { Write-Host $Usage }
    'update'  { Invoke-Update }
    'check'   { $m = Invoke-Check; if ($m -gt 0) { exit 1 } }
    '--check' { $m = Invoke-Check; if ($m -gt 0) { exit 1 } }
    'gui'      { & (Join-Path $ScriptDir 'gui.ps1') }
    'pkg'      { Install-PkgComponent }
    'base'     { Install-BaseComponent }
    'wsl'      { Request-AdminElevation 'WSL2/WSLg setup'; Install-WslComponent }
    'disk'     { Request-AdminElevation 'second disk setup'; Setup-SecondDisk }
    'taskbar'  { Configure-TaskbarAndLook }
    'gestures' { Configure-Gestures }
    'desktop'  { Install-DesktopComponent }
    'apps'     { Install-AppsComponent }
    'agents'   { Install-AgentsComponent }
    'undo'     { Invoke-Undo }
    'initial'  {
        Install-BaseComponent
        Install-DesktopComponent
    }
    'guided'   {
        Request-AdminElevation 'automated WSL2/WSLg and disk setup'
        Write-Host 'Windows LTSC + GlazeWM + WSLg guided setup (checks existing installs first).' -ForegroundColor Cyan
        Install-BaseComponent
        Offer-Component 'wsl' 'Configure/verify WSL2 and WSLg graphical interface?'
        Offer-Component 'disk' 'Inspect and set up the second big unused disk?'
        Install-DesktopComponent
        Offer-Component 'apps' 'Install your desktop & engineering apps via wpkg?'
        Offer-Component 'agents' 'Install Node.js and AI CLIs (Codex, Claude Code, OpenCode)?'
        Write-Step 'Running health check'
        [void](Invoke-Check)
    }
    default {
        Write-Host $Usage -ForegroundColor Red
        exit 2
    }
}
