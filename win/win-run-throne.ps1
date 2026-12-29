# Starts Throne with a clean Wintun adapter.
# Intended for a Task Scheduler "At log on" task with "Run with highest privileges".
# Register once from an elevated PowerShell. The action runs wscript.exe with
# win-run-throne.vbs: powershell.exe is a console app, so -WindowStyle Hidden
# still flashes a console window before it hides it. wscript.exe has no console.
#   $me = [Security.Principal.WindowsIdentity]::GetCurrent().Name
#   $vbs = "$env:USERPROFILE\my\dotfiles\win\win-run-throne.vbs"
#   $action = New-ScheduledTaskAction -Execute "$env:SystemRoot\System32\wscript.exe" `
#       -Argument "//B //Nologo `"$vbs`"" `
#       -WorkingDirectory (Split-Path -Parent $vbs)
#   $trigger = New-ScheduledTaskTrigger -AtLogOn -User $me
#   $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
#       -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 10)
#   $principal = New-ScheduledTaskPrincipal -UserId $me -LogonType Interactive -RunLevel Highest
#   Register-ScheduledTask -TaskName 'Throne (clean TUN)' -Action $action -Trigger $trigger `
#       -Principal $principal -Settings $settings -Force
#
# Add -RandomDelay (New-TimeSpan -Seconds 15) to the trigger if Throne starts
# before the network is ready at logon.
#
# The task is hidden, so everything is logged to
# %LOCALAPPDATA%\Throne\run-throne.log.

param(
    [string]$ThronePath = ''
)

$ErrorActionPreference = 'Stop'

$logRoot = $env:LOCALAPPDATA
if (-not $logRoot) { $logRoot = $env:USERPROFILE }
$logDir = Join-Path $logRoot 'Throne'
$logPath = Join-Path $logDir 'run-throne.log'
New-Item -ItemType Directory -Path $logDir -Force -ErrorAction SilentlyContinue | Out-Null

function Write-Log {
    param([string]$Message)
    $line = '{0:yyyy-MM-dd HH:mm:ss} {1}' -f (Get-Date), $Message
    Add-Content -LiteralPath $logPath -Value $line -ErrorAction SilentlyContinue
}

trap {
    Write-Log "ERROR: $($_.Exception.Message)"
    Write-Log $_.ScriptStackTrace
    exit 1
}

if (Get-Process -Name Throne, ThroneCore, sing-box -ErrorAction SilentlyContinue) {
    Write-Log 'Throne or sing-box is already running; not touching the TUN adapter.'
    return
}

$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Log 'Not elevated; relaunching with UAC.'
    $arguments = @('-NoProfile', '-WindowStyle', 'Hidden', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"")
    if ($ThronePath) {
        $arguments += @('-ThronePath', "`"$ThronePath`"")
    }
    Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $arguments
    return
}

Write-Log 'Removing stale sing-tun/Throne adapters.'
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
Write-Log "Starting Throne: $throne"
$process = Start-Process -FilePath $throne -ArgumentList '-tray' -WorkingDirectory (Split-Path -Parent $throne) -PassThru
Write-Log "Throne started (pid $($process.Id))."
