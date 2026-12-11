@echo off
setlocal
title nCore Activity Check - Install
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Install.ps1"
set "RC=%ERRORLEVEL%"
echo.
if not "%RC%"=="0" echo Installation reported an error. See the message above.
pause
exit /b %RC%
