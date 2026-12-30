import os
import sys
import traceback
from pathlib import Path


def start():
    """Runs the app. Without a console (rubedo.bat uses pythonw), problems go to a log file and a box."""
    log = None
    if sys.stderr is None or sys.stdout is None:
        folder = Path(__file__).resolve().parent / "userdata"
        try:
            folder.mkdir(exist_ok=True)
            log = folder / "log.txt"
            sys.stdout = sys.stderr = open(log, "w", encoding="utf-8", buffering=1)
        except OSError:
            log = None
            sys.stdout = sys.stderr = open(os.devnull, "w")
    try:
        from rubedo.ui.main_window import run
        return run(sys.argv)
    except Exception as e:
        traceback.print_exc()
        try:
            from rubedo import splash
            splash.done()           # close the loading screen, so the message is not behind it
        except Exception:
            pass
        if sys.platform.startswith("win"):
            import ctypes
            where = f"\n\nDetails: {log}" if log else ""
            ctypes.windll.user32.MessageBoxW(None, f"{type(e).__name__}: {e}{where}",
                                             "Rubedo could not run", 0x10)
        return 1


if __name__ == "__main__":
    sys.exit(start())
