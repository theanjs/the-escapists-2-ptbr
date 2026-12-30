@echo off
setlocal EnableExtensions DisableDelayedExpansion
title The Escapists 2 - Remover PT-BR
powershell.exe -NoLogo -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0scripts\Manage-PTBR.ps1" -Action Uninstall
set "result=%errorlevel%"
echo.
pause
exit /b %result%
