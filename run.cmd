@echo off
setlocal
cd /d "%~dp0"
echo.
echo  Octane Optimizer 1.30.1 - bootstrap
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0OctaneSetup.ps1"
echo.
pause
