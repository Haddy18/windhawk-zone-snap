# Compila el mod con MSVC para comprobar que no hay errores de sintaxis ni de API.
#
# Windhawk compila el mod con su propio compilador, pero este script permite
# verificar el codigo en local sin abrir la interfaz de Windhawk. Usa la
# cabecera windhawk_api.h QUE TRAE WINDDHAWK (copiada tal cual) y define
# WH_EDITING, que es el modo en el que las funciones Wh_* son stubs inline.
#
# Uso:  powershell -NoProfile -ExecutionPolicy Bypass -File tools\syntax-check.ps1

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$source = Join-Path $root 'zone-snap.wh.cpp'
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

$obj = Join-Path $buildDir 'zone-snap.obj'
$stamp = Get-Date -Format 'yyyyMMddHHmmss'
$bat = Join-Path $buildDir "compile-$stamp.bat"

@"
@echo off
call "$vcvars" >nul || exit /b 1
cl /nologo /c /std:c++17 /EHsc /W3 /permissive- /DUNICODE /D_UNICODE /DWIN32_LEAN_AND_MEAN /DWH_MOD /DWH_EDITING /DWINVER=0x0A00 /D_WIN32_WINNT=0x0A00 /I"$localInclude" /Fo:"$obj" "$source"
exit /b %ERRORLEVEL%
"@ | Set-Content -Path $bat -Encoding ASCII

& cmd /c "`"$bat`""
$code = $LASTEXITCODE
Remove-Item $bat -Force
exit $code
