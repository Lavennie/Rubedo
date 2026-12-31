@echo off
rem Updates Rubedo to the newest release. See update.py for what it keeps.
cd /d "%~dp0"
set "PY=python"
where py >nul 2>nul && set "PY=py -3"
rem one line, so that this file may be replaced while it runs
%PY% update.py %* & pause & exit /b
