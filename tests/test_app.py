"""Run with:  python -m unittest discover tests"""
import os
import sys
import tempfile
import unittest
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import cv2
import numpy as np
from PySide6.QtCore import Qt, QPoint, QPointF
from PySide6.QtTest import QTest
from PySide6.QtWidgets import QApplication

from lim import export as exporter
from lim.curves import Track
from lim.model import Project, Layer
from lim.plugins import discover
from lim.render import Renderer
from lim.ui.main_window import MainWindow, EFFECTS_DIR

app = QApplication.instance() or QApplication([])


def picture(w=321, h=241):
    y, x = np.mgrid[0:h, 0:w]
    img = np.dstack([x * 255 // w, y * 255 // h, ((x // 20 + y // 20) % 2) * 200]).astype(np.uint8)
    return np.ascontiguousarray(img)


class Core(unittest.TestCase):
    def setUp(self):
        self.effects, errors = discover(EFFECTS_DIR)
        self.assertEqual(errors, [])
        self.project = Project()
        self.project.image = picture()
        self.project.duration, self.project.fps = 0.5, 10

    def add(self, eid):
        layer = Layer(eid, eid, self.project.duration)
        self.project.layers.append(layer)
        return layer

    def test_curves(self):
        t = Track()
        t.set_key(0, 0)
        t.set_key(1, 1)
        t.set_key(2, 1)
        self.assertEqual(t.eval(-1), 0)
        self.assertAlmostEqual(t.eval(0.5), 0.5, delta=0.15)
        self.assertLessEqual(max(t.eval(i / 100) for i in range(200)), 1 + 1e-9)
        t.keys[0].mode = "linear"
        t.keys[1].mode = "linear"
        self.assertAlmostEqual(t.eval(0.25), 0.25)
        t.keys[0].mode = "hold"
        self.assertEqual(t.eval(0.99), 0)
        t.move(t.keys[1], 99)
        self.assertLess(t.keys[1].t, t.keys[2].t)

    def test_loop(self):
        layer = self.add("pixelate")
        layer.loop, layer.period = True, 1.0
        self.assertAlmostEqual(layer.local_time(2.25), 0.25)
        self.assertAlmostEqual(layer.local_time(3.0), 0.0)
        layer.pingpong = True
        self.assertAlmostEqual(layer.local_time(1.25), 0.75)

    def test_effects_extremes(self):
        r = Renderer(self.effects)
        for eid, effect in self.effects.items():
            for pick in ("min", "max", "default"):
                self.project.layers = []
                layer = self.add(eid)
                for p in effect.params[1:]:
                    layer.track(p).value = getattr(p, pick)
                for size in (None, (80, 60), (1, 1)):
                    out = r.render(self.project, 0.3, size)
                    self.assertEqual(r.errors, {}, f"{eid} {pick} {size}")
                    self.assertEqual(out.dtype, np.uint8)

    def test_mask_strength_and_range(self):
        r = Renderer(self.effects)
        layer = self.add("pixelate")
        layer.mask = np.zeros(self.project.image.shape[:2], np.float32)
        layer.mask[:, :160] = 1
        out = r.render(self.project, 0)
        np.testing.assert_array_equal(out[:, 170:], self.project.image[:, 170:])
        self.assertTrue((out[:, :150] != self.project.image[:, :150]).any())
        layer.track(self.effects["pixelate"].param("strength")).value = 0
        np.testing.assert_array_equal(r.render(self.project, 0), self.project.image)
        layer.track(self.effects["pixelate"].param("strength")).value = 1
        layer.start = 0.3
        np.testing.assert_array_equal(r.render(self.project, 0.1), self.project.image)

    def test_broken_plugins_are_reported(self):
        with tempfile.TemporaryDirectory() as d:
            bad = Path(d, "bad")
            bad.mkdir()
            (bad / "effect.json").write_text('{"name": "Bad"}')
            (bad / "effect.py").write_text("def apply(:")
            effects, errors = discover(Path(d))
            self.assertEqual((effects, len(errors)), ({}, 1))

    def test_save_load(self):
        layer = self.add("color_shift")
        layer.track(self.effects["color_shift"].param("hue")).set_key(0.2, 33)
        layer.mask = np.random.rand(241, 321).astype(np.float32)
        layer.loop = True
        with tempfile.TemporaryDirectory() as d:
            path = os.path.join(d, "čšž.limproj")
            self.project.save(path)
            loaded = Project.load(path)
        np.testing.assert_array_equal(loaded.image, self.project.image)
        np.testing.assert_allclose(loaded.layers[0].mask, layer.mask, atol=1e-4)
        self.assertEqual(loaded.layers[0].to_dict(), layer.to_dict())

    def test_every_export_format(self):
        layer = self.add("water_ripple")
        r = Renderer(self.effects)
        with tempfile.TemporaryDirectory() as d:
            for fmt, (ext, args) in exporter.FORMATS.items():
                for percent in (100, 50):
                    out = exporter.export(self.project, r, os.path.join(d, f"a{percent}{ext}"),
                                          fmt, percent=percent)
                    if args is None:
                        self.assertEqual(len(list(out.iterdir())), 5)
                        continue
                    cap = cv2.VideoCapture(str(out))
                    count = 0
                    while cap.read()[0]:
                        count += 1
                    cap.release()
                    self.assertEqual(count, 5, fmt)
            path = Path(d, "keep.mp4")
            path.write_text("old")
            with self.assertRaises(exporter.Cancelled):
                exporter.export(self.project, r, path, "MP4 (H.264)", cancelled=lambda: True)
            self.assertEqual(path.read_text(), "old")


class Interface(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        path = os.path.join(self.tmp.name, "in.png")
        cv2.imwrite(path, picture(800, 600))
        self.w = MainWindow()
        self.w.show()
        self.w.open_path(path)
        app.processEvents()

    def tearDown(self):
        self.w.doc.mark_saved()
        self.w.close()
        self.tmp.cleanup()

    def test_undo_memory_is_bounded(self):
        self.w.add_effect("pixelate")
        doc = self.w.doc
        for i in range(20):
            doc.layer.mask = np.full((600, 800), i / 20, np.float32)
            doc.commit()
        doc._trim_history(max_mask_bytes=5 * 600 * 800 * 4)
        self.assertLessEqual(len(doc._undo), 5)
        self.assertTrue(doc.can_undo)

    def test_views_line_up(self):
        self.w.add_effect("water_ripple")
        app.processEvents()
        self.assertLessEqual(abs(self.w.sheet.x_of(4) - self.w.curve.x_of(4)), 1)

    def test_timeline_dragging(self):
        w, doc = self.w, self.w.doc
        w.add_effect("water_ripple")
        param = doc.effect.param("amplitude")
        track = doc.layer.track(param)
        track.set_key(1, 20)
        track.set_key(3, 40, "free")
        doc.select_param("amplitude")
        app.processEvents()

        def drag(widget, a, b):
            QTest.mousePress(widget, Qt.LeftButton, pos=a.toPoint())
            QTest.mouseMove(widget, b.toPoint())
            QTest.mouseRelease(widget, Qt.LeftButton, pos=b.toPoint())

        c, s = w.curve, w.sheet
        drag(c, QPointF(c.x_of(1), c.y_of(20)), QPointF(c.x_of(1.5), c.y_of(60)))
        self.assertAlmostEqual(track.keys[0].t, 1.5, delta=0.05)
        self.assertAlmostEqual(track.keys[0].v, 60, delta=2)
        handle = c.handle_pos(1, 1)
        drag(c, handle, handle + QPointF(0, -25))
        self.assertGreater(track.keys[1].slope, 0)
        row = 24 + 20 * (doc.effect.params.index(param) + 1) + 10
        drag(s, QPointF(s.x_of(3), row), QPointF(s.x_of(4), row))
        self.assertAlmostEqual(track.keys[1].t, 4, delta=0.05)
        drag(s, QPointF(s.x_of(5), 34), QPointF(s.x_of(2), 34))
        self.assertAlmostEqual(doc.layer.end, 2, delta=0.05)

    def test_workflow(self):
        w, doc = self.w, self.w.doc
        for eid in doc.effects:
            w.add_effect(eid)
        app.processEvents()
        doc.select(1)
        app.processEvents()
        # animate with the keyframe button
        row = next(r for r in w.props.rows if r.param.id == "amplitude")
        row.toggle_key()
        doc.set_time(2)
        row.editor.setValue(50)
        self.assertEqual(len(doc.layer.track(row.param).keys), 2)
        # curve editor: add and drag a key
        c = w.curve
        QTest.mouseDClick(c, Qt.LeftButton, pos=QPoint(int(c.x_of(3)), int(c.y_of(70))))
        self.assertEqual(len(doc.layer.track(row.param).keys), 3)
        c.delete_selected()
        self.assertEqual(len(doc.layer.track(row.param).keys), 2)
        # paint a mask with the mouse
        w.toggle_paint()
        center = w.canvas.rect().center()
        QTest.mousePress(w.canvas, Qt.LeftButton, pos=center)
        QTest.mouseMove(w.canvas, center + QPoint(40, 0))
        QTest.mouseRelease(w.canvas, Qt.LeftButton, pos=center + QPoint(40, 0))
        self.assertGreater(doc.layer.mask.max(), 0.9)
        self.assertEqual(doc.layer.mask[0, 0], 0)
        doc.step_history(-1)
        self.assertIsNone(doc.layer.mask)
        doc.step_history(1)
        self.assertIsNotNone(doc.layer.mask)
        # layers
        w.layers.duplicate()
        w.layers.move(-1)
        w.layers.remove()
        self.assertEqual(len(doc.project.layers), 3)
        while doc.can_undo:
            doc.step_history(-1)
        self.assertEqual(doc.project.layers, [])
        while doc.can_redo:
            doc.step_history(1)
        self.assertEqual(len(doc.project.layers), 3)
        # playback and reload
        w.toggle_play()
        QTest.qWait(150)
        w.toggle_play()
        self.assertGreater(doc.time, 0)
        w.reload_effects()
        self.assertEqual(len(w.effect_actions), 3)
        # background export
        doc.project.duration = 0.3
        out = os.path.join(self.tmp.name, "out.mp4")
        w.start_export(out, "MP4 (H.264)", "High", 50)
        w.export_thread.wait()
        app.processEvents()
        self.assertTrue(os.path.getsize(out) > 0)


if __name__ == "__main__":
    unittest.main()
