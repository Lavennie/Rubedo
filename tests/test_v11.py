"""Themes built on other themes, new defaults, remembered folders and recent files."""
import json
import os
import tempfile
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")

from PySide6.QtGui import QColor, QImage
from PySide6.QtWidgets import QApplication

app = QApplication.instance() or QApplication([])

from rubedo import themes, store


class Themes(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        themes.set_folder(self.tmp.name)

    def tearDown(self):
        themes.use(themes.load("Dark"))
        self.tmp.cleanup()

    def test_every_builtin_loads_with_all_colors_and_pictures(self):
        for name in themes.BUILTIN:
            theme = themes.load(name)
            self.assertEqual(set(theme["colors"]), set(themes.COLOR_NAMES), name)
            themes.use(theme)
            for role in theme["images"]:
                self.assertTrue(Path(themes.image_path(role)).is_file(), (name, role))

    def test_variant_keeps_only_its_changes(self):
        themes.save({"name": "Mine", "base": "Graphite", "colors": {"accent": "#ff0000"}, "images": {},
                     "shift": {"hue": 120, "saturation": 100, "brightness": 100}})
        mine, base = themes.load("Mine"), themes.load("Graphite")
        self.assertEqual(mine["colors"]["accent"], "#ff0000")             # own colors are not shifted
        self.assertEqual(mine["colors"]["window"], themes.shift_color(base["colors"]["window"],
                                                                      themes.spec("Mine")["shift"]))
        turn = QColor(mine["colors"]["button"]).hsvHue() - QColor(base["colors"]["button"]).hsvHue()
        self.assertAlmostEqual(turn % 360, 120, delta=3)
        self.assertEqual(list(themes.spec("Mine")["colors"]), ["accent"])

    def test_pictures_are_shifted_too(self):
        themes.save({"name": "Pink slime", "base": "Slime", "colors": {}, "images": {},
                     "shift": {"hue": -150, "saturation": 100, "brightness": 100}})
        colors = []
        for name in ("Slime", "Pink slime"):
            themes.use(themes.load(name))
            colors.append(QImage(themes.image_path("effect_icon")).pixelColor(32, 48).hsvHue())
        self.assertGreater(abs(colors[0] - colors[1]), 60)

    def test_deleting_a_base_keeps_the_look_and_loops_end(self):
        themes.save({"name": "A", "base": "Dark", "colors": {"window": "#102030"}, "images": {}})
        themes.save({"name": "B", "base": "A", "colors": {}, "images": {}})
        themes.delete("A")
        self.assertEqual(themes.load("B")["colors"]["window"], "#102030")
        for name, base in (("C", "D"), ("D", "C")):
            themes.save({"name": name, "base": base, "colors": {}, "images": {}})
        self.assertEqual(set(themes.load("C")["colors"]), set(themes.COLOR_NAMES))

    def test_choosing_a_base_keeps_only_differences(self):
        own = themes.standalone(themes.spec("Graphite"))
        own["name"], own["colors"]["accent"] = "E", "#123456"
        self.assertEqual(themes.on_base(own, "Graphite")["colors"], {"accent": "#123456"})

    def test_old_name(self):
        self.assertEqual(themes.load("Lavender")["name"], "Amethyst")


class DropDowns(unittest.TestCase):
    def test_only_the_marked_end_takes_the_wheel(self):
        from PySide6.QtCore import QPoint, QPointF, Qt
        from PySide6.QtGui import QWheelEvent
        from rubedo.ui.widgets import WheelCombo
        combo = WheelCombo()
        combo.addItems(["a", "b", "c"])
        combo.resize(200, 26)

        def roll(x):
            at = QPointF(x, 13)
            QApplication.sendEvent(combo, QWheelEvent(at, at, QPoint(), QPoint(0, -120), Qt.NoButton,
                                                      Qt.NoModifier, Qt.NoScrollPhase, False))
            return combo.currentIndex()

        self.assertEqual(roll(20), 0)
        self.assertEqual(roll(190), 1)


class Settings(unittest.TestCase):
    def test_old_defaults_follow_but_choices_stay(self):
        with tempfile.TemporaryDirectory() as folder:
            file = Path(folder) / "settings.json"
            file.write_text(json.dumps({"text_size": 10, "favorites": store.OLD_FAVORITES}))
            s = store.Settings(folder)
            self.assertEqual(s["text_size"], 11)
            self.assertEqual(s["favorites"], store.DEFAULTS["favorites"])
            file.write_text(json.dumps({"text_size": 13, "favorites": []}))
            s = store.Settings(folder)
            self.assertEqual((s["text_size"], s["favorites"]), (13, []))

    def test_folders_and_recent(self):
        with tempfile.TemporaryDirectory() as folder:
            s = store.Settings(folder)
            self.assertEqual(s.folder_for("export", "a.mp4"), "a.mp4")
            s.used("export", Path(folder) / "out.mp4")
            self.assertEqual(Path(store.Settings(folder).folder_for("export", "a.mp4")),
                             Path(folder).resolve() / "a.mp4")
            for name in ("1", "2", "3", "1"):
                s.add_recent(Path(folder) / name)
            s["recent_count"] = 2
            self.assertEqual([Path(p).name for p in s.recent()], ["1", "3"])
            s["recent_count"] = 0
            self.assertEqual(s.recent(), [])

    def test_default_favorites_exist(self):
        root = Path(__file__).resolve().parent.parent
        for group in store.DEFAULTS["favorites"]:
            for effect in group["effects"]:
                self.assertTrue((root / "effects" / effect / "effect.json").is_file(), effect)


if __name__ == "__main__":
    unittest.main()
