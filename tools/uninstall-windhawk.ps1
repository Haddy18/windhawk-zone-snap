# Removes the mod from Windhawk (registry key, DLL and source).
# Needs administrator, like the installation.

param(
    [string]$ModId = 'zone-snap'
)

$ErrorActionPreference = 'Stop'

$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'This script needs administrator.'
}

$key = "local@$ModId"
$root = "HKLM:\SOFTWARE\Windhawk\Engine\Mods\$key"
$programData = Join-Path $env:ProgramData 'Windhawk'

if (Test-Path $root) {
    $library = (Get-ItemProperty -Path $root -Name LibraryFileName -ErrorAction SilentlyContinue).LibraryFileName
    if ($library) {
        $dll = Join-Path $programData "Engine\Mods\64\$library"
        if (Test-Path $dll) {
            Remove-Item $dll -Force
            Write-Host "deleted $dll"
        }
    }
    Remove-Item $root -Recurse -Force
    Write-Host "deleted the key $root"
}

$source = Join-Path $programData "ModsSource\$key.wh.cpp"
if (Test-Path $source) {
    Remove-Item $source -Force
    Write-Host "deleted $source"
}

$windhawk = Join-Path $env:ProgramFiles 'Windhawk\windhawk.exe'
if (Test-Path $windhawk) {
    Start-Process $windhawk -ArgumentList '-restart' -Wait
}
Write-Host 'OK'
