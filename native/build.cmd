@echo off
setlocal
cd /d "%~dp0"
if defined VSCMD_VER goto ready
set "FINDER=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
for /f "usebackq tokens=*" %%i in (`"%FINDER%" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do set "VC=%%i"
if not defined VC exit /b 1
call "%VC%\VC\Auxiliary\Build\vcvars64.bat"
if errorlevel 1 exit /b 1
:ready
if not exist "..\game\bin" mkdir "..\game\bin"
cl.exe /nologo /W4 /wd4191 /O2 /MT /std:c++17 /EHsc /utf-8 /LD wheel.cpp /link /INCREMENTAL:NO /Brepro /OUT:..\game\bin\RotkammLenkrad.dll /IMPLIB:wheel.lib dinput8.lib dxguid.lib user32.lib
if errorlevel 1 exit /b 1
cl.exe /nologo /W4 /O2 /MT /std:c++17 /EHsc /utf-8 checks.cpp /link /INCREMENTAL:NO /OUT:checks.exe dinput8.lib dxguid.lib user32.lib
if errorlevel 1 exit /b 1
checks.exe
if errorlevel 1 exit /b 1
cl.exe /nologo /W4 /O2 /MT /std:c++17 /EHsc /utf-8 discovery_test.cpp /link /INCREMENTAL:NO /OUT:discovery_test.exe dinput8.lib dxguid.lib user32.lib
if errorlevel 1 exit /b 1
discovery_test.exe
if errorlevel 1 exit /b 1
cl.exe /nologo /W4 /O2 /MT /std:c++17 /EHsc /utf-8 room_checks.cpp /link /INCREMENTAL:NO /OUT:room_checks.exe
if errorlevel 1 exit /b 1
room_checks.exe
exit /b %errorlevel%

