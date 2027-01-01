"""Opening .rubedo files by double-clicking them (the Windows registry is stood in for)."""
import contextlib
import tempfile
import unittest
from pathlib import Path
from unittest import mock

import test_effect_links  # noqa: F401  (puts the app on the path before rubedo is imported)

from rubedo import association
from rubedo.store import Settings


class Registry:
    HKEY_CURRENT_USER, REG_SZ = "HKCU", 1

    def __init__(self):
        self.values = {}

    @contextlib.contextmanager
    def CreateKey(self, _, key):
        yield key

    def SetValueEx(self, key, name, _, kind, value):
        self.values[key.removeprefix("Software\\Classes\\")] = value


class AssociationTest(unittest.TestCase):
    def test_what_is_written(self):
        with tempfile.TemporaryDirectory() as tmp:
            root, registry = Path(tmp), Registry()
            (root / "Rubedo.exe").write_bytes(b"x")
            association.register(root, registry)
            self.assertEqual(registry.values[".rubedo"], "Rubedo.Project")
            self.assertEqual(registry.values["Rubedo.Project\\shell\\open\\command"],
                             f'"{root / "Rubedo.exe"}" "%1"')
            (root / "Rubedo.exe").unlink()
            self.assertIn("rubedo.pyw", association.command(root))

    def test_only_the_first_time_and_after_a_move(self):
        registry = Registry()
        windows = mock.MagicMock()
        with tempfile.TemporaryDirectory() as tmp, mock.patch("sys.platform", "win32"), \
                mock.patch.dict("sys.modules", {"winreg": registry, "ctypes": windows}):
            settings = Settings(tmp)
            self.assertTrue(association.first_start(settings, Path("C:/Rubedo")))
            self.assertFalse(association.first_start(Settings(tmp), Path("C:/Rubedo")))
            self.assertTrue(association.first_start(Settings(tmp), Path("D:/Moved")))

    def test_nothing_happens_elsewhere(self):
        with tempfile.TemporaryDirectory() as tmp, mock.patch("sys.platform", "linux"):
            self.assertFalse(association.first_start(Settings(tmp)))


if __name__ == "__main__":
    unittest.main()
