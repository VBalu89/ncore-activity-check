@echo off
setlocal
title nCore Activity Check - Uninstall
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Uninstall.ps1"
set "RC=%ERRORLEVEL%"
echo.
if not "%RC%"=="0" echo Uninstallation reported an error. See the message above.
pause
exit /b %RC%
