@echo off
setlocal
set "SPG=%~dp0build\PULSE.SPG"
if not exist "%SPG%" call "%~dp0build.bat"
if not exist "%SPG%" exit /b 1
cd /d "%~dp0..\FT2\tools\unreal" || exit /b 1
if not exist Unreal_gs.exe exit /b 1
start "" Unreal_gs.exe "%SPG%"
