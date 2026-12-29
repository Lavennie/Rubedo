@echo off
cd /d "%~dp0"
if not exist .venv\Scripts\python.exe (
    echo First start: setting things up, this takes a minute...
    py -3 -m venv .venv 2>nul || python -m venv .venv || goto :error
)
.venv\Scripts\python.exe -m pip install -q -r requirements.txt || goto :error
rem pythonw has no console, so this window closes as soon as the app is started
start "" ".venv\Scripts\pythonw.exe" main.py %*
exit /b 0
:error
echo.
echo Something went wrong. See the messages above.
pause
