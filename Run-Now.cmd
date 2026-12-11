@echo off
setlocal
title nCore Activity Check - Run Now
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Check.ps1" -Force
set "RC=%ERRORLEVEL%"
echo.
if not "%RC%"=="0" echo The check reported an error. See the message above.
pause
exit /b %RC%
