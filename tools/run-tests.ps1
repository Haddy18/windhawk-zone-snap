# Compiles and runs the zone logic test.
#
# Uses Windhawk's clang, the compiler the mod really runs through, with
# WH_EDITING so that the Wh_* functions are inline stubs and nothing needs the
# engine.
#
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File tools\run-tests.ps1

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$source = Join-Path $root 'tests\zone-math.test.cpp'
$compiler = Join-Path $env:ProgramFiles 'Windhawk\Compiler'
$clang = Join-Path $compiler 'bin\clang++.exe'
$buildDir = Join-Path $root 'build'

if (-not (Test-Path $clang)) { throw "Cannot find clang at $clang (is Windhawk installed?)" }

New-Item -ItemType Directory -Force -Path $buildDir | Out-Null
$exe = Join-Path $buildDir 'zone-math-test.exe'
$rsp = Join-Path $buildDir 'tests.rsp'

$fwd = { param($p) $p -replace '\\', '/' }
@(
    '-x', 'c++', '-std=c++23', '-target', 'x86_64-w64-mingw32',
    '-DUNICODE', '-D_UNICODE', '-DWINVER=0x0A00', '-D_WIN32_WINNT=0x0A00',
    '-D_WIN32_IE=0x0A00', '-DNTDDI_VERSION=0x0A000008',
    '-D__USE_MINGW_ANSI_STDIO=0', '-DWH_MOD', '-DWH_EDITING',
    '-DWH_MOD_ID=L\"zone-snap\"', '-DWH_MOD_VERSION=L\"0.1.0\"',
    "-I`"$(& $fwd (Join-Path $compiler 'include'))`"", '-include', 'windhawk_api.h',
    '-Wno-pragma-pack', '-Wno-pragma-system-header-outside-header',
    # -static keeps the test runnable without the compiler's runtime DLLs.
    '-static', "-o`"$(& $fwd $exe)`"", "`"$(& $fwd $source)`"",
    '-lshell32', '-luser32', '-lgdi32', '-ldwmapi', '-lsetupapi', '-ladvapi32', '-luuid'
) | Set-Content -Path $rsp -Encoding ASCII

& $clang "@$rsp"
$built = $LASTEXITCODE
Remove-Item $rsp -Force -ErrorAction SilentlyContinue
if ($built -ne 0) { exit $built }

& $exe
exit $LASTEXITCODE
