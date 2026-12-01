# Starts Throne with a clean Wintun adapter.
# By default the main window opens; add -Tray to start hidden in the tray.
# Intended for a Task Scheduler "At log on" task with "Run with highest privileges".
# Register once from an elevated PowerShell:
#   $me = [Security.Principal.WindowsIdentity]::GetCurrent().Name
#   $script = "$env:USERPROFILE\my\dotfiles\win\win-run-throne.ps1"
#   $action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$script`""
#   $trigger = New-ScheduledTaskTrigger -AtLogOn -User $me
#   $principal = New-ScheduledTaskPrincipal -UserId $me -LogonType Interactive -RunLevel Highest
#   Register-ScheduledTask -TaskName 'Throne (clean TUN)' -Action $action -Trigger $trigger -Principal $principal -Force
# Add -Tray to the -Argument value to start hidden in the tray.

param(
    [string]$ThronePath = '',
    [switch]$Tray
)

$ErrorActionPreference = 'Stop'

if (Get-Process -Name Throne, ThroneCore, sing-box -ErrorAction SilentlyContinue) {
    Write-Host 'Throne or sing-box is already running; not touching the TUN adapter.'
    return
}

$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    $arguments = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"")
    if ($ThronePath) {
        $arguments += @('-ThronePath', "`"$ThronePath`"")
    }
    if ($Tray) {
        $arguments += '-Tray'
    }
    Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $arguments
    return
}

& "$PSScriptRoot\win-remove-sing-tun.ps1" -Force

Start-Sleep -Milliseconds 800

function Find-Throne {
    param([string]$Explicit)

    if ($Explicit) {
        if (Test-Path -LiteralPath $Explicit) { return (Resolve-Path -LiteralPath $Explicit).Path }
        throw "Throne.exe not found at $Explicit"
    }

    $candidates = New-Object System.Collections.Generic.List[string]
    $candidates.Add('C:\tools\Throne\Throne.exe')
    foreach ($key in @('HKCU:\Software\Throne', 'HKLM:\Software\Throne', 'HKLM:\Software\WOW6432Node\Throne')) {
        $install = (Get-ItemProperty -Path $key -Name InstallPath -ErrorAction SilentlyContinue).InstallPath
        if ($install) {
            $candidates.Add((Join-Path $install.TrimEnd('\') 'Throne.exe'))
        }
    }
    $candidates.Add((Join-Path $env:LOCALAPPDATA 'Throne\Throne.exe'))
    $candidates.Add((Join-Path $env:ProgramFiles 'Throne\Throne.exe'))
    if (${env:ProgramFiles(x86)}) {
        $candidates.Add((Join-Path ${env:ProgramFiles(x86)} 'Throne\Throne.exe'))
    }
    $candidates.Add((Join-Path $env:USERPROFILE 'Desktop\Throne\Throne.exe'))

    foreach ($candidate in $candidates) {
        if (Test-Path -LiteralPath $candidate) { return (Resolve-Path -LiteralPath $candidate).Path }
    }
    throw 'Throne.exe not found. Pass -ThronePath "C:\path\to\Throne.exe".'
}

$throne = Find-Throne -Explicit $ThronePath
if ($Tray) {
    Start-Process -FilePath $throne -ArgumentList '-tray'
} else {
    Start-Process -FilePath $throne
}
