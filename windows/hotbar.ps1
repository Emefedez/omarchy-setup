<#
.SYNOPSIS
    Global-bar top-center hot-zone watcher (opens expose.ps1 when the mouse moves
    to the middle of the top global bar).
.DESCRIPTION
    Lightweight background loop polling cursor position every 120ms. When the
    cursor enters the middle 30% of the top edge (Y <= 8px) and dwells for ~180ms,
    it launches expose.ps1 to show all open apps across workspaces.
.EXAMPLE
    .\hotbar.ps1 start
    .\hotbar.ps1 stop
    .\hotbar.ps1 status
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateSet('run', 'start', 'stop', 'status')]
    [string]$Action = 'run',

    [int]$DwellMs = 180,
    [int]$CooldownMs = 1200,
    [int]$TopEdgePx = 8
)

$ErrorActionPreference = 'Stop'
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$StateDir = Join-Path $env:USERPROFILE '.local\state\omarchy-setup'
$PidFile = Join-Path $StateDir 'hotbar.pid'
if (-not (Test-Path $StateDir)) {
    New-Item -ItemType Directory -Force -Path $StateDir | Out-Null
}

switch ($Action) {
    'status' {
        if (Test-Path $PidFile) {
            $id = (Get-Content -Raw $PidFile).Trim()
            if ($id -match '^\d+$' -and (Get-Process -Id ([int]$id) -ErrorAction SilentlyContinue)) {
                Write-Output "running (pid $id)"
                exit 0
            }
        }
        Write-Output 'stopped'
        exit 1
    }
    'stop' {
        if (Test-Path $PidFile) {
            $id = (Get-Content -Raw $PidFile).Trim()
            if ($id -match '^\d+$') {
                Stop-Process -Id ([int]$id) -Force -ErrorAction SilentlyContinue
            }
            Remove-Item -Force -Path $PidFile -ErrorAction SilentlyContinue
        }
        Write-Host 'hotbar watcher stopped.' -ForegroundColor Green
        exit 0
    }
    'start' {
        if (Test-Path $PidFile) {
            $id = (Get-Content -Raw $PidFile).Trim()
            if ($id -match '^\d+$' -and (Get-Process -Id ([int]$id) -ErrorAction SilentlyContinue)) {
                Write-Host "hotbar watcher already running (pid $id)." -ForegroundColor DarkGray
                exit 0
            }
        }
        $proc = Start-Process powershell.exe -WindowStyle Hidden -ArgumentList @(
            '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", 'run'
        ) -PassThru
        Set-Content -Path $PidFile -Value $proc.Id -Encoding ASCII
        Write-Host "hotbar watcher started (pid $($proc.Id))." -ForegroundColor Green
        exit 0
    }
    'run' {
        Set-Content -Path $PidFile -Value $PID -Encoding ASCII
        Add-Type -AssemblyName System.Windows.Forms
        $exposeScript = Join-Path $ScriptDir 'expose.ps1'
        $dwellStart = $null
        $lastTrigger = [DateTime]::MinValue

        try {
            while ($true) {
                $pos = [System.Windows.Forms.Cursor]::Position
                $screen = [System.Windows.Forms.Screen]::FromPoint($pos).Bounds
                $midMin = $screen.Left + [int]($screen.Width * 0.35)
                $midMax = $screen.Left + [int]($screen.Width * 0.65)
                $inZone = ($pos.Y -le ($screen.Top + $TopEdgePx)) -and ($pos.X -ge $midMin) -and ($pos.X -le $midMax)

                if ($inZone) {
                    if (-not $dwellStart) { $dwellStart = [DateTime]::UtcNow }
                    $elapsed = ([DateTime]::UtcNow - $dwellStart).TotalMilliseconds
                    $sinceLast = ([DateTime]::UtcNow - $lastTrigger).TotalMilliseconds
                    if ($elapsed -ge $DwellMs -and $sinceLast -ge $CooldownMs) {
                        $lastTrigger = [DateTime]::UtcNow
                        $dwellStart = $null
                        Start-Process powershell.exe -WindowStyle Hidden -ArgumentList @(
                            '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$exposeScript`""
                        ) | Out-Null
                    }
                } else {
                    $dwellStart = $null
                }
                Start-Sleep -Milliseconds 120
            }
        } finally {
            if (Test-Path $PidFile) { Remove-Item -Force -Path $PidFile -ErrorAction SilentlyContinue }
        }
    }
}
