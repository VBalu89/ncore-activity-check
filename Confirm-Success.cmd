@echo off
setlocal
title nCore Activity Check - Confirm Success
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Confirm-Success.ps1"
set "RC=%ERRORLEVEL%"
echo.
if not "%RC%"=="0" echo Confirmation reported an error. See the message above.
pause
exit /b %RC%
