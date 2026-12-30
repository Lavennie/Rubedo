"""Run with:  python -m unittest discover tests"""
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import cv2
import imageio_ffmpeg
import numpy as np
from PySide6.QtCore import Qt, QPoint, QPointF, QCoreApplication
from PySide6.QtGui import QWheelEvent
from PySide6.QtTest import QTest
from PySide6.QtWidgets import QApplication

from rubedo import export as exporter, hotkeys
from rubedo import easing
from rubedo.curves import Track, Range, add_range, set_range
from rubedo.media import ImageSource, VideoSource
from rubedo.model import Project, Layer, MaskKey
from rubedo.morph import morph
from rubedo.plugins import discover
from rubedo.render import Renderer
from rubedo.ui import keyops
from rubedo.ui.main_window import MainWindow, EFFECTS_DIR

app = QApplication.instance() or QApplication([])


def picture(w=321, h=241):
    y, x = np.mgrid[0:h, 0:w]
    img = np.dstack([x * 255 // w, y * 255 // h, ((x // 20 + y // 20) % 2) * 200]).astype(np.uint8)
    return np.ascontiguousarray(img)


def disc(x, y, r=20, size=(200, 300)):
    m = np.zeros(size, np.uint8)
    cv2.circle(m, (x, y), r, 255, -1)
    return m


def make_video(path, frames=20, fps=10, sound=True):
    cmd = [imageio_ffmpeg.get_ffmpeg_exe(), "-y", "-loglevel", "error", "-f", "lavfi", "-i",
           f"testsrc=size=160x120:rate={fps}:duration={frames / fps}"]
    if sound:
        cmd += ["-f", "lavfi", "-i", f"sine=duration={frames / fps}", "-c:a", "aac"]
    subprocess.run(cmd + ["-c:v", "libx264", "-pix_fmt", "yuv420p", path], check=True)


def streams(path):
    return subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(), "-i", str(path)],
                          capture_output=True, text=True).stderr


class Core(unittest.TestCase):
    def setUp(self):
        self.effects, errors = discover(EFFECTS_DIR)
        self.assertEqual(errors, [])
        self.project = Project()
        self.project.source = ImageSource(picture())
        self.project.duration, self.project.fps = 0.5, 10

    def add(self, eid):
        layer = Layer(eid, eid, self.project.duration)
        self.project.layers.append(layer)
        return layer

    def test_two_sided_curves(self):
        t = Track()
        for x, v in ((0, 0), (1, 1), (2, 0)):
            t.set_key(x, v, "linear")
        self.assertAlmostEqual(t.eval(0.25), 0.25)
        t.keys[1].right = "hold"
        self.assertEqual(t.eval(1.9), 1)
        self.assertAlmostEqual(t.eval(0.25), 0.25)      # left side unaffected
        t.keys[1].right = "smooth"
        self.assertNotAlmostEqual(t.eval(1.25), 0.75, places=3)
        self.assertAlmostEqual(t.eval(0.75), 0.75, delta=0.2)

    def test_ranges(self):
        ranges = []
        a = add_range(ranges, 0, 10, 2)
        b = add_range(ranges, 5, 10, 2, loop=True, period=0.5)
        set_range(ranges, a, end=9)
        self.assertEqual((a.end, b.start), (5, 5))
        self.assertAlmostEqual(b.local(6.2), 5.2)
        c = add_range(ranges, 6, 10, 2)          # inside b: splits it
        self.assertEqual((b.end, c.start, c.end, c.loop), (6, 6, 7, True))
        d = add_range(ranges, 5, 10, 2)          # on an edge: next free space
        self.assertEqual(d.start, 7)
        layer = self.add("pixelate")
        layer.ranges = [Range(0, 0.1), Range(0.3, 0.5)]
        r = Renderer(self.effects)
        for t, on in ((0, True), (0.2, False), (0.4, True)):
            changed = (r.render(self.project, t) != self.project.source.image).any()
            self.assertEqual(bool(changed), on, t)

    def test_property_loop(self):
        layer = self.add("pixelate")
        track = layer.track(self.effects["pixelate"].param("size"))
        track.set_key(0, 10, "linear")
        track.set_key(1, 20, "linear")
        track.loops = [Range(0, 3, True, 1.0), Range(4, 6, True, 1.0, True)]
        size = self.effects["pixelate"].param("size")
        self.assertEqual([layer.value(size, t) for t in (0.5, 1.5, 2.5, 3.5, 5.5)],
                         [15, 15, 15, 20, 20])   # each range repeats the curve from its own start

    def test_morph_moves_instead_of_fading(self):
        a, b = disc(60, 100), disc(240, 100)
        self.assertIs(morph(a, b, 0), a)
        self.assertIs(morph(a, b, 1), b)
        mid = morph(a, b, 0.5)
        ys, xs = np.nonzero(mid > 127)
        self.assertAlmostEqual(xs.mean(), 150, delta=3)
        self.assertGreater(mid[100, 150], 240)
        self.assertLess(mid[100, 60], 10)
        self.assertAlmostEqual((mid > 127).sum(), (a > 127).sum(), delta=150)
        for x, y in ((np.zeros_like(a), b), (a, np.zeros_like(a)), (np.full_like(a, 255), a),
                     (a, np.maximum(a, b)), (np.zeros_like(a), np.zeros_like(a))):
            for u in (0.1, 0.5, 0.9):
                self.assertEqual(morph(x, y, u).shape, a.shape)

    def test_easing_and_paths(self):
        for kind in ("flow", "linear", "ease_in", "ease_out", "ease_in_out", "overshoot", "bounce"):
            self.assertAlmostEqual(easing.ease(kind, 0), 0, msg=kind)
            self.assertAlmostEqual(easing.ease(kind, 1), 1, msg=kind)
        layer = self.add("pixelate")
        spots = ((0, 40, 160), (1, 150, 40), (2, 260, 160))
        layer.mask_keys = [MaskKey(t, disc(x, y)) for t, x, y in spots]

        def center(t):
            ys, xs = np.nonzero(layer.mask_at(t) > 127)
            return np.array([xs.mean(), ys.mean()])

        # flow keeps moving through the middle keyframe
        before, after = center(1.0) - center(0.9), center(1.1) - center(1.0)
        self.assertGreater(before[0], 7)
        self.assertGreater(after[0], 7)
        layer.mask_keys[0].easing = layer.mask_keys[1].easing = "ease_in_out"
        self.assertLess(np.linalg.norm(center(1.1) - center(1.0)), 5)    # the old "stop"
        for k in layer.mask_keys:
            k.easing = "linear"
        smooth = center(0.5)
        layer.mask_keys[0].path = "straight"
        straight = center(0.5)
        np.testing.assert_allclose(straight, (95, 100), atol=2)
        self.assertLess(smooth[1], straight[1] - 8)        # the curve bulges towards the apex
        layer.mask_keys[0].path = "arc_left"
        left = center(0.5)
        layer.mask_keys[0].path = "arc_right"
        self.assertGreater(np.linalg.norm(left - center(0.5)), 30)
        layer.mask_keys[0].easing = "overshoot"
        layer.mask_keys[0].path = "straight"
        self.assertGreater(center(0.7)[0], 150)            # past the target, then back
        self.assertEqual(len(layer.mask_paths()), 2)

    def test_mask_animation(self):
        layer = self.add("pixelate")
        h, w = 241, 321
        layer.mask_keys = [MaskKey(0, disc(50, 100, size=(h, w)), "teleport"),
                           MaskKey(0.4, disc(250, 100, size=(h, w)))]
        self.assertIs(layer.mask_at(0.3), layer.mask_keys[0].mask)
        layer.mask_keys[0].transition = "shift"
        self.assertGreater(layer.mask_at(0.2)[100, 150], 200)
        Renderer(self.effects).render(self.project, 0.2, (100, 75))

    def test_effects_extremes(self):
        r = Renderer(self.effects)
        for eid, effect in self.effects.items():
            for pick in ("min", "max", "default"):
                self.project.layers = []
                layer = self.add(eid)
                for p in effect.params[1:]:
                    if p.painted:
                        continue
                    layer.track(p).value = getattr(p, pick)
                for size in (None, (80, 60), (1, 1)):
                    r.render(self.project, 0.3, size)
                    self.assertEqual(r.errors, {}, f"{eid} {pick} {size}")

    def test_save_load(self):
        layer = self.add("color_shift")
        track = layer.track(self.effects["color_shift"].param("hue"))
        track.set_key(0.2, 33)
        track.loops = [Range(0, 0.4, True, 0.2)]
        layer.mask = disc(30, 30, size=(241, 321))
        layer.mask_keys = [MaskKey(0.1, disc(90, 90, size=(241, 321)), "teleport")]
        layer.ranges.append(Range(0.6, 0.9, True, 0.1, True))
        with tempfile.TemporaryDirectory() as d:
            path = os.path.join(d, "čšž.limproj")
            self.project.save(path)
            loaded = Project.load(path)
        np.testing.assert_array_equal(loaded.timeline.clips()[0].image, self.project.source.image)
        for a, b in zip(loaded.layers[0].masks(), layer.masks()):
            np.testing.assert_array_equal(a, b)
        self.assertEqual(loaded.layers[0].to_dict(), layer.to_dict())

    def test_export_formats(self):
        self.add("water_ripple")
        r = Renderer(self.effects)
        with tempfile.TemporaryDirectory() as d:
            for fmt, (ext, args) in exporter.FORMATS.items():
                out = exporter.export(self.project, r, os.path.join(d, f"a{ext}"), fmt, percent=50)
                if args is None:
                    self.assertEqual(len(list(out.iterdir())), 5)
                    continue
                cap = cv2.VideoCapture(str(out))
                count = 0
                while cap.read()[0]:
                    count += 1
                cap.release()
                self.assertEqual(count, 5, fmt)

    def test_video_input(self):
        with tempfile.TemporaryDirectory() as d:
            for name, sound in (("in.mp4", True), ("mute.mp4", False)):
                path = os.path.join(d, name)
                make_video(path, sound=sound)
                v = VideoSource(path)
                self.assertEqual((v.size, v.count, v.fps), ((160, 120), 20, 10))
                late, early = v.frame(1.5).copy(), v.frame(0.2).copy()
                self.assertTrue((late != early).any())
                np.testing.assert_array_equal(v.frame(1.5), late)     # seeking is repeatable
                v.frame(99)
                project = Project()
                project.source, project.duration, project.fps = v, 1.0, 10
                project.layers = [Layer("pixelate", "p", 1.0)]
                for fmt, (ext, args) in exporter.FORMATS.items():
                    if args is None:
                        continue
                    out = exporter.export(project.clone(), Renderer(self.effects),
                                          os.path.join(d, "out" + ext), fmt)
                    self.assertEqual("Audio:" in streams(out), sound and ext != ".gif", fmt)
                project.save(os.path.join(d, "v.limproj"))
                self.assertEqual(Project.load(os.path.join(d, "v.limproj")).timeline.clips()[0].media_duration, 2.0)

    def test_hotkeys(self):
        keys, warnings = hotkeys.resolve({"play": "P", "open": "", "save": "Nonsense+++", "nope": "A"})
        self.assertEqual((keys["play"], keys["open"], keys["save"]), (["P"], [], ["Ctrl+S"]))
        self.assertEqual(len(warnings), 1)
        self.assertEqual(hotkeys.resolve({})[1], [])
        with tempfile.TemporaryDirectory() as d:
            old = Path(d, "hotkeys.json")
            old.write_text(json.dumps({"play": "P", "undo": "Ctrl+Z", "remove_effect": "Shift+Delete"}))
            self.assertEqual(hotkeys.read_old_file(old), {"play": "P"})


def settle():
    for _ in range(3):
        QCoreApplication.processEvents()


class Interface(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        path = os.path.join(self.tmp.name, "in.png")
        cv2.imwrite(path, picture(800, 600))
        self.w = MainWindow(data_dir=Path(self.tmp.name, "userdata"))
        self.w.show()
        self.w.activateWindow()
        self.w.open_path(path)
        self.doc = self.w.doc
        settle()

    def tearDown(self):
        self.doc.mark_saved()
        self.w.close()
        self.tmp.cleanup()

    def add(self, *ids):
        for i in ids:
            self.w.add_effect(i)
        settle()

    def row(self, pid):
        return next(r for r in self.w.props.rows if r.param.id == pid)

    def drag(self, widget, a, b):
        QTest.mousePress(widget, Qt.LeftButton, pos=a.toPoint())
        QTest.mouseMove(widget, b.toPoint())
        QTest.mouseRelease(widget, Qt.LeftButton, pos=b.toPoint())
        settle()

    def test_multiple_effects(self):
        self.add("water_ripple", "pixelate", "water_ripple")
        lst = self.w.layers.list
        first = lst.visualItemRect(lst.item(0)).center()
        QTest.mouseClick(lst.viewport(), Qt.LeftButton, Qt.NoModifier, first)
        settle()
        QTest.mouseClick(lst.viewport(), Qt.LeftButton, Qt.ControlModifier,
                         lst.visualItemRect(lst.item(2)).center())
        settle()
        self.assertEqual(self.doc.selected, [0, 2])
        self.row("amplitude").editor.setValue(33)
        ripple = self.doc.effects["water_ripple"].param("amplitude")
        values = [self.doc.project.layers[i].value(ripple, 0) for i in (0, 2)]
        self.assertEqual(values, [33, 33])
        QTest.mouseClick(lst.viewport(), Qt.LeftButton, Qt.ControlModifier,
                         lst.visualItemRect(lst.item(1)).center())
        settle()
        self.assertEqual([p.id for p in self.doc.common_params()], ["strength", "react"])
        timing = self.w.props.editors[0]
        timing.loop.setChecked(True)
        timing.period.setValue(1.5)
        self.assertTrue(all(l.ranges[0].loop and l.ranges[0].period == 1.5
                            for l in self.doc.project.layers))
        timing.end.setValue(2)
        timing.add_new()
        self.assertTrue(all(len(l.ranges) == 2 for l in self.doc.project.layers))

    def test_multiple_properties_keys_and_dragging_names(self):
        self.add("water_ripple")
        doc, layer = self.doc, self.doc.layer
        doc.select_param("amplitude")
        doc.select_param("wavelength", toggle=True)
        self.w.actions_by_id["add_keyframe"].trigger()
        doc.set_time(2)
        self.w.actions_by_id["add_keyframe"].trigger()
        a, b = layer.tracks["amplitude"], layer.tracks["wavelength"]
        self.assertEqual((len(a.keys), len(b.keys)), (2, 2))
        before = (a.eval(2), b.eval(2))
        label = self.row("amplitude").label
        QTest.mousePress(label, Qt.LeftButton, pos=QPoint(5, 5))
        QTest.mouseMove(label, QPoint(35, 5))
        QTest.mouseMove(label, QPoint(65, 5))
        QTest.mouseRelease(label, Qt.LeftButton, pos=QPoint(65, 5))
        self.assertAlmostEqual(a.eval(2), before[0] + 0.2 * 100, delta=1)
        self.assertAlmostEqual(b.eval(2), before[1] + 0.2 * 495, delta=4)
        doc.step_history(-1)          # the whole drag is one undo step
        self.assertEqual(doc.layer.tracks["amplitude"].eval(2), before[0])
        doc.step_history(1)
        layer = doc.layer
        self.w.actions_by_id["select_all_keyframes"].trigger()
        self.assertEqual(len(doc.keys), 4)
        self.w.actions_by_id["right_hold"].trigger()
        keys = layer.tracks["amplitude"].keys
        self.assertEqual((keys[0].left, keys[0].right), ("smooth", "hold"))
        move = keyops.Move(doc)
        move.to(1.0)
        self.assertEqual([k.t for k in layer.tracks["wavelength"].keys], [1.0, 3.0])
        self.w.actions_by_id["delete"].trigger()
        self.assertFalse(layer.tracks["amplitude"].animated)

    def test_timeline_mouse(self):
        self.add("water_ripple")
        doc, s, c = self.doc, self.w.sheet, self.w.curve
        track = doc.layer.tracks["amplitude"]
        track.set_key(1, 20)
        track.set_key(3, 40)
        doc.select_param("amplitude")
        settle()
        param = doc.param
        self.drag(c, c.point(param, track.keys[0]), QPointF(c.x_of(1.5), c.y_of(60, param)))
        self.assertAlmostEqual(track.keys[0].t, 1.5, delta=0.05)
        self.assertAlmostEqual(track.keys[0].v, 60, delta=2)
        keyops.set_mode(doc, "free", ("right",))
        handle = c.handle_pos(doc.layer, param, track.keys[0], "right")
        self.drag(c, handle, handle + QPointF(0, -20))
        self.assertGreater(track.keys[0].right_slope, 0)
        y = s.row_y("amplitude")
        self.drag(s, QPointF(s.x_of(1.0), y - 8), QPointF(s.x_of(3.5), y + 8))     # box select
        self.assertEqual(len(doc.keys), 2)
        self.drag(s, QPointF(s.x_of(3), y), QPointF(s.x_of(4), y))
        self.assertAlmostEqual(track.keys[1].t, 4, delta=0.05)
        self.assertAlmostEqual(track.keys[0].t, 2.5, delta=0.05)
        y = s.row_y("active")
        self.drag(s, QPointF(s.x_of(5), y), QPointF(s.x_of(2), y))
        self.assertAlmostEqual(doc.layer.ranges[0].end, 2, delta=0.05)
        QTest.mouseDClick(s, Qt.LeftButton, pos=QPointF(s.x_of(3), y).toPoint())
        self.assertEqual(len(doc.layer.ranges), 2)
        s.add_ranges("amplitude", 0)
        self.assertEqual(len(track.loops), 1)
        for view in (s, c, self.w.canvas):
            view.grab()
        self.assertLessEqual(abs(s.x_of(4) - c.x_of(4)), 1)

    def test_mask_painting_over_time(self):
        self.add("pixelate")
        doc, canvas = self.doc, self.w.canvas
        self.w.actions_by_id["paint_mask"].trigger()
        settle()
        self.w.actions_by_id["mask_keyframe"].trigger()
        self.w.props.set_mask("clear")
        canvas.radius = 40
        canvas.begin_stroke((150, 300), False)
        canvas.end_stroke()
        doc.set_time(2)
        self.w.props.set_mask("clear")
        canvas.begin_stroke((650, 300), False)
        canvas.end_stroke()
        self.assertEqual(len(doc.layer.mask_keys), 2)
        self.assertGreater(doc.layer.mask_at(1.0)[300, 400], 200)
        canvas.grab()
        doc.step_history(-1)
        self.assertEqual(doc.layer.mask_at(2)[300, 650], 0)
        center = canvas.rect().center()
        self.drag(canvas, QPointF(center), QPointF(center + QPoint(30, 0)))
        self.assertGreater(doc.layer.mask_at(2).max(), 200)

    def test_property_clicks(self):
        self.add("water_ripple")
        doc = self.doc
        ids = lambda: [p.id for p in doc.params()]
        click = lambda pid, mod=Qt.NoModifier: (
            QTest.mouseClick(self.row(pid).label, Qt.LeftButton, mod), settle())
        click("amplitude")
        click("wavelength", Qt.ControlModifier)
        self.assertEqual(sorted(ids()), ["amplitude", "wavelength"])
        click("amplitude")                                   # plain click on a selected one
        self.assertEqual(ids(), ["amplitude"])
        click("speed", Qt.ShiftModifier)
        self.assertEqual(len(ids()), 3)
        self.row("wavelength").editor.setValue(90)           # editing keeps the group
        self.assertEqual(len(ids()), 3)
        QTest.mouseClick(self.w.props.widget(), Qt.LeftButton, pos=QPoint(2, 2))
        self.assertEqual(ids(), [])
        self.w.curve.grab()
        self.w.sheet.grab()
        self.w.actions_by_id["add_keyframe"].trigger()       # nothing selected: nothing happens
        sheet = self.w.sheet
        QTest.mouseClick(sheet, Qt.LeftButton, pos=QPoint(20, int(sheet.row_y("speed"))))
        self.assertEqual(ids(), ["speed"])
        QTest.mouseClick(sheet, Qt.LeftButton, pos=QPoint(20, sheet.height() - 2))
        self.assertEqual(ids(), [])

    def test_one_delete_key(self):
        self.add("water_ripple", "pixelate")
        doc = self.doc
        self.w.actions_by_id["add_keyframe"].trigger()
        sheet, lst = self.w.sheet, self.w.layers.list
        lst.setFocus()
        QTest.mouseClick(sheet, Qt.LeftButton, pos=QPoint(20, int(sheet.row_y("strength"))))
        self.w.actions_by_id["select_all_keyframes"].trigger()
        QTest.keyClick(lst, Qt.Key_Delete)          # last click was in the timeline
        settle()
        self.assertEqual(len(doc.project.layers), 2)
        self.assertFalse(doc.layer.tracks["strength"].animated)
        item = lst.visualItemRect(lst.item(1)).center()
        QTest.mouseClick(lst.viewport(), Qt.LeftButton, pos=item)
        settle()
        QTest.keyClick(lst, Qt.Key_Delete)
        settle()
        self.assertEqual([l.effect_id for l in doc.project.layers], ["water_ripple"])
        QTest.mouseClick(lst.viewport(), Qt.LeftButton, pos=QPoint(10, lst.viewport().height() - 5))
        settle()
        self.assertEqual(doc.selected, [])          # empty space in the list
        self.w.sheet.grab()
        self.w.curve.grab()

    def test_scrub_while_playing(self):
        self.add("pixelate")
        doc, sheet = self.doc, self.w.sheet
        self.w.toggle_play()
        QTest.mousePress(sheet, Qt.LeftButton, pos=QPoint(int(sheet.x_of(3)), 6))
        QTest.qWait(150)
        self.assertAlmostEqual(doc.time, 3, delta=0.05)     # held still
        QTest.mouseRelease(sheet, Qt.LeftButton, pos=QPoint(int(sheet.x_of(3)), 6))
        QTest.qWait(200)
        self.assertTrue(3.05 < doc.time < 3.9, doc.time)    # carries on from there
        doc.set_time(1)
        QTest.qWait(100)
        self.assertTrue(1.0 <= doc.time < 1.8, doc.time)
        self.w.toggle_play()

    def test_wheel_after_scrolling(self):
        self.add("water_ripple")
        panel = self.w.props
        bar = panel.verticalScrollBar()

        def wheel(widget, global_pos, dy=-120):
            event = QWheelEvent(QPointF(widget.mapFromGlobal(global_pos.toPoint())), global_pos,
                                QPoint(), QPoint(0, dy), Qt.NoButton, Qt.NoModifier,
                                Qt.NoScrollPhase, False)
            QApplication.sendEvent(widget, event)

        field = self.row("amplitude").editor
        value = field.value()
        spot = QPointF(500, 500)
        wheel(panel.viewport(), spot)               # scrolling on the background...
        start = bar.value()
        wheel(field, spot)                          # ...a field slides under the mouse
        self.assertEqual(field.value(), value)
        self.assertGreater(bar.value(), start)
        wheel(field, spot + QPointF(40, 0), 120)    # the mouse moved: now it is meant
        self.assertNotEqual(field.value(), value)

    def test_curves_of_several_effects(self):
        self.add("water_ripple", "water_ripple", "pixelate")
        doc, curve = self.doc, self.w.curve
        for layer in doc.project.layers:
            layer.tracks["strength"].set_key(0, 0.5)
        doc.select(0, [0, 1, 2])
        settle()
        legend = curve.legend()
        self.assertEqual(len(legend), 3)
        self.assertEqual(len({color.name() for _, _, _, color, _ in legend}), 3)
        self.assertIn("Water Ripple 2: Strength", [text for _, _, text, _, _ in legend])
        curve.grab()

    def test_mixed_values(self):
        self.add("water_ripple")
        doc = self.doc
        track = doc.layer.tracks["amplitude"]
        a, b = track.set_key(0, 10), track.set_key(2, 50)
        doc.keys = [(doc.layer, "amplitude", a), (doc.layer, "amplitude", b)]
        doc.changed.emit()
        box = self.row("amplitude").editor
        self.assertEqual(box.text(), "multiple values")
        box.setFocus()
        settle()
        box.selectAll()
        QTest.keyClicks(box, "10")                 # equals the first key's value
        QTest.keyClick(box, Qt.Key_Return)
        settle()
        self.assertEqual((a.v, b.v), (10, 10))
        self.assertNotEqual(box.text(), "multiple values")

    def test_zoom_hover_and_loop_mark(self):
        self.add("water_ripple")
        doc, s = self.doc, self.w.sheet
        doc.select_param("amplitude")
        key = doc.layer.tracks["amplitude"].set_key(1, 20)
        doc.changed.emit()
        settle()
        width = s.x_of(2) - s.x_of(1)
        doc.zoom(2, 1.0)
        self.assertAlmostEqual(s.x_of(2) - s.x_of(1), width * 2, delta=1)
        QTest.mouseMove(s, QPoint(int(s.x_of(1)), int(s.row_y("amplitude"))))
        self.assertIs(s.hover, key)
        s.grab()
        self.w.curve.grab()
        doc.zoom_fit()
        shown = []
        s.mark_menu = lambda pos: shown.append(pos)
        y = s.ruler - 4
        self.drag(s, QPointF(s.x_of(1), y), QPointF(s.x_of(2), y))
        self.assertAlmostEqual(doc.mark[0], 1.0, delta=0.04)
        self.assertEqual(len(shown), 1)
        doc.mark = (1.0, 2.0)
        self.w.actions_by_id["loop_mark"].trigger()
        loop = doc.layer.tracks["amplitude"].loops[0]
        self.assertEqual((loop.start, loop.end, loop.period), (1.0, 5.0, 1.0))
        doc.mark = (2.0, 2.5)
        keyops.loop_mark(doc, "effect")
        self.assertEqual([(r.start, r.end, r.loop) for r in doc.layer.ranges],
                         [(0, 2.0, False), (2.0, 5.0, True)])

    def test_generate_curves(self):
        self.add("water_ripple")
        doc = self.doc
        doc.select_param("amplitude")
        for shape in keyops.SHAPES:
            keyops.generate(doc, shape, 0, 4, 4, 0, 0.5)
            values = [doc.layer.tracks["amplitude"].eval(i / 20) for i in range(81)]
            self.assertTrue(all(-1e-6 <= v <= 50 + 1e-6 for v in values), shape)
            self.assertGreater(max(values) - min(values), 10, shape)

    def test_themes_settings_dialog(self):
        from rubedo import themes
        from rubedo.ui.settings_dialog import SettingsDialog
        self.add("water_ripple")
        for name in ("Light", "Lavender", "Slime", "Dark"):
            self.w.settings["theme"] = name
            self.w.apply_settings()
            settle()
            self.w.grab()
        d = SettingsDialog(self.w)
        d.theme_box.setCurrentText("Slime")
        d.copy_theme("My goo")
        d.theme["colors"]["accent"] = "#123456"
        d.theme["curves"] = themes.generate_palette("Triad", "#ff0000")
        d.copy_scheme("Mine")
        d.editors["play"].setKeySequence("P")
        d.set_key("play")
        d.new_group("New")
        d.add_chosen()
        d.size.setValue(14)
        self.assertTrue(d.apply())
        self.assertEqual(themes.c("accent").name(), "#123456")
        self.assertEqual(self.w.a_play.shortcut().toString(), "P")
        self.assertEqual(QApplication.instance().font().pointSize(), 14)
        self.w.grab()
        again = MainWindow(data_dir=self.w.settings.folder)
        self.assertEqual((again.settings["theme"], again.settings["hotkey_scheme"]), ("My goo", "Mine"))
        self.assertEqual(again.settings["favorites"][-1]["group"], "New")
        again.close()
        self.w.settings["theme"], self.w.settings["text_size"] = "Dark", 10
        self.w.apply_settings()

    def test_reorder_rename_and_keys(self):
        self.add("color_shift", "water_ripple", "pixelate")
        doc, panel = self.doc, self.w.layers
        names = lambda: [l.effect_id for l in doc.project.layers]
        doc.select(2)
        panel.move_selected_to(0)
        self.assertEqual(names(), ["pixelate", "color_shift", "water_ripple"])
        self.assertEqual(doc.layer_index, 0)
        panel.list.setFocus()
        QTest.keyClick(panel.list, Qt.Key_Down, Qt.ControlModifier)
        settle()
        self.assertEqual(names(), ["color_shift", "pixelate", "water_ripple"])
        QTest.keyClick(panel.list, Qt.Key_F2)
        settle()
        editor = QApplication.focusWidget()
        editor.selectAll()
        QTest.keyClicks(editor, "My blocks")
        QTest.keyClick(editor, Qt.Key_Return)
        settle()
        self.assertEqual(doc.layer.name, "My blocks")
        QTest.keyClick(panel.list, Qt.Key_Space)        # shortcuts work with the list focused
        self.assertTrue(self.w.timer.isActive())
        QTest.keyClick(panel.list, Qt.Key_Space)
        panel.duplicate()
        panel.remove()
        self.assertEqual(len(doc.project.layers), 3)
        while doc.can_undo:
            doc.step_history(-1)
        self.assertEqual(doc.project.layers, [])
        while doc.can_redo:
            doc.step_history(1)
        self.assertEqual(len(doc.project.layers), 3)

    def test_custom_keys_reload_and_export(self):
        self.add("pixelate")
        self.w.settings["hotkey_schemes"] = {"Mine": {"play": "P", "effect.pixelate": "Ctrl+1"}}
        self.w.settings["hotkey_scheme"] = "Mine"
        self.w.apply_settings()
        self.assertEqual(self.w.a_play.shortcut().toString(), "P")
        self.assertEqual(self.w.actions_by_id["effect.pixelate"].shortcut().toString(), "Ctrl+1")
        self.w.reload_effects()
        self.w.reload_effects()
        settle()
        self.assertGreater(len(self.w.effect_actions), 200)
        self.assertEqual(self.w.actions_by_id["effect.pixelate"].shortcut().toString(), "Ctrl+1")
        self.doc.project.duration = 0.3
        out = os.path.join(self.tmp.name, "out.mp4")
        self.w.start_export(out, "MP4 (H.264)", "High", 50)
        self.w.export_thread.wait()
        settle()
        self.assertTrue(os.path.getsize(out) > 0)

    def test_open_video(self):
        path = os.path.join(self.tmp.name, "clip.mp4")
        make_video(path)
        self.doc.mark_saved()
        self.w.open_path(path)
        self.assertEqual((self.doc.project.duration, self.doc.project.fps), (2.0, 10))
        self.add("water_ripple")
        self.w.toggle_play()
        QTest.qWait(250)
        self.w.toggle_play()
        self.assertGreater(self.doc.time, 0)


if __name__ == "__main__":
    unittest.main()
