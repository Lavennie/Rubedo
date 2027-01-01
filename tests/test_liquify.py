"""Liquify strokes with keyframes: what happens between them, and editing them in the window."""
import os
import unittest
import zipfile
import json
from types import SimpleNamespace

import numpy as np
from PySide6.QtCore import Qt, QEvent, QPoint
from PySide6.QtGui import QMouseEvent
from PySide6.QtWidgets import QApplication

import test_features                 # the module, so its tests are not run a second time
from test_features import drag

from rubedo import liquify
from rubedo.curves import PaintKey, Range
from rubedo.model import Layer, Project
from test_effect_links import EFFECTS
from rubedo.ui import commands, keyops

ASPECT = 16 / 9


def dab(tool="bloat", x=0.5, y=0.5, r=0.12, dx=0.0, dy=0.0):
    return {"tool": tool, "x": x, "y": y, "dx": dx, "dy": dy, "r": r, "s": 1.0}


def mouse(widget, kind, at, button, held):
    QApplication.sendEvent(widget, QMouseEvent(kind, at, widget.mapToGlobal(at), button, held, Qt.NoModifier))


def turn(overlay, delta):
    """Ctrl + wheel over an empty part of the picture."""
    at = overlay.screen(0.05, 0.05)
    overlay.wheel(SimpleNamespace(angleDelta=lambda: QPoint(0, delta), position=lambda: at,
                                  modifiers=lambda: Qt.ControlModifier))


def centre(field):
    strength = np.hypot(field[..., 0] * ASPECT, field[..., 1])
    ys, xs = np.nonzero(strength > 1e-5)
    return np.average(xs, weights=strength[ys, xs]) / field.shape[1]


class BlendTest(unittest.TestCase):
    def test_a_moved_bulge_travels(self):
        keys = [PaintKey(0, [dab(x=0.25)], easing="linear", path="straight"),
                PaintKey(2, [dab(x=0.75)])]
        for fraction, x in ((0.25, 0.375), (0.5, 0.5), (0.75, 0.625)):
            self.assertAlmostEqual(centre(liquify.between(keys, 0, fraction, ASPECT)), x, delta=0.01)
        for end, key in ((0.0, keys[0]), (1.0, keys[1])):
            self.assertTrue(np.allclose(liquify.between(keys, 0, end, ASPECT),
                                        liquify.field(key.v, None, ASPECT), atol=1e-6))
        self.assertEqual(len(liquify.travel_lines(keys, ASPECT)), 1)

    def test_strokes_added_on_top_grow_where_they_are(self):
        first = [dab(x=0.25)]
        keys = [PaintKey(0, first, easing="linear"), PaintKey(2, first + [dab(x=0.75)])]
        half = liquify.between(keys, 0, 0.5, ASPECT)
        full = liquify.field(keys[1].v, None, ASPECT)
        w = half.shape[1]
        self.assertTrue(np.allclose(half[:, :w // 2], full[:, :w // 2]))       # untouched part stays
        self.assertTrue(np.allclose(half[:, w // 2:], full[:, w // 2:] / 2))   # the new one is half there
        self.assertEqual(liquify.travel_lines(keys, ASPECT), [])

    def test_speed_and_change(self):
        param = EFFECTS["liquify"].param("warp")
        layer = Layer("liquify", "Liquify", 4.0)
        layer.track(param).keys = [PaintKey(0, [dab(x=0.25)], easing="ease_in", path="straight"),
                                   PaintKey(2, [dab(x=0.75)])]
        self.assertAlmostEqual(centre(layer.value(param, 1.0).field(ASPECT)), 0.375, delta=0.01)
        layer.track(param).keys[0].transition = "teleport"
        self.assertIs(layer.value(param, 1.0), layer.track(param).keys[0].v)
        self.assertIs(layer.value(param, 3.0), layer.track(param).keys[1].v)
        layer.track(param).keys[0].transition = "shift"
        layer.track(param).loops = [Range(0, 4, True, 2.0, True)]        # there and back again
        self.assertEqual(layer.value(param, 2.0), [dab(x=0.75)])
        self.assertAlmostEqual(centre(layer.value(param, 3.0).field(ASPECT)), 0.375, delta=0.01)


class WindowTest(unittest.TestCase):
    tearDown, add = test_features.Interaction.tearDown, test_features.Interaction.add

    def setUp(self):
        test_features.Interaction.setUp(self)
        self.add("liquify")
        self.param = self.doc.effect.param("warp")
        self.row = next(r for r in self.w.props.rows if r.param.id == "warp")
        self.overlay = self.canvas.overlay
        self.overlay.warp_tool = "bloat"

    def keys(self):
        return self.doc.layer.track(self.param).keys

    def dab_at(self, x, y=0.5):
        at = self.overlay.screen(x, y)
        drag(self.canvas, at, at, steps=2)

    def picture(self, t):
        return self.canvas.renderer.render(self.doc.project, t).astype(int)

    def animate(self):
        """A bulge on the left at 0 s, moved to the right at 2 s."""
        self.dab_at(0.25)
        self.row.add_paint_key()
        self.doc.set_time(2.0)
        self.row.trim(0)
        self.dab_at(0.75)

    def test_painting_an_animated_liquify_adds_keyframes(self):
        self.dab_at(0.25)
        self.assertEqual(self.keys(), [])
        self.doc.set_time(1.0)
        self.dab_at(0.3)
        self.assertEqual(self.keys(), [])                 # not animated: one set of strokes
        self.assertEqual(len(self.doc.layer.track(self.param).value), 2)
        self.doc.set_time(0.0)
        self.row.add_paint_key()
        self.assertEqual([k.t for k in self.keys()], [0.0])
        self.doc.set_time(2.0)
        self.dab_at(0.75)
        self.assertEqual([(k.t, len(k.v)) for k in self.keys()], [(0.0, 2), (2.0, 3)])
        self.assertIn("2 keyframe", self.row.animation.text())

    def test_the_picture_changes_between_keyframes(self):
        self.animate()
        self.assertEqual([len(k.v) for k in self.keys()], [1, 1])
        first, middle, last = self.picture(0.0), self.picture(1.0), self.picture(2.0)
        self.assertEqual(self.canvas.renderer.errors, {})
        for a, b in ((first, middle), (middle, last), (first, last)):
            self.assertGreater(np.abs(a - b).sum(), 0)
        self.canvas.grab()                                # draws the travel line

    def test_adding_a_keyframe_in_between_keeps_the_picture(self):
        self.animate()
        before = self.picture(1.0)
        self.doc.set_time(1.0)
        self.row.refresh()
        self.assertIn("Between", self.row.info.text())
        self.row.add_paint_key()
        key = self.keys()[1]
        self.assertEqual((len(self.keys()), key.t, key.v), (3, 1.0, []))
        self.assertIsNotNone(key.base)
        self.assertLessEqual(np.abs(self.picture(1.0) - before).max(), 1)
        self.dab_at(0.5, 0.2)                             # and can be painted on further
        self.assertEqual(len(self.keys()[1].v), 1)
        self.assertGreater(np.abs(self.picture(1.0) - before).sum(), 0)

        path = os.path.join(self.tmp.name, "p.rubedo")
        self.doc.project.save(path)
        with zipfile.ZipFile(path) as z:
            self.assertEqual(json.loads(z.read("project.json"))["format"], 2)
        again = Project.load(path)
        loaded = again.layers[0].track(self.param).keys
        self.assertEqual([k.v for k in loaded], [k.v for k in self.keys()])
        self.assertTrue(np.array_equal(loaded[1].base, self.keys()[1].base))
        for t in (0.5, 1.0, 1.5):
            self.assertTrue(np.array_equal(self.canvas.renderer.render(again, t), self.picture(t)))

        self.doc.keys = [(self.doc.layer, "warp", self.keys()[0]), (self.doc.layer, "warp", self.keys()[2])]
        keyops.delete(self.doc)
        keyops.click(self.doc, (self.doc.layer, "warp", self.keys()[0]), False)
        shown = self.picture(1.0)
        keyops.delete(self.doc)                           # the last keyframe stays as fixed strokes
        track = self.doc.layer.track(self.param)
        self.assertEqual((track.keys, len(track.value)), ([], 1))
        self.assertIsNotNone(track.base)
        self.assertTrue(np.array_equal(self.picture(1.0), shown))
        self.doc.project.save(path)
        self.assertTrue(np.array_equal(self.canvas.renderer.render(Project.load(path), 1.0), shown))
        self.row.trim(0)
        self.assertEqual((self.doc.layer.track(self.param).value, self.doc.layer.track(self.param).base), ([], None))

    def test_undo_copy_paste_and_options(self):
        self.animate()
        self.doc.step_history(-1)
        self.assertEqual([len(k.v) for k in self.keys()], [1, 0])
        self.doc.step_history(1)
        self.assertEqual([len(k.v) for k in self.keys()], [1, 1])

        self.row = next(r for r in self.w.props.rows if r.param.id == "warp")
        self.doc.keys = [(self.doc.layer, "warp", self.keys()[0])]
        self.doc.changed.emit()
        self.row.combos["easing"].setCurrentIndex(self.row.combos["easing"].findData("bounce"))
        self.assertEqual([k.easing for k in self.keys()], ["bounce", "flow"])
        keyops.set_mode(self.doc, "hold")                 # number curve types do not apply
        self.w.area = "keys"
        self.assertTrue(commands.copy_selection(self.w))
        self.doc.set_time(3.0)
        commands.paste(self.w)
        self.assertEqual([(k.t, k.easing) for k in self.keys()], [(0.0, "bounce"), (2.0, "flow"), (3.0, "bounce")])
        self.assertEqual(self.keys()[2].v, self.keys()[0].v)

        sheet = self.w.sheet
        self.assertEqual(sheet.rows()[:3], ["active", "mask", "warp"])
        self.assertEqual(len(sheet.row_keys("warp")), 3)
        sheet.resize(900, 600)
        sheet.grab()
        move = keyops.Move(self.doc)
        move.to(0.5, lambda *_: 0)
        self.assertEqual(self.keys()[2].t, 3.5)
        self.assertEqual(len(self.keys()[2].v), 1)
        self.assertIn(("warp", 3.5), [(pid, k.t) for _, pid, k in keyops.all_keys(self.doc)])

    def strokes(self):
        return self.doc.layer.track(self.param).value

    def test_a_click_makes_a_clear_bulge_with_any_tool(self):
        plain = self.picture(0.0)
        for tool, made in (("push", "bloat"), ("bloat", "bloat"), ("pinch", "pinch"), ("twirl_left", "twirl_left")):
            self.overlay.warp_tool = tool
            self.row.trim(0)
            self.dab_at(0.5)
            self.assertEqual([(s["tool"], s["s"]) for s in self.strokes()], [(made, 4.0)], tool)
            self.assertGreater(np.abs(self.picture(0.0) - plain).sum(), 0, tool)
        self.doc.step_history(-1)                        # one click, one step
        self.assertEqual(self.strokes(), [])

    def test_the_right_button_erases(self):
        at = self.overlay.screen(0.5, 0.5)
        drag(self.canvas, at, at, Qt.RightButton, 2)
        self.assertEqual(self.strokes(), [])             # nothing there: nothing added
        self.dab_at(0.5)
        before = np.abs(liquify.field(self.strokes(), None, ASPECT)).sum()
        drag(self.canvas, at, at, Qt.RightButton, 2)
        self.assertEqual(self.strokes()[-1]["tool"], "restore")
        self.assertLess(np.abs(liquify.field(self.strokes(), None, ASPECT)).sum(), before * 0.5)
        self.assertEqual(self.overlay.warp_tool, "bloat")      # the chosen tool stays

    def test_the_brush_grows_like_the_mask_brush(self):
        for delta, bigger in ((-120, True), (120, False)):
            size = self.overlay.warp_radius
            turn(self.overlay, delta)
            self.assertEqual(self.overlay.warp_radius > size, bigger)

    def test_grow_in_loop_swells_and_subsides_smoothly(self):
        self.dab_at(0.5)
        self.doc.layer.track(self.doc.effect.param("play")).value = 1
        plain_layer, self.doc.layer.enabled = self.doc.layer, False
        plain = self.picture(0.0)
        plain_layer.enabled = True
        # Play speed 0.5: one loop is two seconds, full at the start and flat half way.
        change = [np.abs(self.picture(i / 10) - plain).mean() for i in range(21)]
        self.assertGreater(change[0], change[5])
        self.assertGreater(change[5], change[10])
        self.assertAlmostEqual(change[10], 0, delta=0.05)
        self.assertAlmostEqual(change[20], change[0], delta=0.05)
        self.assertLess(max(abs(a - b) for a, b in zip(change, change[1:])), change[0] / 3)   # no snap back

    def test_grow_in_loop_shows_the_brush_at_a_flat_moment(self):
        self.doc.layer.track(self.doc.effect.param("play")).value = 1
        self.doc.set_time(1.0)
        plain = self.picture(1.0)
        at = self.overlay.screen(0.5, 0.5)
        mouse(self.canvas, QEvent.MouseButtonPress, at, Qt.LeftButton, Qt.LeftButton)
        self.assertGreater(np.abs(self.picture(1.0) - plain).sum(), 0)
        mouse(self.canvas, QEvent.MouseButtonRelease, at, Qt.LeftButton, Qt.NoButton)
        self.assertTrue(np.array_equal(self.picture(1.0), plain))       # then the loop goes on

    def test_the_right_button_erases_energy_dots(self):
        self.w.layers.remove()
        self.add("fire")
        param = self.doc.effect.param("field")
        drag(self.canvas, self.overlay.screen(0.2, 0.5), self.overlay.screen(0.8, 0.5), steps=30)
        count = len(self.doc.layer.track(param).value)
        self.assertGreater(count, 4)
        drag(self.canvas, self.overlay.screen(0.5, 0.45), self.overlay.screen(0.9, 0.5), Qt.RightButton, 20)
        left = self.doc.layer.track(param).value
        self.assertTrue(left and len(left) < count)
        self.assertTrue(all(n["x"] < 0.5 for n in left))
        self.doc.step_history(-1)                        # one drag, one step
        self.assertEqual(len(self.doc.layer.track(param).value), count)
        size = self.overlay.node_radius
        turn(self.overlay, -120)
        self.assertGreater(self.overlay.node_radius, size)

    def test_projects_without_animated_liquify_keep_the_old_format(self):
        self.dab_at(0.4)
        path = os.path.join(self.tmp.name, "p.rubedo")
        self.doc.project.save(path)
        with zipfile.ZipFile(path) as z:
            self.assertEqual(json.loads(z.read("project.json"))["format"], 1)



if __name__ == "__main__":
    unittest.main()
