"""Handles, painted properties, colours, joining, shortcuts. python -m unittest discover tests"""
import os
import tempfile
import unittest
from pathlib import Path

import cv2
import numpy as np

from test_app import app, picture, settle

from PySide6.QtCore import Qt, QPointF, QEvent
from PySide6.QtGui import QMouseEvent
from PySide6.QtWidgets import QApplication

from rubedo import colorspace as cs
from rubedo.model import Project
from rubedo.plugins import discover
from rubedo.ui import color_picker, commands
from rubedo.ui.main_window import MainWindow, EFFECTS_DIR


def drag(widget, a, b, button=Qt.LeftButton, steps=8, mods=Qt.NoModifier):
    def send(kind, p, btn, held):
        QApplication.sendEvent(widget, QMouseEvent(kind, p, widget.mapToGlobal(p), btn, held, mods))
    send(QEvent.MouseButtonPress, a, button, button)
    for i in range(1, steps + 1):
        send(QEvent.MouseMove, a + (b - a) * (i / steps), Qt.NoButton, button)
    send(QEvent.MouseButtonRelease, b, button, Qt.NoButton)
    settle()


class Colours(unittest.TestCase):
    def test_every_colour_space_round_trips(self):
        rng = np.random.default_rng(1)
        samples = [0, 0xFFFFFF, 0xFF0000, 0x00FF00, 0x0000FF, 0x808080,
                   *rng.integers(0, 0xFFFFFF, 300)]
        for name, (channels, to_rgb, from_rgb, _) in cs.MODELS.items():
            for value in samples:
                values = [float(v) for v in from_rgb(cs.from_int(value))]
                back = cs.to_int(np.clip(to_rgb(*values), 0, 1))
                difference = np.abs(cs.from_int(back) - cs.from_int(value)).max()
                self.assertLessEqual(difference, 1.01 / 255, f"{name} {int(value):06x} {back:06x}")
                for v, (label, lo, hi, _) in zip(values, channels):
                    self.assertTrue(lo - 0.01 <= v <= hi + 0.01, f"{name} {label} {v}")


class Painted(unittest.TestCase):
    """Every effect with an energy field or brush strokes draws with something painted."""

    def test_render_painted(self):
        from rubedo import gpu as gpus
        from rubedo.render import Context, apply_shader
        from rubedo.model import Layer
        effects, _ = discover(EFFECTS_DIR)
        gpu = gpus.get()
        image = picture(160, 90)[..., ::-1].copy()
        nodes = [{"x": 0.5, "y": 0.6, "r": 0.4, "s": 1.0, "dx": 1.0, "dy": 0.0}]
        strokes = [{"tool": tool, "x": 0.4, "y": 0.5, "dx": 0.1, "dy": 0.05, "r": 0.3, "s": 1.0}
                   for tool in ("push", "twirl_left", "twirl_right", "bloat", "pinch", "restore")]
        count = 0
        try:
            for effect in effects.values():
                painted = [p for p in effect.params if p.painted]
                if not painted:
                    continue
                layer = Layer(effect.id, effect.name, 5.0)
                for p in painted:
                    layer.track(p).value = nodes if p.type == "field" else strokes[:5]
                values = {p.id: layer.value(p, 1.3) for p in effect.params}
                out = apply_shader(gpu, effect, gpu.temporary(image), values, Context(layer, effect, 1.3, 1.0))
                self.assertEqual(gpu.read(out).shape, image.shape, effect.id)
                count += 1
        finally:
            gpu.end_frame()
        self.assertGreater(count, 10)


class Interaction(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.png = os.path.join(self.tmp.name, "in.png")
        cv2.imwrite(self.png, picture(640, 360))
        self.w = MainWindow(data_dir=Path(self.tmp.name, "userdata"))
        self.w.resize(1360, 920)
        self.w.show()
        self.w.open_path(self.png)
        settle()
        self.doc, self.canvas = self.w.doc, self.w.canvas
        self.ov = self.canvas.overlay

    def tearDown(self):
        self.doc.mark_saved()
        self.w.close()
        self.tmp.cleanup()

    def add(self, effect):
        self.w.add_effect(effect)
        settle()
        self.canvas.repaint()

    def test_swirl_handles_and_undo(self):
        self.add("swirl")
        ov = self.ov
        drag(self.canvas, ov.screen(0.5, 0.5), ov.screen(0.3, 0.4))
        self.assertAlmostEqual(ov.val("center_x"), 0.3, delta=0.01)
        self.assertAlmostEqual(ov.val("center_y"), 0.4, delta=0.01)
        spec = ov.specs[2]
        drag(self.canvas, ov.angle_grip(spec), ov.center(spec) + QPointF(0, 56), steps=20)
        self.assertAlmostEqual(ov.val("angle"), 90, delta=2)
        self.doc.step_history(-1)
        self.assertAlmostEqual(ov.val("angle"), 120, delta=0.01)      # one drag, one step
        self.assertAlmostEqual(ov.val("center_x"), 0.3, delta=0.01)

    def test_mirror_line(self):
        self.add("mirror")
        ov = self.ov
        start, _ = ov.line_ends(ov.specs[0])
        drag(self.canvas, start, ov.screen(0.2, 0.25))
        self.assertAlmostEqual(ov.val("x1"), 0.2, delta=0.01)
        self.assertAlmostEqual(ov.val("y1"), 0.25, delta=0.01)

    def test_energy_field_and_liquify(self):
        self.add("fire")
        ov = self.ov
        drag(self.canvas, ov.screen(0.2, 0.8), ov.screen(0.8, 0.8), steps=30)
        nodes = ov.val("field")
        self.assertGreater(len(nodes), 4)
        self.assertGreater(nodes[1]["dx"], 0.9)
        at = ov.screen(nodes[0]["x"], nodes[0]["y"])
        drag(self.canvas, at, at, Qt.RightButton, 1)
        self.assertEqual(len(ov.val("field")), len(nodes) - 1)
        self.w.layers.remove()
        self.add("liquify")
        drag(self.canvas, ov.screen(0.4, 0.5), ov.screen(0.6, 0.4), steps=20)
        self.assertGreater(len(ov.val("warp")), 3)
        self.assertEqual(self.canvas.renderer.errors, {})
        path = os.path.join(self.tmp.name, "p.limproj")
        self.doc.project.save(path)
        again = Project.load(path)
        warp = self.doc.effect.param("warp")
        self.assertEqual(again.layers[0].track(warp).value, ov.val("warp"))

    def test_colour_row_preview_and_cancel(self):
        self.add("fire")
        row = next(r for r in self.w.props.rows if r.param.id == "color")
        old = self.doc.layer.value(row.param, 0)
        row.color_started()
        row.edit(0x00FF00)
        self.assertEqual(self.doc.layer.value(row.param, 0), 0x00FF00)
        row.color_finished(None)
        self.assertEqual(self.doc.layer.value(row.param, 0), old)
        row.color_started()
        row.edit(0x00FF00)
        row.color_finished(0x0000FF)
        self.assertEqual(self.doc.layer.value(row.param, 0), 0x0000FF)
        self.doc.step_history(-1)
        self.assertEqual(self.doc.layer.value(self.doc.effect.param("color"), 0), old)

    def test_named_colours_are_kept(self):
        color_picker.save_named("brand", 0x123456)
        dialog = color_picker.ColorPicker(self.w, 0)
        self.assertEqual(dialog.names.count(), 1)
        for name in cs.MODELS:
            dialog.models.setCurrentText(name)
            dialog.set_value(0x3AA0E0)
            self.assertEqual(dialog.value, 0x3AA0E0, name)
        dialog.close()
        from rubedo.store import Settings
        self.assertEqual(Settings(self.w.settings.folder)["colors"], [{"name": "brand", "color": "#123456"}])

    def test_copy_paste_and_toggle(self):
        self.add("swirl")
        self.w.area = "effects"
        commands.copy_selection(self.w)
        commands.paste(self.w)
        self.assertEqual(len(self.doc.project.layers), 2)
        commands.toggle_effect(self.w)
        self.assertFalse(self.doc.layer.enabled)
        self.doc.select_param("angle")
        self.doc.set_time(0)
        self.w.add_keyframe()
        commands.copy_selection(self.w)
        self.doc.set_time(2)
        commands.paste(self.w)
        param = self.doc.effect.param("angle")
        self.assertEqual([k.t for k in self.doc.layer.track(param).keys], [0, 2])

    def test_clip_shortcuts_and_handles(self):
        self.w.set_mode("edit")
        settle()
        ed, timeline = self.w.editor, self.doc.project.timeline
        ed.add_files([self.png])
        settle()
        first, second = sorted(timeline.clips(), key=lambda c: c.start)
        self.doc.clip_sel = [first.uid]
        self.doc.set_time(1)
        self.doc.changed.emit()
        commands.trim_to_playhead(self.w, "start")
        self.assertEqual((first.start, first.duration), (1, 4))
        commands.ripple_delete(self.w)
        self.assertEqual(timeline.clips(), [second])
        self.assertEqual(second.start, 1)
        self.w.area = "other"
        self.doc.clip_sel = [second.uid]
        self.doc.changed.emit()
        commands.copy_selection(self.w)
        self.doc.set_time(second.end)
        commands.paste(self.w)
        self.assertEqual(len(timeline.clips()), 2)
        commands.nudge(self.w, 1)
        self.assertAlmostEqual(max(c.start for c in timeline.clips()), second.end + 1 / 30)
        self.doc.clip_sel = [second.uid]
        self.doc.set_time(second.start + 1)
        self.doc.changed.emit()
        settle()
        canvas = ed.canvas
        canvas.repaint()
        centre = canvas.overlay.geometry()[2]
        drag(canvas, centre, centre + QPointF(60, 30))
        self.assertGreater(second.value("x", 1), 1)
        self.assertGreater(second.value("y", 1), 1)


if __name__ == "__main__":
    unittest.main()
