# Installs the mod into Windhawk without going through its UI.
#
# Windhawk has no CLI for installing mods, but it keeps everything it needs on
# disk and in the registry; this writes exactly the pieces its UI writes when it
# compiles a local mod (ModsSource + DLL + HKLM key).
#
# Needs administrator (ProgramData and HKLM). Launch it elevated with:
#
#   Start-Process powershell -Verb RunAs -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File','...\install-windhawk.ps1','-DllPath','...'
#
# To uninstall: tools\uninstall-windhawk.ps1

param(
    [Parameter(Mandatory = $true)][string]$DllPath,
    [string]$ModId = 'zone-snap',
    [string]$Version = '0.1.0',
    [string]$Include = 'windhawk.exe',
    # The source Windhawk shows in its editor defaults to the repository's file.
    [string]$SourcePath = '',
    # Forces the layouts setting (the first layout is the active one).
    [string]$Layouts = ''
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
        throw 'This script needs administrator (Windhawk lives in ProgramData and HKLM).'
    }
}

Assert-Admin

if (-not (Test-Path $DllPath)) { throw "The DLL does not exist: $DllPath" }

$programData = Join-Path $env:ProgramData 'Windhawk'
$modsDir = Join-Path $programData 'Engine\Mods\64'
$sourceDir = Join-Path $programData 'ModsSource'
$engineDir = Join-Path $programData 'Engine'
if (-not (Test-Path $modsDir)) { throw "Cannot find $modsDir (is Windhawk installed?)" }

$key = "local@$ModId"
$libraryName = "$key`_$Version`_$((Get-Random -Minimum 100000 -Maximum 999999)).dll"

# 1) The DLL the engine loads.
Copy-Item $DllPath (Join-Path $modsDir $libraryName) -Force
Write-Log "DLL -> $modsDir\$libraryName"

# 2) The source, so Windhawk shows it as an editable local mod.
New-Item -ItemType Directory -Force -Path $sourceDir | Out-Null
if ([string]::IsNullOrEmpty($SourcePath)) {
    $SourcePath = Join-Path (Split-Path -Parent $PSScriptRoot) "zone-snap.wh.cpp"
}
$source = $SourcePath
if (Test-Path $source) {
    Copy-Item $source (Join-Path $sourceDir "$key.wh.cpp") -Force
    Write-Log "source -> $sourceDir\$key.wh.cpp"
} else {
    Write-Log "WARNING: cannot find $source, installing the DLL only"
}

# 3) The registry key, with the same values the UI writes.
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
Write-Log "registry -> $root"

# 4) Default settings (if the user already has them, they are left alone).
$settings = "$root\Settings"
New-Item -Path $settings -Force | Out-Null
$defaults = [ordered]@{
    layouts        = '[2x2] grid:2x2; [TwoColumns] cols:50,50; [Three] cols:33,34,33'
    color          = '#4f9cf0'
    highlightColor = '#bcdcff'
    activation     = 'always'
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
if (-not [string]::IsNullOrEmpty($Layouts)) {
    New-ItemProperty -Path $settings -Name layouts -PropertyType String -Value $Layouts -Force | Out-Null
    Write-Log "layouts -> $Layouts"
}
Write-Log 'default settings written'

# 5) Restart Windhawk so the engine picks up the mod.
$windhawk = Join-Path $env:ProgramFiles 'Windhawk\windhawk.exe'
if (Test-Path $windhawk) {
    Start-Process $windhawk -ArgumentList '-restart' -Wait
    Write-Log 'windhawk restarted'
}

Write-Log 'OK'
