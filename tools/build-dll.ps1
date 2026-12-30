# Builds the real DLL of the mod, with the same toolchain and the same library
# (windhawk.lib) that Windhawk uses when Compile is pressed.
#
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-dll.ps1

param(
    [string]$OutName = 'local@zone-snap_0.1.0_1.dll'
)

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$source = Join-Path $root 'zone-snap.wh.cpp'
$compiler = Join-Path $env:ProgramFiles 'Windhawk\Compiler'
$clang = Join-Path $compiler 'bin\clang++.exe'
$engineRoot = Join-Path $env:ProgramFiles 'Windhawk\Engine'

if (-not (Test-Path $clang)) { throw "Cannot find clang at $clang (is Windhawk installed?)" }

$engine = Get-ChildItem $engineRoot -Directory -ErrorAction SilentlyContinue |
    Sort-Object Name -Descending | Select-Object -First 1
if (-not $engine) { throw "Cannot find the engine folder in $engineRoot" }
$libDir = Join-Path $engine.FullName '64'
if (-not (Test-Path (Join-Path $libDir 'windhawk.lib'))) { throw "Cannot find windhawk.lib in $libDir" }

$buildDir = Join-Path $root 'build'
New-Item -ItemType Directory -Force -Path $buildDir | Out-Null
$out = Join-Path $buildDir $OutName

# Same flags as Windhawk's compile_flags.txt, without WH_EDITING (that define
# turns the API into stubs) and with the version/id the engine expects. They go
# into a response file because the quotes of the wide strings
# (-DWH_MOD_ID=L"...") are lost when passing through PowerShell.
$rsp = Join-Path $buildDir 'clang.rsp'
# A clang response file treats '\' as an escape, so paths use forward slashes.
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
    "-L`"$libPath`"", '-lwindhawk', '-lgdi32', '-luser32', '-ldwmapi', '-lsetupapi', '-ladvapi32', '-luuid'
) | Set-Content -Path $rsp -Encoding ASCII

& $clang "@$rsp"
if ($LASTEXITCODE -ne 0) { throw "clang failed with $LASTEXITCODE" }
Write-Host "DLL: $out ($([math]::Round((Get-Item $out).Length / 1KB)) KB)"
