@echo off
cd /d "%~dp0"
rem rubedo.pyw shows the loading screen and sets everything up, without this console window.
where pyw >nul 2>nul && goto :launcher
where pythonw >nul 2>nul && goto :plain
if exist .venv\Scripts\pythonw.exe goto :own
echo Python was not found. Install 64-bit Python 3.10 or newer from python.org and try again.
pause
exit /b 1
:launcher
start "" pyw -3 rubedo.pyw %*
exit /b 0
:plain
start "" pythonw rubedo.pyw %*
exit /b 0
:own
start "" .venv\Scripts\pythonw.exe rubedo.pyw %*
exit /b 0
