# Compila y ejecuta la prueba de la logica de zonas.
#
# Uso:  powershell -NoProfile -ExecutionPolicy Bypass -File tools\run-tests.ps1

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$windhawkInclude = Join-Path $env:ProgramFiles 'Windhawk\Compiler\include'
$apiHeader = Join-Path $windhawkInclude 'windhawk_api.h'
$localInclude = Join-Path $PSScriptRoot 'windhawk-include'
$buildDir = Join-Path $root 'build'

if (-not (Test-Path $apiHeader)) {
    throw "No encuentro $apiHeader. Este script necesita Windhawk instalado."
}

New-Item -ItemType Directory -Force -Path $localInclude, $buildDir | Out-Null
Copy-Item $apiHeader $localInclude -Force

$vcvars = Get-ChildItem "${env:ProgramFiles(x86)}\Microsoft Visual Studio\*\*\VC\Auxiliary\Build\vcvars64.bat" |
    Select-Object -First 1 -ExpandProperty FullName
if (-not $vcvars) {
    throw 'No encuentro vcvars64.bat (Visual Studio Build Tools con C++).'
}

$exe = Join-Path $buildDir 'zone-math-test.exe'
$source = Join-Path $root 'tests\zone-math.test.cpp'
$bat = Join-Path $buildDir 'run-tests.bat'

@"
@echo off
call "$vcvars" >nul || exit /b 1
cl /nologo /std:c++17 /EHsc /W3 /permissive- /DUNICODE /D_UNICODE /DWIN32_LEAN_AND_MEAN /DWH_MOD /DWH_EDITING /DWINVER=0x0A00 /D_WIN32_WINNT=0x0A00 /I"$localInclude" /Fe:"$exe" "$source" /link /SUBSYSTEM:CONSOLE user32.lib gdi32.lib
if errorlevel 1 exit /b 1
"$exe"
exit /b %ERRORLEVEL%
"@ | Set-Content -Path $bat -Encoding ASCII

& cmd /c "`"$bat`""
$code = $LASTEXITCODE
Remove-Item $bat -Force
exit $code
