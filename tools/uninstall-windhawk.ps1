# Quita el mod de Windhawk (clave del registro, DLL y fuente).
# Necesita administrador, igual que la instalación.

param(
    [string]$ModId = 'zone-snap'
)

$ErrorActionPreference = 'Stop'

$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Este script necesita administrador.'
}

$key = "local@$ModId"
$root = "HKLM:\SOFTWARE\Windhawk\Engine\Mods\$key"
$modsDir = Join-Path $env:ProgramData 'Engine\Mods\64'

if (Test-Path $root) {
    $library = (Get-ItemProperty -Path $root -Name LibraryFileName -ErrorAction SilentlyContinue).LibraryFileName
    if ($library) {
        $dll = Join-Path $env:ProgramData "Windhawk\Engine\Mods\64\$library"
        if (Test-Path $dll) {
            Remove-Item $dll -Force
            Write-Host "borrado $dll"
        }
    }
    Remove-Item $root -Recurse -Force
    Write-Host "borrada la clave $root"
}

$source = Join-Path $env:ProgramData "Windhawk\ModsSource\$key.wh.cpp"
if (Test-Path $source) {
    Remove-Item $source -Force
    Write-Host "borrado $source"
}

$windhawk = Join-Path $env:ProgramFiles 'Windhawk\windhawk.exe'
if (Test-Path $windhawk) {
    Start-Process $windhawk -ArgumentList '-restart' -Wait
}
Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 3
if (-not (Get-Process -Name explorer -ErrorAction SilentlyContinue)) {
    Start-Process explorer.exe
}
Write-Host 'OK'
