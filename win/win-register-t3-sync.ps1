# Registers (or removes) the per-user autostart entry for "t3-sync watch".
# pythonw.exe is a GUI-subsystem executable, so the watcher runs without a
# console window. The watcher logs to %LOCALAPPDATA%\t3-sync.log.
param(
    [switch]$Unregister
)

$ErrorActionPreference = 'Stop'
$runKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$valueName = 'T3 Code config sync'

if ($Unregister) {
    Remove-ItemProperty -Path $runKey -Name $valueName -ErrorAction SilentlyContinue
    Write-Output "Removed '$valueName' from HKCU Run."
    return
}

$scriptPath = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\bin\t3-sync')).Path
$python = (Get-Command python.exe -ErrorAction Stop).Source
$pythonw = Join-Path (Split-Path -Parent $python) 'pythonw.exe'
if (-not (Test-Path -LiteralPath $pythonw)) {
    throw "pythonw.exe not found next to $python"
}
$logPath = Join-Path $env:LOCALAPPDATA 't3-sync.log'
$command = "`"$pythonw`" `"$scriptPath`" watch --log `"$logPath`""

if (-not (Test-Path -LiteralPath $runKey)) {
    New-Item -Path $runKey -Force | Out-Null
}
Set-ItemProperty -Path $runKey -Name $valueName -Value $command
Write-Output "Registered '$valueName': $command"
