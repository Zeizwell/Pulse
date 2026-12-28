@echo off
setlocal
set "SPG=%~dp0build\PULSE.SPG"
if not exist "%SPG%" call "%~dp0build.bat"
if not exist "%SPG%" exit /b 1
cd /d "%~dp0..\FT2\tools\unreal" || exit /b 1
if not exist Unreal.exe exit /b 1
if not exist Unreal_gs.ini exit /b 1
rem Full raster for B. Do not edit the shared FT2 settings.
set "PULSE_SD=%~dp0build\wc-pulse.img"
set "PULSE_INI=%~dp0build\unreal-pulse.ini"
powershell.exe -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop'; $enc=[Text.Encoding]::GetEncoding(28591); $src=[IO.File]::ReadAllText((Resolve-Path 'Unreal_gs.ini').Path,$enc); $ini=$src -replace '(?im)^Border=[0-9]+','Border=5'; if (Test-Path -LiteralPath $env:PULSE_SD) { $ini=[regex]::Replace($ini,'(?im)^SDCARD=[^\r\n]*',('SDCARD='+$env:PULSE_SD.Replace('$','$$'))) }; [IO.File]::WriteAllText($env:PULSE_INI,$ini,$enc)" || exit /b 1
if /i "%~1"=="--config-only" exit /b 0
start "" Unreal.exe -i "%PULSE_INI%" "%SPG%"
