@echo off
setlocal EnableExtensions DisableDelayedExpansion
title The Escapists 2 - Remover PT-BR
call "%~dp0scripts\Launch-PTBR.cmd" Uninstall
set "result=%errorlevel%"
echo.
pause
exit /b %result%
