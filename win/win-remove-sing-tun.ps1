# Removes leftover Wintun adapters created by sing-box/Throne.
# Run as administrator. Without -Force, an adapter that is Up is left alone;
# use -Force only when Throne and sing-box are not running.

param(
    [switch]$Force
)

$ErrorActionPreference = 'Stop'

$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Run this script as administrator.'
}

$devices = @(Get-PnpDevice -Class Net -ErrorAction SilentlyContinue |
    Where-Object { $_.FriendlyName -match 'sing-tun|throne-tun' })

if ($devices.Count -eq 0) {
    Write-Host 'No stale sing-tun/Throne adapters.'
    return
}

if (-not $Force) {
    $active = @(Get-NetAdapter -ErrorAction SilentlyContinue |
        Where-Object {
            ($_.Name -match '^throne-tun' -or $_.InterfaceDescription -match 'sing-tun') -and
            $_.Status -eq 'Up'
        })
    if ($active.Count -gt 0) {
        Write-Host 'A sing-tun adapter is Up; not removing. Quit Throne/sing-box first, or use -Force for a stale one.'
        return
    }
}

foreach ($device in $devices) {
    Write-Host ("Removing {0} [{1}] {2}" -f $device.FriendlyName, $device.Status, $device.InstanceId)
    pnputil /remove-device "$($device.InstanceId)"
    if ($LASTEXITCODE -ne 0) {
        Write-Warning ("pnputil failed for {0} (exit {1})" -f $device.InstanceId, $LASTEXITCODE)
    }
}
