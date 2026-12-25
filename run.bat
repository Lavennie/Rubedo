@echo off
cd /d "%~dp0"
if not exist .venv\Scripts\python.exe (
    py -3 -m venv .venv 2>nul || python -m venv .venv || goto :error
)
.venv\Scripts\python.exe -m pip install -q -r requirements.txt || goto :error
.venv\Scripts\python.exe main.py || goto :error
exit /b 0
:error
echo.
echo Something went wrong. See the messages above.
pause
