"""Lets a double-click on a .rubedo file open it in Rubedo (Windows, for the current user only)."""
import sys
from pathlib import Path

from . import PROJECT_EXTS

KIND = "Rubedo.Project"
ROOT = Path(__file__).resolve().parent.parent


def command(root):
    """Rubedo.exe where it is there, else the loading screen with the app's own Python."""
    exe = root / "Rubedo.exe"
    if exe.is_file():
        return f'"{exe}" "%1"'
    return f'"{root / ".venv" / "Scripts" / "pythonw.exe"}" "{root / "rubedo.pyw"}" "%1"'


def register(root, winreg):
    def put(key, value):
        with winreg.CreateKey(winreg.HKEY_CURRENT_USER, "Software\\Classes\\" + key) as handle:
            winreg.SetValueEx(handle, "", 0, winreg.REG_SZ, value)

    for extension in PROJECT_EXTS:
        put(extension, KIND)
    put(KIND, "Rubedo project")
    put(KIND + "\\DefaultIcon", str(root / "rubedo" / "assets" / "icon.ico"))
    put(KIND + "\\shell\\open\\command", command(root))


def first_start(settings, root=ROOT):
    """Registers once for the folder Rubedo is in (again only if the folder was moved).
    Returns True when it did. Whatever is changed in Windows afterwards is left alone."""
    if not sys.platform.startswith("win") or settings["associated_folder"] == str(root):
        return False
    try:
        import ctypes
        import winreg
        register(root, winreg)
        ctypes.windll.shell32.SHChangeNotify(0x08000000, 0, None, None)      # refresh the icons
        settings["associated_folder"] = str(root)
        settings.save()
    except OSError:              # not allowed on this computer: Rubedo works without it
        return False
    return True
