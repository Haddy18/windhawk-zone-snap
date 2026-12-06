# Instala el mod en Windhawk sin pasar por su interfaz.
#
# Windhawk no tiene CLI para instalar mods, pero guarda todo lo necesario en
# disco y en el registro; esto escribe exactamente las mismas piezas que
# escribe su UI al compilar un mod local (ModsSource + DLL + clave HKLM).
#
# Necesita administrador (ProgramData y HKLM). Se lanza elevado con:
#
#   Start-Process powershell -Verb RunAs -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File','...\install-windhawk.ps1','-DllPath','...'
#
# Para desinstalar: tools\uninstall-windhawk.ps1

param(
    [Parameter(Mandatory = $true)][string]$DllPath,
    [string]$ModId = 'zone-snap',
    [string]$Version = '0.1.0',
    [string]$Include = 'explorer.exe'
)

$ErrorActionPreference = 'Stop'

$log = Join-Path (Split-Path -Parent $PSScriptRoot) 'build\install.log'
function Write-Log([string]$text) {
    $line = "$(Get-Date -Format 'HH:mm:ss') $text"
    Write-Host $line
    Add-Content -Path $log -Value $line
}

function Assert-Admin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw 'Este script necesita administrador (Windhawk vive en ProgramData y HKLM).'
    }
}

Assert-Admin

if (-not (Test-Path $DllPath)) { throw "No existe el DLL: $DllPath" }

$programData = Join-Path $env:ProgramData 'Windhawk'
$modsDir = Join-Path $programData 'Engine\Mods\64'
$sourceDir = Join-Path $programData 'ModsSource'
$engineDir = Join-Path $programData 'Engine'
if (-not (Test-Path $modsDir)) { throw "No encuentro $modsDir (¿está Windhawk instalado?)" }

$key = "local@$ModId"
$libraryName = "$key`_$Version`_$((Get-Random -Minimum 100000 -Maximum 999999)).dll"

# 1) El DLL que carga el motor.
Copy-Item $DllPath (Join-Path $modsDir $libraryName) -Force
Write-Log "DLL -> $modsDir\$libraryName"

# 2) El fuente, para que Windhawk lo muestre como mod local editable.
New-Item -ItemType Directory -Force -Path $sourceDir | Out-Null
$source = Join-Path (Split-Path -Parent $PSScriptRoot) "$ModId.wh.cpp"
if (Test-Path $source) {
    Copy-Item $source (Join-Path $sourceDir "$key.wh.cpp") -Force
    Write-Log "fuente -> $sourceDir\$key.wh.cpp"
} else {
    Write-Log "AVISO: no encuentro $source, se instala solo el DLL"
}

# 3) La clave del registro, con los mismos valores que escribe la UI.
$root = "HKLM:\SOFTWARE\Windhawk\Engine\Mods\$key"
New-Item -Path $root -Force | Out-Null
New-ItemProperty -Path $root -Name LibraryFileName -PropertyType String -Value $libraryName -Force | Out-Null
New-ItemProperty -Path $root -Name Include -PropertyType String -Value $Include -Force | Out-Null
New-ItemProperty -Path $root -Name Exclude -PropertyType String -Value '' -Force | Out-Null
New-ItemProperty -Path $root -Name Architecture -PropertyType String -Value 'x86-64' -Force | Out-Null
New-ItemProperty -Path $root -Name Version -PropertyType String -Value $Version -Force | Out-Null
New-ItemProperty -Path $root -Name Disabled -PropertyType DWord -Value 0 -Force | Out-Null
New-ItemProperty -Path $root -Name SettingsChangeTime -PropertyType DWord `
    -Value ([int][double]::Parse((Get-Date -UFormat %s))) -Force | Out-Null
Write-Log "registro -> $root"

# 4) Ajustes por defecto (si el usuario ya los tiene, no se tocan).
$settings = "$root\Settings"
New-Item -Path $settings -Force | Out-Null
$defaults = [ordered]@{
    layouts        = '[2x2] grid:2x2; [DosColumnas] cols:50,50; [Tres] cols:33,34,33'
    color          = '#4f9cf0'
    highlightColor = '#bcdcff'
    excludedApps   = ''
}
foreach ($name in $defaults.Keys) {
    if (-not (Get-ItemProperty -Path $settings -Name $name -ErrorAction SilentlyContinue)) {
        New-ItemProperty -Path $settings -Name $name -PropertyType String -Value $defaults[$name] -Force | Out-Null
    }
}
$intDefaults = [ordered]@{ gap = 8; outerGap = 8; opacity = 35; dragToZone = 1; hotkeys = 1 }
foreach ($name in $intDefaults.Keys) {
    if (-not (Get-ItemProperty -Path $settings -Name $name -ErrorAction SilentlyContinue)) {
        New-ItemProperty -Path $settings -Name $name -PropertyType DWord -Value $intDefaults[$name] -Force | Out-Null
    }
}
Write-Log 'ajustes por defecto escritos'

# 5) Reiniciar Windhawk y explorer para que el motor cargue el mod.
$windhawk = Join-Path $env:ProgramFiles 'Windhawk\windhawk.exe'
if (Test-Path $windhawk) {
    Start-Process $windhawk -ArgumentList '-restart' -Wait
    Write-Log 'windhawk reiniciado'
}

Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 3
if (-not (Get-Process -Name explorer -ErrorAction SilentlyContinue)) {
    Start-Process explorer.exe
    Start-Sleep -Seconds 2
}
Write-Log 'explorer reiniciado'
Write-Log 'OK'
