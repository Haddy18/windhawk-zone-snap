# Compila el DLL real del mod, con el mismo toolchain y la misma libreria
# (windhawk.lib) que usa Windhawk al pulsar Compile.
#
# Uso:  powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-dll.ps1

param(
    [string]$OutName = 'local@zone-snap_0.1.0_1.dll'
)

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$source = Join-Path $root 'zone-snap.wh.cpp'
$compiler = Join-Path $env:ProgramFiles 'Windhawk\Compiler'
$clang = Join-Path $compiler 'bin\clang++.exe'
$engineRoot = Join-Path $env:ProgramFiles 'Windhawk\Engine'

if (-not (Test-Path $clang)) { throw "No encuentro clang en $clang (¿Windhawk instalado?)" }

$engine = Get-ChildItem $engineRoot -Directory -ErrorAction SilentlyContinue |
    Sort-Object Name -Descending | Select-Object -First 1
if (-not $engine) { throw "No encuentro la carpeta del motor en $engineRoot" }
$libDir = Join-Path $engine.FullName '64'
if (-not (Test-Path (Join-Path $libDir 'windhawk.lib'))) { throw "No encuentro windhawk.lib en $libDir" }

$buildDir = Join-Path $root 'build'
New-Item -ItemType Directory -Force -Path $buildDir | Out-Null
$out = Join-Path $buildDir $OutName

# Mismos flags que compile_flags.txt de Windhawk, sin WH_EDITING (esa define
# convierte la API en stubs) y con la version/id que el motor espera.
# Van en un archivo de respuesta porque las comillas de las cadenas anchas
# (-DWH_MOD_ID=L"...") se pierden al pasar por PowerShell.
$rsp = Join-Path $buildDir 'clang.rsp'
# Un archivo de respuesta de clang trata '\' como escape, asi que las rutas van
# con barras normales.
$fwd = { param($p) $p -replace '\\', '/' }
$includeDir = & $fwd (Join-Path $compiler 'include')
$libPath = & $fwd $libDir
$srcPath = & $fwd $source
$outPath = & $fwd $out
@(
    '-x', 'c++', '-std=c++23', '-target', 'x86_64-w64-mingw32',
    '-DUNICODE', '-D_UNICODE', '-DWINVER=0x0A00', '-D_WIN32_WINNT=0x0A00',
    '-D_WIN32_IE=0x0A00', '-DNTDDI_VERSION=0x0A000008',
    '-D__USE_MINGW_ANSI_STDIO=0', '-DWH_MOD',
    '-DWH_MOD_ID=L\"zone-snap\"', '-DWH_MOD_VERSION=L\"0.1.0\"',
    "-I`"$includeDir`"", '-include', 'windhawk_api.h',
    '-Wno-pragma-pack', '-O2',
    '-shared', "-o`"$outPath`"", "`"$srcPath`"",
    "-L`"$libPath`"", '-lwindhawk', '-lgdi32', '-luser32'
) | Set-Content -Path $rsp -Encoding ASCII

& $clang "@$rsp"
if ($LASTEXITCODE -ne 0) { throw "clang fallo con $LASTEXITCODE" }
Write-Host "DLL: $out ($([math]::Round((Get-Item $out).Length / 1KB)) KB)"
