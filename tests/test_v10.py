"""The loading screen's steps (rubedo.pyw), tried without a window."""
import importlib.machinery
import importlib.util
import os
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def load():
    loader = importlib.machinery.SourceFileLoader("rubedo_launcher", str(ROOT / "rubedo.pyw"))
    module = importlib.util.module_from_spec(importlib.util.spec_from_loader(loader.name, loader))
    loader.exec_module(module)
    return module


launcher = load()


class Ready(launcher.Starter):
    """Pretends the environment exists and uses this Python to start a tiny stand-in app."""

    def venv_works(self):
        return True

    def installed(self):
        return True

    def venv_python(self, windowless=False):
        return Path(sys.executable)


def start(main_py):
    with tempfile.TemporaryDirectory() as folder:
        (Path(folder) / "main.py").write_text(main_py, encoding="utf-8")
        seen = []
        Ready(lambda *m: seen.append(m), root=folder).run()
    return seen


class LoadingScreen(unittest.TestCase):
    def test_reports_reach_the_screen(self):
        seen = start(f"import sys, time\nsys.path.insert(0, {str(ROOT)!r})\nfrom rubedo import splash\n"
                     "splash.report(0.5, 'Loading effect: Rain')\ntime.sleep(0.6)\nsplash.done()\n"
                     "time.sleep(0.3)\n")
        self.assertIn(("progress", 0.5, "Loading effect: Rain"), seen)
        self.assertEqual(seen[-1][0], "done")
        fractions = [m[1] for m in seen]
        self.assertEqual(fractions, sorted(fractions))

    def test_a_crash_is_shown(self):
        seen = start("import sys\nsys.exit(3)\n")
        self.assertEqual(seen[-1][0], "error")
        self.assertIn("code 3", seen[-1][2])

    def test_marker_follows_requirements(self):
        with tempfile.TemporaryDirectory() as folder:
            (Path(folder) / "requirements.txt").write_text("numpy>=1\n# note\nmoderngl>=5\n")
            s = launcher.Starter(lambda *m: None, root=folder)
            self.assertFalse(s.installed())
            s.venv.mkdir()
            s.marker.write_text("\n".join(s.requirements()))
            self.assertTrue(s.installed())
            (Path(folder) / "requirements.txt").write_text("numpy>=2\n")
            self.assertFalse(s.installed())

    def test_picture_scaling(self):
        for width in (480, 960, 1024, 512, 2048, 300):
            z, s = launcher.picture_factors(width, 480)
            self.assertLess(abs(width * z / s - 480), 40, width)


if __name__ == "__main__":
    unittest.main()
