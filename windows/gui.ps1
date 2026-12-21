<#
.SYNOPSIS
    Lightweight dark WinForms GUI for omarchy-setup on Windows LTSC.
.DESCRIPTION
    Uses built-in System.Windows.Forms (no Python/tkinter install required on a
    fresh Windows LTSC machine). Styled with the same #171923 / #d7dbea / #94bdff
    palette as GlazeWM and Zebar.
.EXAMPLE
    .\windows\gui.ps1
#>
[CmdletBinding()]
param(
    [switch]$NoElevate
)

$ErrorActionPreference = 'Stop'
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$SetupScript = Join-Path $ScriptDir 'setup.ps1'

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$BgColor     = [System.Drawing.Color]::FromArgb(26, 27, 38)
$CardColor   = [System.Drawing.Color]::FromArgb(36, 40, 59)
$FgColor     = [System.Drawing.Color]::FromArgb(192, 202, 245)
$MutedColor  = [System.Drawing.Color]::FromArgb(86, 95, 137)
$AccentColor = [System.Drawing.Color]::FromArgb(122, 162, 247)
$FontMain    = New-Object System.Drawing.Font('Segoe UI', 9.5)
$FontBold    = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)
$FontTitle   = New-Object System.Drawing.Font('Segoe UI', 14, [System.Drawing.FontStyle]::Bold)
$FontMono    = New-Object System.Drawing.Font('Consolas', 9)

$Form = New-Object System.Windows.Forms.Form
$Form.Text = 'omarchy-setup · Windows LTSC'
$Form.Size = New-Object System.Drawing.Size(660, 620)
$Form.StartPosition = 'CenterScreen'
$Form.BackColor = $BgColor
$Form.ForeColor = $FgColor
$Form.FormBorderStyle = 'FixedSingle'
$Form.MaximizeBox = $false

$Title = New-Object System.Windows.Forms.Label
$Title.Text = 'Omarchy Setup · Windows LTSC + GlazeWM + WSLg'
$Title.Font = $FontTitle
$Title.ForeColor = $AccentColor
$Title.Location = New-Object System.Drawing.Point(20, 16)
$Title.AutoSize = $true
$Form.Controls.Add($Title)

$Sub = New-Object System.Windows.Forms.Label
$Sub.Text = 'Checks what is already installed first. Uses winget with automatic WSL fallback.'
$Sub.Font = $FontMain
$Sub.ForeColor = $MutedColor
$Sub.Location = New-Object System.Drawing.Point(22, 46)
$Sub.AutoSize = $true
$Form.Controls.Add($Sub)

$Panel = New-Object System.Windows.Forms.Panel
$Panel.Location = New-Object System.Drawing.Point(20, 76)
$Panel.Size = New-Object System.Drawing.Size(604, 215)
$Panel.BackColor = $CardColor
$Form.Controls.Add($Panel)

$Components = @(
    @{ Id = 'base';     Label = 'Base CLI & wpkg (git, gh, neovim, ripgrep, bat, jq, btop, wt)'; Checked = $true },
    @{ Id = 'wsl';      Label = 'WSL2 + WSLg graphical interface (guiApplications=true)';         Checked = $true },
    @{ Id = 'desktop';  Label = 'GlazeWM + Zebar (Tokyo Night · 1px gaps from dotfiles)';       Checked = $true },
    @{ Id = 'taskbar';  Label = 'Minimal auto-hide taskbar, dark theme & clean Explorer';         Checked = $true },
    @{ Id = 'gestures'; Label = 'Touchpad gestures (tap-to-click, 3/4-finger workspace swipes)';  Checked = $true },
    @{ Id = 'disk';     Label = 'Second big unused disk setup (prompts before any change)';       Checked = $false },
    @{ Id = 'apps';     Label = 'Desktop & engineering apps from packages.tsv';                   Checked = $false },
    @{ Id = 'agents';   Label = 'Node.js LTS + AI CLIs (Codex, Claude Code, OpenCode)';           Checked = $false }
)

$Checkboxes = @()
$y = 12
foreach ($c in $Components) {
    $cb = New-Object System.Windows.Forms.CheckBox
    $cb.Text = $c.Label
    $cb.Tag = $c.Id
    $cb.Checked = $c.Checked
    $cb.ForeColor = $FgColor
    $cb.BackColor = $CardColor
    $cb.Font = $FontMain
    $cb.Location = New-Object System.Drawing.Point(14, $y)
    $cb.Size = New-Object System.Drawing.Size(576, 22)
    $Panel.Controls.Add($cb)
    $Checkboxes += $cb
    $y += 24
}

$DryRunBox = New-Object System.Windows.Forms.CheckBox
$DryRunBox.Text = 'Dry run (preview only)'
$DryRunBox.ForeColor = $MutedColor
$DryRunBox.Font = $FontMain
$DryRunBox.Location = New-Object System.Drawing.Point(22, 300)
$DryRunBox.AutoSize = $true
$Form.Controls.Add($DryRunBox)

$ForceBox = New-Object System.Windows.Forms.CheckBox
$ForceBox.Text = 'Force overwrite existing configs'
$ForceBox.ForeColor = $MutedColor
$ForceBox.Font = $FontMain
$ForceBox.Location = New-Object System.Drawing.Point(200, 300)
$ForceBox.AutoSize = $true
$Form.Controls.Add($ForceBox)

$LogBox = New-Object System.Windows.Forms.TextBox
$LogBox.Multiline = $true
$LogBox.ReadOnly = $true
$LogBox.ScrollBars = 'Vertical'
$LogBox.BackColor = [System.Drawing.Color]::FromArgb(16, 18, 26)
$LogBox.ForeColor = $FgColor
$LogBox.Font = $FontMono
$LogBox.Location = New-Object System.Drawing.Point(20, 372)
$LogBox.Size = New-Object System.Drawing.Size(604, 195)
$Form.Controls.Add($LogBox)

function Add-Log {
    param([string]$Text)
    $LogBox.AppendText("$Text`r`n")
    $LogBox.SelectionStart = $LogBox.Text.Length
    $LogBox.ScrollToCaret()
    [System.Windows.Forms.Application]::DoEvents()
}

function Invoke-Component {
    param([string]$Name)
    Add-Log "==> Running: $Name"
    if ($Name -eq 'disk' -and -not $DryRunBox.Checked) {
        $winArgs = @('-NoProfile', '-NoExit', '-ExecutionPolicy', 'Bypass', '-File', "`"$SetupScript`"", 'disk')
        if ($ForceBox.Checked) { $winArgs += '-Force' }
        if ($NoElevate) { $winArgs += '-NoElevate' }
        Add-Log "[info] Opening interactive PowerShell window for 'disk' confirmation prompt..."
        Start-Process powershell.exe -ArgumentList $winArgs
        Add-Log "[done] disk (launched in interactive window)"
        return
    }
    $psArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $SetupScript, $Name)
    if ($DryRunBox.Checked) { $psArgs += '-DryRun' }
    if ($ForceBox.Checked) { $psArgs += '-Force' }
    if ($NoElevate) { $psArgs += '-NoElevate' }
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & powershell.exe @psArgs 2>&1
    } finally {
        $ErrorActionPreference = $prevEap
    }
    foreach ($line in $output) {
        Add-Log ([string]$line)
    }
    if ($LASTEXITCODE -eq 0) {
        Add-Log "[done] $Name"
    } else {
        Add-Log "[warn] $Name exited with code $LASTEXITCODE"
    }
}

$RunBtn = New-Object System.Windows.Forms.Button
$RunBtn.Text = 'Install selected'
$RunBtn.Font = $FontBold
$RunBtn.BackColor = $AccentColor
$RunBtn.ForeColor = $BgColor
$RunBtn.FlatStyle = 'Flat'
$RunBtn.Location = New-Object System.Drawing.Point(20, 330)
$RunBtn.Size = New-Object System.Drawing.Size(150, 32)
$RunBtn.Add_Click({
    $RunBtn.Enabled = $false
    try {
        foreach ($cb in $Checkboxes) {
            if ($cb.Checked) { Invoke-Component ([string]$cb.Tag) }
        }
    } finally {
        $RunBtn.Enabled = $true
    }
})
$Form.Controls.Add($RunBtn)

$CheckBtn = New-Object System.Windows.Forms.Button
$CheckBtn.Text = 'Health check'
$CheckBtn.Font = $FontMain
$CheckBtn.BackColor = $CardColor
$CheckBtn.ForeColor = $FgColor
$CheckBtn.FlatStyle = 'Flat'
$CheckBtn.Location = New-Object System.Drawing.Point(180, 330)
$CheckBtn.Size = New-Object System.Drawing.Size(120, 32)
$CheckBtn.Add_Click({ Invoke-Component 'check' })
$Form.Controls.Add($CheckBtn)

$FocusBtn = New-Object System.Windows.Forms.Button
$FocusBtn.Text = 'Focus Lock'
$FocusBtn.Font = $FontMain
$FocusBtn.BackColor = $CardColor
$FocusBtn.ForeColor = $AccentColor
$FocusBtn.FlatStyle = 'Flat'
$FocusBtn.Location = New-Object System.Drawing.Point(310, 330)
$FocusBtn.Size = New-Object System.Drawing.Size(110, 32)
$FocusBtn.Add_Click({
    Start-Process powershell.exe -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$(Join-Path $ScriptDir 'focus-lock.ps1')`"", 'prompt')
})
$Form.Controls.Add($FocusBtn)

$AdminBtn = New-Object System.Windows.Forms.Button
$AdminBtn.Text = 'Restart as Admin'
$AdminBtn.Font = $FontMain
$AdminBtn.BackColor = $CardColor
$AdminBtn.ForeColor = $FgColor
$AdminBtn.FlatStyle = 'Flat'
$AdminBtn.Location = New-Object System.Drawing.Point(494, 330)
$AdminBtn.Size = New-Object System.Drawing.Size(130, 32)
$AdminBtn.Add_Click({
    Start-Process powershell.exe -Verb RunAs -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"")
    $Form.Close()
})
$Form.Controls.Add($AdminBtn)

[void]$Form.ShowDialog()
