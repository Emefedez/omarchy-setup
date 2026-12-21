<#
.SYNOPSIS
    omarchy-tray - G-Helper-style lightweight tray companion for Windows LTSC + GlazeWM.
.DESCRIPTION
    Chosen over GPUI for this setup because it has zero build dependencies on
    fresh Windows LTSC, instant startup, tiny idle RAM/battery footprint on the
    T480s, and native Win32 NotifyIcon support.

    Supports both full mouse clicking AND hierarchical keyboard navigation:
      1 Power       -> 1 Saver | 2 Balanced | 3 Performance
      2 Display     -> 1 Brighter | 2 Dimmer | 3 Night Light | 4 Monitor panel
      3 Transparency (toggle focused window opacity)
      4 Fans (T480s)-> 1 Quiet | 2 Auto/Smart | 3 Cool | 4 Max | 5 TPFanControl | 6 ThrottleStop
      5 Focus Lock
      6 All Apps (Exposé)
      8 System      -> 1 Toggle Taskbar | 2 Disable Vantage | 3 Restore Vantage
      9 Session     -> 1 Lock | 2 Suspend | 3 Restart | 4 Power off
      Esc           -> back one level / hide popup
.EXAMPLE
    .\omarchy-tray.ps1 start    # launch resident tray icon
    .\omarchy-tray.ps1 toggle   # show/hide popup (invokes running instance)
    .\omarchy-tray.ps1 stop     # exit resident tray icon
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateSet('run', 'start', 'toggle', 'stop', 'status')]
    [string]$Action = 'run'
)

$ErrorActionPreference = 'Stop'
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$StateDir  = Join-Path $env:USERPROFILE '.local\state\omarchy-setup'
$PidFile   = Join-Path $StateDir 'tray.pid'
$ToggleSig = Join-Path $StateDir 'tray.toggle'
$StopSig   = Join-Path $StateDir 'tray.stop'
if (-not (Test-Path $StateDir)) {
    New-Item -ItemType Directory -Force -Path $StateDir | Out-Null
}

function Get-RunningTrayPid {
    if (Test-Path $PidFile) {
        $raw = (Get-Content -Raw $PidFile -ErrorAction SilentlyContinue).Trim()
        if ($raw -match '^\d+$' -and (Get-Process -Id ([int]$raw) -ErrorAction SilentlyContinue)) {
            return [int]$raw
        }
    }
    return $null
}

switch ($Action) {
    'status' {
        $tp = Get-RunningTrayPid
        if ($tp) { Write-Output "running (pid $tp)"; exit 0 }
        Write-Output 'stopped'; exit 1
    }
    'stop' {
        $tp = Get-RunningTrayPid
        if ($tp) {
            Set-Content -Path $StopSig -Value '1' -Encoding ASCII
            Start-Sleep -Milliseconds 350
            if (Get-Process -Id $tp -ErrorAction SilentlyContinue) {
                Stop-Process -Id $tp -Force -ErrorAction SilentlyContinue
            }
        }
        Remove-Item -Force -Path $PidFile, $ToggleSig, $StopSig -ErrorAction SilentlyContinue
        Write-Host 'omarchy-tray stopped.' -ForegroundColor Green
        exit 0
    }
    'toggle' {
        $tp = Get-RunningTrayPid
        if ($tp) {
            Set-Content -Path $ToggleSig -Value '1' -Encoding ASCII
            exit 0
        }
        # Not running yet: start it and request popup immediately
        Set-Content -Path $ToggleSig -Value '1' -Encoding ASCII
        Start-Process powershell.exe -WindowStyle Hidden -ArgumentList @(
            '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", 'run'
        ) | Out-Null
        exit 0
    }
    'start' {
        if (Get-RunningTrayPid) { exit 0 }
        Start-Process powershell.exe -WindowStyle Hidden -ArgumentList @(
            '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", 'run'
        ) | Out-Null
        exit 0
    }
}

# --- Resident tray icon mode ('run') ---
$existing = Get-RunningTrayPid
if ($existing -and $existing -ne $PID) {
    Set-Content -Path $ToggleSig -Value '1' -Encoding ASCII
    exit 0
}
Remove-Item -Force -Path $StopSig -ErrorAction SilentlyContinue
Set-Content -Path $PidFile -Value $PID -Encoding ASCII

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
try {
    Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; public class DpiFix { [DllImport("user32.dll")] public static extern bool SetProcessDPIAware(); }' -ErrorAction SilentlyContinue
    [void][DpiFix]::SetProcessDPIAware()
} catch {}
[System.Windows.Forms.Application]::EnableVisualStyles()
$script:DpiScale = 1.0
try {
    $bmp = New-Object System.Drawing.Bitmap(1, 1)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $script:DpiScale = [math]::Max(1.0, $g.DpiX / 96.0)
    $g.Dispose(); $bmp.Dispose()
} catch {}
function Px { param([double]$Val) [int][math]::Round($Val * $script:DpiScale) }

# Colors from dotfiles (Tokyo Night)
$BgColor     = [System.Drawing.Color]::FromArgb(26, 27, 38)
$CardColor   = [System.Drawing.Color]::FromArgb(36, 40, 59)
$HoverColor  = [System.Drawing.Color]::FromArgb(52, 59, 88)
$FgColor     = [System.Drawing.Color]::FromArgb(192, 202, 245)
$MutedColor  = [System.Drawing.Color]::FromArgb(86, 95, 137)
$AccentColor = [System.Drawing.Color]::FromArgb(122, 162, 247)
$CyanColor   = [System.Drawing.Color]::FromArgb(125, 207, 255)
$FontHead    = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)
$FontRow     = New-Object System.Drawing.Font('Segoe UI', 9.5)
$FontSub     = New-Object System.Drawing.Font('Segoe UI', 8)

function Invoke-Helper {
    param([string]$File, [string[]]$ArgsList = @())
    $path = Join-Path $ScriptDir $File
    if (-not (Test-Path $path)) { return }
    $psArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$path`"") + $ArgsList
    Start-Process powershell.exe -WindowStyle Hidden -ArgumentList $psArgs | Out-Null
}

function Invoke-HelperConsole {
    param([string]$File)
    $path = Join-Path $ScriptDir $File
    if (-not (Test-Path $path)) { return }
    Start-Process wt.exe -ArgumentList @('powershell.exe', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$path`"") | Out-Null
}

function Set-BrightnessDelta {
    param([int]$Delta)
    try {
        $cur = (Get-CimInstance -Namespace root/WMI -ClassName WmiMonitorBrightness -ErrorAction Stop).CurrentBrightness
        $next = [math]::Min(100, [math]::Max(5, [int]$cur + $Delta))
        $m = Get-CimInstance -Namespace root/WMI -ClassName WmiMonitorBrightnessMethods -ErrorAction Stop
        Invoke-CimMethod -InputObject $m -MethodName WmiSetBrightness -Arguments @{ Timeout = 1; Brightness = [byte]$next } | Out-Null
    } catch {}
}

function Find-TPFanControl {
    $candidates = @(
        (Join-Path $env:USERPROFILE '.local\bin\TPFanControl.exe'),
        'C:\Program Files (x86)\TPFanControl\TPFanControl.exe',
        'C:\Program Files\TPFanCtrl2\TPFanControl.exe',
        'C:\Tools\TPFanCtrl2\TPFanControl.exe'
    )
    return ($candidates | Where-Object { Test-Path $_ } | Select-Object -First 1)
}

function Set-FanMode {
    param([string]$Mode)
    # Writes TPFanControl Active/Manual mode in TPFanControl.ini when present, or opens/alerts.
    $exe = Find-TPFanControl
    if (-not $exe) {
        Start-Process 'https://github.com/Shuzhengz/TPFanCtrl2/releases' | Out-Null
        return
    }
    $ini = Join-Path (Split-Path -Parent $exe) 'TPFanControl.ini'
    if (Test-Path $ini) {
        $levelMap = @{ 'quiet' = '1'; 'auto' = 'Active=2'; 'cool' = '4'; 'max' = '7' }
        try {
            $txt = Get-Content -Raw -Path $ini
            if ($Mode -eq 'auto') {
                $txt = $txt -replace '(?m)^Active=\d+', 'Active=2'
            } else {
                $txt = $txt -replace '(?m)^Active=\d+', 'Active=1'
                $txt = $txt -replace '(?m)^ManFanSpeed=\d+', ("ManFanSpeed=" + $levelMap[$Mode])
            }
            Set-Content -Path $ini -Value $txt -Encoding ASCII
        } catch {}
    }
    Start-Process -FilePath $exe -Verb RunAs | Out-Null
}

function Set-VantageServices {
    param([string]$StartupType, [switch]$StartNow)
    $op = if ($StartNow) {
        "Set-Service -Name `$n -StartupType $StartupType -ErrorAction SilentlyContinue; Start-Service -Name `$n -ErrorAction SilentlyContinue"
    } else {
        "Stop-Service -Name `$n -Force -ErrorAction SilentlyContinue; Set-Service -Name `$n -StartupType $StartupType -ErrorAction SilentlyContinue"
    }
    $cmd = "foreach (`$n in 'LenovoVantageService','ImControllerService') { if (Get-Service -Name `$n -ErrorAction SilentlyContinue) { $op } }"
    Start-Process powershell.exe -Verb RunAs -ArgumentList @('-NoProfile', '-Command', $cmd) | Out-Null
}

# Build Tokyo Night icon programmatically (zero external .ico dependency)
$bmp = New-Object System.Drawing.Bitmap(16, 16)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = 'AntiAlias'
$g.Clear([System.Drawing.Color]::Transparent)
$brushBg = New-Object System.Drawing.SolidBrush($BgColor)
$penAcc  = New-Object System.Drawing.Pen($AccentColor, 2)
$brushCy = New-Object System.Drawing.SolidBrush($CyanColor)
$g.FillEllipse($brushBg, 1, 1, 14, 14)
$g.DrawEllipse($penAcc, 1, 1, 14, 14)
$g.FillEllipse($brushCy, 6, 6, 4, 4)
$g.Dispose()
$Icon = [System.Drawing.Icon]::FromHandle($bmp.GetHicon())

$Tray = New-Object System.Windows.Forms.NotifyIcon
$Tray.Icon = $Icon
$Tray.Text = 'T480s Control (click or Win+Shift+O)'
$Tray.Visible = $true

# Menu definition
$Menus = @{
    'root' = @{
        Title = 'T480s Control'
        Items = @(
            @{ Key = '1'; Label = 'Power profile';   Hint = '>';  Sub = 'power' },
            @{ Key = '2'; Label = 'Display';         Hint = '>';  Sub = 'display' },
            @{ Key = '3'; Label = 'Transparency';    Hint = 'toggle'; Run = { Invoke-Helper 'transparency.ps1' @('toggle') } },
            @{ Key = '4'; Label = 'Fans (T480s)';    Hint = '>';  Sub = 'fans' },
            @{ Key = '5'; Label = 'Focus Lock';      Hint = '25m'; Run = { Invoke-Helper 'focus-lock.ps1' @('prompt') } },
            @{ Key = '6'; Label = 'All Apps';        Hint = 'exposé'; Run = { Start-Process -FilePath (Join-Path $ConfigRoot 'expose.exe') -ArgumentList '--toggle' } },
            @{ Key = '8'; Label = 'Taskbar/Vantage'; Hint = '>';  Sub = 'system' },
            @{ Key = '9'; Label = 'Session';         Hint = '>';  Sub = 'session' }
        )
    }
    'power' = @{
        Title = 'Power profile'
        Items = @(
            @{ Key = '1'; Label = 'Power Saver';      Hint = 'quiet'; Run = { & powercfg /setactive SCHEME_MAX } },
            @{ Key = '2'; Label = 'Balanced';         Hint = 'default'; Run = { & powercfg /setactive SCHEME_BALANCED } },
            @{ Key = '3'; Label = 'High Performance'; Hint = 'max'; Run = { & powercfg /setactive SCHEME_MIN } }
        )
    }
    'display' = @{
        Title = 'Display & brightness'
        Items = @(
            @{ Key = '1'; Label = 'Brightness +10%';  Hint = 'WMI'; Run = { Set-BrightnessDelta 10 } },
            @{ Key = '2'; Label = 'Brightness -10%';  Hint = 'WMI'; Run = { Set-BrightnessDelta -10 } },
            @{ Key = '3'; Label = 'Night Light';      Hint = 'settings'; Run = { Start-Process 'ms-settings:nightlight' } },
            @{ Key = '4'; Label = 'Monitor panel';    Hint = 'slider'; Run = { Invoke-Helper 'monitor-panel.ps1' } }
        )
    }
    'fans' = @{
        Title = 'Fans · ThinkPad T480s'
        Items = @(
            @{ Key = '1'; Label = 'Quiet';            Hint = 'lvl 1'; Run = { Set-FanMode 'quiet' } },
            @{ Key = '2'; Label = 'Smart / Auto';     Hint = 'EC';    Run = { Set-FanMode 'auto' } },
            @{ Key = '3'; Label = 'Cool';             Hint = 'lvl 4'; Run = { Set-FanMode 'cool' } },
            @{ Key = '4'; Label = 'Max';              Hint = 'lvl 7'; Run = { Set-FanMode 'max' } },
            @{ Key = '5'; Label = 'Open TPFanControl'; Hint = 'app';  Run = { $e = Find-TPFanControl; if ($e) { Start-Process $e -Verb RunAs } else { Start-Process 'https://github.com/Shuzhengz/TPFanCtrl2/releases' } } },
            @{ Key = '6'; Label = 'ThrottleStop';     Hint = 'CPU';   Run = { $c = Get-Command ThrottleStop -ErrorAction SilentlyContinue; if ($c) { Start-Process $c.Source -Verb RunAs } else { Invoke-HelperConsole 'wpkg.ps1' } } }
        )
    }
    'system' = @{
        Title = 'Taskbar & Vantage'
        Items = @(
            @{ Key = '1'; Label = 'Toggle Taskbar';   Hint = 'Win+B'; Run = { Invoke-Helper 'taskbar-toggle.ps1' @('toggle') } },
            @{ Key = '2'; Label = 'Disable Vantage';  Hint = 'Admin'; Run = { Set-VantageServices 'Manual' } },
            @{ Key = '3'; Label = 'Restore Vantage';  Hint = 'Admin'; Run = { Set-VantageServices 'Automatic' -StartNow } }
        )
    }
    'session' = @{
        Title = 'Session'
        Items = @(
            @{ Key = '1'; Label = 'Lock';      Hint = 'Win+L'; Run = { & rundll32.exe user32.dll,LockWorkStation } },
            @{ Key = '2'; Label = 'Suspend';   Hint = 'sleep'; Run = { [System.Windows.Forms.Application]::SetSuspendState('Suspend', $false, $false) | Out-Null } },
            @{ Key = '3'; Label = 'Restart';   Hint = 'now';   Run = { Restart-Computer -Force } },
            @{ Key = '4'; Label = 'Power off'; Hint = 'now';   Run = { Stop-Computer -Force } }
        )
    }
}

$script:CurrentMenu = 'root'
$script:SelectedIndex = 0
$script:RowButtons = @()

$Form = New-Object System.Windows.Forms.Form
$Form.Text = 'Control'
$Form.FormBorderStyle = 'None'
$Form.TopMost = $true
$Form.ShowInTaskbar = $false
$Form.BackColor = $BgColor
$Form.ForeColor = $FgColor
$Form.KeyPreview = $true
$Form.Size = New-Object System.Drawing.Size((Px 340), (Px 340))
$Form.Add_Paint({
    param($s, $e)
    $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(65, 72, 104), 1)
    $e.Graphics.DrawRectangle($pen, 0, 0, $Form.Width - 1, $Form.Height - 1)
    $pen.Dispose()
})

$Header = New-Object System.Windows.Forms.Label
$Header.Font = $FontHead
$Header.ForeColor = $AccentColor
$Header.Location = New-Object System.Drawing.Point((Px 14), (Px 10))
$Header.Size = New-Object System.Drawing.Size((Px 312), (Px 22))
$Form.Controls.Add($Header)

$Footer = New-Object System.Windows.Forms.Label
$Footer.Font = $FontSub
$Footer.ForeColor = $MutedColor
$Footer.Size = New-Object System.Drawing.Size((Px 312), (Px 18))
$Form.Controls.Add($Footer)

$Container = New-Object System.Windows.Forms.Panel
$Container.Location = New-Object System.Drawing.Point((Px 10), (Px 36))
$Container.Size = New-Object System.Drawing.Size((Px 320), (Px 260))
$Container.BackColor = $BgColor
$Form.Controls.Add($Container)

function Update-Highlight {
    for ($i = 0; $i -lt $script:RowButtons.Count; $i++) {
        if ($i -eq $script:SelectedIndex) {
            $script:RowButtons[$i].BackColor = $HoverColor
        } else {
            $script:RowButtons[$i].BackColor = $CardColor
        }
    }
}

function Hide-Popup {
    $Form.Hide()
    $script:CurrentMenu = 'root'
}

function Execute-Item {
    param($Item)
    if ($Item.Sub) {
        Render-Menu $Item.Sub
    } elseif ($Item.Run) {
        Hide-Popup
        & $Item.Run
    }
}

function Render-Menu {
    param([string]$MenuId)
    $script:CurrentMenu = $MenuId
    $script:SelectedIndex = 0
    $def = $Menus[$MenuId]
    $Header.Text = $def.Title
    $Container.Controls.Clear()
    $script:RowButtons = @()

    $y = 0
    foreach ($item in $def.Items) {
        $btn = New-Object System.Windows.Forms.Button
        $btn.Text = ("  {0}   {1}" -f $item.Key, $item.Label)
        $btn.TextAlign = 'MiddleLeft'
        $btn.Font = $FontRow
        $btn.ForeColor = $FgColor
        $btn.BackColor = $CardColor
        $btn.FlatStyle = 'Flat'
        $btn.FlatAppearance.BorderSize = 0
        $btn.FlatAppearance.MouseOverBackColor = $HoverColor
        $btn.Location = New-Object System.Drawing.Point(0, $y)
        $btn.Size = New-Object System.Drawing.Size((Px 320), (Px 30))
        $hintLbl = New-Object System.Windows.Forms.Label
        $hintLbl.Text = $item.Hint
        $hintLbl.Font = $FontSub
        $hintLbl.ForeColor = $MutedColor
        $hintLbl.BackColor = [System.Drawing.Color]::Transparent
        $hintLbl.TextAlign = 'MiddleRight'
        $hintLbl.Location = New-Object System.Drawing.Point((Px 230), (Px 5))
        $hintLbl.Size = New-Object System.Drawing.Size((Px 80), (Px 20))
        $captured = $item
        $hintLbl.Add_Click({ Execute-Item $captured }.GetNewClosure())
        $btn.Controls.Add($hintLbl)
        $btn.Add_Click({ Execute-Item $captured }.GetNewClosure())
        $Container.Controls.Add($btn)
        $script:RowButtons += $btn
        $y += (Px 32)
    }

    $Container.Height = $y
    $Footer.Text = if ($MenuId -eq 'root') { '1-9 pick · ↑↓ Enter · Esc hide' } else { '1-9 pick · ↑↓ Enter · Esc back' }
    $Footer.Location = New-Object System.Drawing.Point((Px 14), ($y + (Px 42)))
    $Form.Height = $y + (Px 68)
    Update-Highlight
}

function Show-Popup {
    Render-Menu 'root'
    $wa = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $Form.Location = New-Object System.Drawing.Point(($wa.Right - $Form.Width - (Px 8)), ($wa.Top + (Px 6)))
    $Form.Show()
    $Form.Activate()
}

$Form.Add_KeyDown({
    param($s, $e)
    $def = $Menus[$script:CurrentMenu]
    if ($e.KeyCode -eq 'Escape') {
        $e.SuppressKeyPress = $true
        if ($script:CurrentMenu -ne 'root') { Render-Menu 'root' }
        else { Hide-Popup }
        return
    }
    if ($e.KeyCode -eq 'Down') {
        $e.SuppressKeyPress = $true
        $script:SelectedIndex = ($script:SelectedIndex + 1) % $def.Items.Count
        Update-Highlight
        return
    }
    if ($e.KeyCode -eq 'Up') {
        $e.SuppressKeyPress = $true
        $script:SelectedIndex = ($script:SelectedIndex - 1 + $def.Items.Count) % $def.Items.Count
        Update-Highlight
        return
    }
    if ($e.KeyCode -eq 'Enter') {
        $e.SuppressKeyPress = $true
        Execute-Item $def.Items[$script:SelectedIndex]
        return
    }
    # Match digit keys 1-9 (both top row D1-D9 and NumPad1-NumPad9)
    $digit = $null
    if ($e.KeyCode -ge 'D1' -and $e.KeyCode -le 'D9') { $digit = [string]([int]$e.KeyCode - [int][System.Windows.Forms.Keys]::D0) }
    elseif ($e.KeyCode -ge 'NumPad1' -and $e.KeyCode -le 'NumPad9') { $digit = [string]([int]$e.KeyCode - [int][System.Windows.Forms.Keys]::NumPad0) }
    if ($digit) {
        $hit = $def.Items | Where-Object { $_.Key -eq $digit } | Select-Object -First 1
        if ($hit) {
            $e.SuppressKeyPress = $true
            Execute-Item $hit
        }
    }
})

$Form.Add_Deactivate({ Hide-Popup })

$Tray.Add_Click({
    param($s, $e)
    if ($e.Button -eq 'Left') {
        if ($Form.Visible) { Hide-Popup } else { Show-Popup }
    }
})

$Ctx = New-Object System.Windows.Forms.ContextMenuStrip
$miOpen = $Ctx.Items.Add('Open Control (Win+Shift+O)')
$miOpen.Add_Click({ Show-Popup })
$miExit = $Ctx.Items.Add('Quit omarchy-tray')
$miExit.Add_Click({ $Timer.Stop(); $Tray.Visible = $false; [System.Windows.Forms.Application]::Exit() })
$Tray.ContextMenuStrip = $Ctx

# Poll toggle/stop signal files so GlazeWM / Zebar can invoke instantly without spawning a duplicate
$Timer = New-Object System.Windows.Forms.Timer
$Timer.Interval = 100
$Timer.Add_Tick({
    if (Test-Path $StopSig) {
        Remove-Item -Force -Path $StopSig -ErrorAction SilentlyContinue
        $Timer.Stop()
        $Tray.Visible = $false
        [System.Windows.Forms.Application]::Exit()
        return
    }
    if (Test-Path $ToggleSig) {
        Remove-Item -Force -Path $ToggleSig -ErrorAction SilentlyContinue
        if ($Form.Visible) { Hide-Popup } else { Show-Popup }
    }
})
$Timer.Start()

try {
    [System.Windows.Forms.Application]::Run()
} finally {
    $Tray.Visible = $false
    $Tray.Dispose()
    Remove-Item -Force -Path $PidFile, $ToggleSig, $StopSig -ErrorAction SilentlyContinue
}
