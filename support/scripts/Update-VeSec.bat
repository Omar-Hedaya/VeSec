@echo off
setlocal EnableExtensions

rem Resolve installation directory (strip trailing backslash)
set "SCRIPT_DIR=%~dp0"
if "%SCRIPT_DIR:~-1%"=="\" set "SCRIPT_DIR=%SCRIPT_DIR:~0,-1%"

rem Self-elevate via UAC if not already running as Administrator
net session >nul 2>&1
if %errorlevel% neq 0 (
    set "BAT_SELF=%~f0"
    powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath $env:BAT_SELF -Verb RunAs"
    if %errorlevel% neq 0 (
        echo ERROR: Administrator permission ^(UAC^) is required to update VeSec.
        pause
        exit /b 1
    )
    exit /b 0
)

set "UPDATER_SCRIPT=%SCRIPT_DIR%\vesec-updater.ps1"
if not exist "%UPDATER_SCRIPT%" (
    echo ERROR: Could not find vesec-updater.ps1 in "%SCRIPT_DIR%".
    pause
    exit /b 1
)

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%UPDATER_SCRIPT%" -InstallDir "%SCRIPT_DIR%"
exit /b %errorlevel%
