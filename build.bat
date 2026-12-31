@echo off
setlocal
cd /d "%~dp0" || exit /b 1
if not defined SJASMPLUS set "SJASMPLUS=%~dp0..\FT2\tools\sjasmplus\sjasmplus.exe"
if not defined SPGBLD set "SPGBLD=%~dp0..\FT2\tools\spgbld\spgbld.exe"
if not exist build mkdir build
pushd drivers\fat32 || exit /b 1
if not exist build mkdir build
"%SJASMPLUS%" --nologo --inc=src --inc=include src/main.asm || exit /b 1
"%SJASMPLUS%" --nologo --inc=src --inc=include ports/sdzc.asm || exit /b 1
popd
"%SJASMPLUS%" --nologo --inc=. --sym=build/pulse.sym src/main.asm || exit /b 1
"%SJASMPLUS%" --nologo --inc=. src/view/panels.asm || exit /b 1
"%SJASMPLUS%" --nologo --inc=. --sym=build/view.sym src/view/main.asm || exit /b 1
"%SPGBLD%" -b spg.ini build/PULSE.SPG || exit /b 1
if not exist Pulse mkdir Pulse || exit /b 1
if not exist Pulse\PULSE.INI copy /y assets\PULSE.INI Pulse\PULSE.INI >nul || exit /b 1
copy /y build\PULSE.SPG Pulse\PULSE.SPG >nul || exit /b 1
if /i "%~1"=="--sync" goto sync
if /i "%~1"=="--unreal" goto sync
if /i not "%~1"=="--run" exit /b 0
set "XPECCY=%~dp0xpeccy-plus-2026.12.1-win-x64\xpeccy-plus.exe"
if not exist "%XPECCY%" (
    echo Missing "%XPECCY%"
    exit /b 1
)
powershell.exe -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop'; $ini=Get-Content -Raw spg.ini; if (!$ini.Contains('build/fatwork.bin')) {throw 'Missing fatwork block'}; $ini.Replace('build/fatwork.bin','build/fatwork-xpeccy.bin') | Set-Content -Encoding ASCII build/spg-xpeccy.ini" || exit /b 1
"%SPGBLD%" -b build/spg-xpeccy.ini build/PULSE-XPECCY.SPG || exit /b 1

:sync
python tools\sync_sd.py || exit /b 1
if /i "%~1"=="--sync" exit /b 0
if /i "%~1"=="--unreal" goto unreal
start "" "%XPECCY%" --machine evo-tsconf --sdcard "%~dp0build\wc-pulse.img" "%~dp0build\PULSE-XPECCY.SPG"
exit /b %errorlevel%

:unreal
call "%~dp0run-unreal.cmd"
exit /b %errorlevel%
