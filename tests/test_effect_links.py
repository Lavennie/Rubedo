"""Effects applied to effects, sound reactive effects and the newer menu layout."""
import unittest

import cv2
import numpy as np
from PySide6.QtCore import Qt
from PySide6.QtTest import QTest
from PySide6.QtWidgets import QStyle, QStyleOptionViewItem

from test_app import app, picture, settle          # noqa: F401 (sets up Qt)

from rubedo import analysis, plugins
from rubedo.model import Layer, reaches, with_nested
from rubedo.render import Renderer
from still import still
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EFFECTS, ERRORS = plugins.discover(ROOT / "effects")


def make(effect_id, **values):
    layer = Layer(effect_id, effect_id, 5.0)
    for pid, value in values.items():
        layer.track(EFFECTS[effect_id].param(pid)).value = value
    return layer


def render(*layers, t=1.0):
    img = np.full((90, 160, 3), 60, np.uint8)
    img[20:50, 30:70] = (200, 40, 40)
    project = still(img)
    project.layers = list(layers)
    renderer = Renderer(EFFECTS)
    out = renderer.render(project, t)
    assert not renderer.errors, renderer.errors
    return out.astype(int), img.astype(int)


class OntoTest(unittest.TestCase):
    def test_only_what_the_lower_effect_added_is_changed(self):
        spot, inv = make("lens_flare"), make("invert")
        plain, img = render(spot)
        inv.targets = [spot.uid]
        both, _ = render(spot, inv)
        untouched = np.abs(plain - img).max(axis=2) == 0
        self.assertTrue(np.array_equal(both[untouched], img[untouched]))

    def test_inside_and_outside_split_the_picture(self):
        a, inv = make("spotlight"), make("invert")
        lit, img = render(a)
        inv.targets = [a.uid]
        inv.how = 1
        inside, _ = render(a, inv)
        inv.how = 2
        outside, _ = render(a, inv)
        inverted = 255 - lit
        self.assertTrue((np.abs(inside - lit) + np.abs(outside - lit) >= 0).all())
        self.assertLessEqual(np.abs((inside - lit) + (outside - lit) - (inverted - lit)).max(), 2)

    def test_nothing_happens_when_the_target_is_off_or_gone(self):
        a, inv = make("lens_flare"), make("invert")
        inv.targets = [a.uid]
        a.enabled = False
        out, img = render(a, inv)
        self.assertTrue(np.array_equal(out, img))
        out, img = render(inv)
        self.assertTrue(np.array_equal(out, img))

    def test_chains_cycles_and_saving(self):
        a, b, c = make("lens_flare"), make("blur"), make("invert")
        b.targets, c.targets = [a.uid], [b.uid]
        render(a, b, c)
        self.assertTrue(reaches([a, b, c], c, a))
        self.assertFalse(reaches([a, b, c], a, c))
        self.assertEqual(with_nested([a, b, c], [a]), [a, b, c])
        again = Layer.from_dict(c.to_dict())
        self.assertEqual((again.uid, again.targets), (c.uid, [b.uid]))
        self.assertNotEqual(c.copy().uid, c.uid)
        a.targets = [c.uid]                     # a broken file with a circle must not hang
        render(a, b, c)


class SoundTest(unittest.TestCase):
    def test_demo_beat_is_heard(self):
        heard = analysis.demo()
        self.assertGreater(len(heard.beat_times), 8)
        self.assertEqual(heard.picture(1.0).shape, (66, 256))
        self.assertGreater(heard.at(12.0)["beats"], heard.at(2.0)["beats"])

    def test_silence_is_quiet(self):
        quiet = analysis.Features(np.zeros((44100, 2), np.int16))
        self.assertEqual(quiet.at(0.5)["level"], 0.0)
        self.assertEqual(len(quiet.beat_times), 0)

    def test_sound_effects_move_and_any_effect_can_follow(self):
        a, _ = render(make("equalizer"), t=0.3)
        b, _ = render(make("equalizer"), t=1.6)
        self.assertGreater(np.abs(a - b).sum(), 0)
        steady, img = render(make("invert"), t=0.3)
        following, _ = render(make("invert", react=5), t=0.3)
        self.assertGreater(np.abs(steady - following).sum(), 0)


def click_checkbox(view, row, indent=0):
    item = view.item(row)
    option = QStyleOptionViewItem()
    option.rect = view.visualItemRect(item).adjusted(indent, 0, 0, 0)
    option.features = QStyleOptionViewItem.HasCheckIndicator
    box = view.style().subElementRect(QStyle.SE_ItemViewItemCheckIndicator, option, view)
    QTest.mouseClick(view.viewport(), Qt.LeftButton, pos=box.center())


class ListTest(unittest.TestCase):
    def test_nesting_in_the_window(self):
        from rubedo.ui.main_window import MainWindow
        w = MainWindow()
        import tempfile
        with tempfile.TemporaryDirectory() as tmp:
            path = str(Path(tmp) / "a.png")
            cv2.imwrite(path, picture())
            w.open_path(path)
            settle()
            for i in ("sparkles", "glow", "blur"):
                w.add_effect(i)
            settle()
            a, b, c = w.doc.project.layers
            w.doc.select(2)
            w.layers.nest_selected(0)
            settle()
            self.assertEqual(c.targets, [a.uid])
            self.assertEqual(w.doc.project.layers, [a, c, b])
            self.assertEqual(w.layers.describe(c)[0], 1)
            w.show()
            settle()
            click_checkbox(w.layers.list, 1, indent=18)             # where it is drawn: shifted right
            settle()
            self.assertFalse(c.enabled)
            click_checkbox(w.layers.list, 1, indent=18)
            settle()
            self.assertTrue(c.enabled)
            w.doc.select(0)
            w.layers.duplicate()
            self.assertEqual(len(w.doc.project.layers), 5)
            w.doc.step_history(-1)
            w.doc.select(0)
            w.layers.remove()
            self.assertEqual([l.effect_id for l in w.doc.project.layers], ["glow"])
            w.hide()


if __name__ == "__main__":
    unittest.main()
