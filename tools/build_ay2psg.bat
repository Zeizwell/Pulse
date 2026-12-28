@echo off
setlocal
cd /d "%~dp0.."
if not defined VSCMD_VER call "C:\Program Files (x86)\Microsoft Visual Studio\18\BuildTools\VC\Auxiliary\Build\vcvars64.bat" || exit /b 1
if not defined PICARD_BACKEND for /d %%D in (..\PICARD-MUSICA-*) do if exist "%%D\backend\core\chiptune\ayemul.cpp" set "PICARD_BACKEND=%%D\backend"
if not defined PICARD_BACKEND exit /b 2
if not exist build mkdir build
cl /nologo /std:c++17 /utf-8 /EHsc /openmp /O2 /I"%PICARD_BACKEND%" tools\ay2psg.cpp "%PICARD_BACKEND%\core\chiptune\ayemul.cpp" "%PICARD_BACKEND%\core\cpu\z80.cpp" /Fo:build\ /Fe:build\ay2psg.exe
exit /b %errorlevel%
