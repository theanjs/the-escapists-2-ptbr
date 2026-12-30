@echo off
setlocal EnableExtensions DisableDelayedExpansion
title The Escapists 2 - Instalar PT-BR
call "%~dp0scripts\Launch-PTBR.cmd" Install
set "result=%errorlevel%"
echo.
pause
exit /b %result%
