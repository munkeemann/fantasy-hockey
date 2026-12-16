@echo off
rem Opens the design page with saving on: favourite sounds (the game plays them) and your answers. Needs Python 3.
title Frostbreak design page
set "P="
where py >nul 2>&1 && set "P=py -3"
if not defined P where python >nul 2>&1 && set "P=python"
if not defined P (
  echo Can't find Python 3. Get it from python.org, or open docs\design\index.html to read without saving.
  pause
  exit /b 1
)
%P% "%~dp0tools\design_server.py" %*
if errorlevel 1 pause
