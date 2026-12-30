@echo off
setlocal EnableExtensions DisableDelayedExpansion
title The Escapists 2 - Instalar PT-BR
powershell.exe -NoLogo -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0scripts\Manage-PTBR.ps1" -Action Install
set "result=%errorlevel%"
echo.
pause
exit /b %result%
