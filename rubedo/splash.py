"""Tells the loading screen (rubedo.pyw) how far the start has come. Does nothing without one."""
import os

_file = os.environ.get("RUBEDO_SPLASH", "")


def report(fraction, text):
    """Writes "fraction<tab>text" where the loading screen reads it."""
    if not _file:
        return
    try:
        with open(_file + ".new", "w", encoding="utf-8") as f:
            f.write(f"{fraction:.3f}\t{text}")
        os.replace(_file + ".new", _file)
    except OSError:          # being read this very moment: the next report will arrive
        pass


def done():
    global _file
    report(1.0, "done")
    _file = ""
