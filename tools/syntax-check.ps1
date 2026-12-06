# Compiles the mod (no link) with Windhawk's own clang, to check for syntax and
# API errors without opening the Windhawk UI.
#
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File tools\syntax-check.ps1

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$source = Join-Path $root 'zone-snap.wh.cpp'
$compiler = Join-Path $env:ProgramFiles 'Windhawk\Compiler'
$clang = Join-Path $compiler 'bin\clang++.exe'
$buildDir = Join-Path $root 'build'

if (-not (Test-Path $clang)) { throw "Cannot find clang at $clang (is Windhawk installed?)" }

New-Item -ItemType Directory -Force -Path $buildDir | Out-Null
$obj = Join-Path $buildDir 'syntax.obj'

# Same flags as Windhawk's compile_flags.txt; they go into a response file
# because the quotes of the wide strings (-DWH_MOD_ID=L"...") are lost when
# passing through PowerShell, and a response file treats '\' as an escape, so
# paths use forward slashes.
$fwd = { param($p) $p -replace '\\', '/' }
$rsp = Join-Path $buildDir 'syntax.rsp'
@(
    '-x', 'c++', '-std=c++23', '-target', 'x86_64-w64-mingw32',
    '-DUNICODE', '-D_UNICODE', '-DWINVER=0x0A00', '-D_WIN32_WINNT=0x0A00',
    '-D_WIN32_IE=0x0A00', '-DNTDDI_VERSION=0x0A000008',
    '-D__USE_MINGW_ANSI_STDIO=0', '-DWH_MOD', '-DWH_EDITING',
    '-DWH_MOD_ID=L\"zone-snap\"', '-DWH_MOD_VERSION=L\"0.1.0\"',
    "-I`"$(& $fwd (Join-Path $compiler 'include'))`"", '-include', 'windhawk_api.h',
    '-Wno-pragma-pack', '-Wno-pragma-system-header-outside-header',
    '-c', "-o`"$(& $fwd $obj)`"", "`"$(& $fwd $source)`""
) | Set-Content -Path $rsp -Encoding ASCII

& $clang "@$rsp"
$code = $LASTEXITCODE
Remove-Item $rsp -Force -ErrorAction SilentlyContinue
exit $code
