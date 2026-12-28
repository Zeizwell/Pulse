@echo off
setlocal
cd /d "%~dp0.." || exit /b 1
call build.bat || exit /b 1
if defined PULSE_FTC_LIST (
    if not defined SJASMPLUS set "SJASMPLUS=..\FT2\tools\sjasmplus\sjasmplus.exe"
    call "%%SJASMPLUS%%" --nologo --inc=. tests/ft1_reference.asm || exit /b 1
)
if defined PULSE_COMPARE (
    if not defined SJASMPLUS set "SJASMPLUS=..\FT2\tools\sjasmplus\sjasmplus.exe"
    call "%%SJASMPLUS%%" --nologo --inc=. tests/pts_reference.asm || exit /b 1
)
if not defined Z80 set "Z80=..\FT2\schemes\PiCard3\src\GS\z80"
if not defined VSCMD_VER call "C:\Program Files (x86)\Microsoft Visual Studio\18\BuildTools\VC\Auxiliary\Build\vcvars64.bat" >nul
if not exist build\pico\platform mkdir build\pico\platform
echo #define __time_critical_func(x) x>build\pico\platform\sections.h
cl /nologo /wd4311 /O2 /utf-8 /Ibuild /I"%Z80%" tests\test.c "%Z80%\Z80.c" /Fo:build\ /Fe:build\test.exe || exit /b 1
build\test.exe %*
