@echo off
setlocal
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-TubeFetch.ps1"
if errorlevel 1 (
    echo.
    echo TubeFetch could not start. Read the error above, then press any key to close this window.
    pause >nul
)
