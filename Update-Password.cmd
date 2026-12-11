@echo off
setlocal
title nCore Activity Check - Update Password
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Update-Password.ps1"
set "RC=%ERRORLEVEL%"
echo.
if not "%RC%"=="0" echo Password update reported an error. See the message above.
pause
exit /b %RC%
