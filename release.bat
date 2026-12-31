@echo off
rem Packs the files of a release into dist\Rubedo-<version>.zip. Asks for the version.
cd /d "%~dp0"
set "PY=python"
where py >nul 2>nul && set "PY=py -3"
%PY% release.py %*
pause
