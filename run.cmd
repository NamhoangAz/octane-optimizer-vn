@echo off
setlocal
cd /d "%~dp0"
echo.
echo  Octane Optimizer - bootstrap + takeover
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0OctaneSetup.ps1" %*
echo.
pause
