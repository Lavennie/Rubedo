"""Selecting by dragging, and stretching clips in time."""
import unittest

from PySide6.QtCore import Qt, QPoint, QPointF, QEvent
from PySide6.QtGui import QMouseEvent
from PySide6.QtTest import QTest
from PySide6.QtWidgets import QApplication

from test_app import app, settle
import test_editor
from rubedo.edit.model import PROPS


class Tools(unittest.TestCase):
    setUp, tearDown, point = test_editor.Editor.setUp, test_editor.Editor.tearDown, test_editor.Editor.point
    timeline = test_editor.Editor.timeline

    def mouse(self, kind, pos, modifiers=Qt.NoModifier):
        pos = QPointF(pos)
        button = Qt.NoButton if kind == QEvent.MouseMove else Qt.LeftButton
        held = Qt.NoButton if kind == QEvent.MouseButtonRelease else Qt.LeftButton
        QApplication.sendEvent(self.tl, QMouseEvent(kind, pos, QPointF(self.tl.mapToGlobal(pos.toPoint())),
                                                    button, held, modifiers))

    def drag(self, a, b, modifiers=Qt.NoModifier):
        self.mouse(QEvent.MouseButtonPress, a, modifiers)
        self.mouse(QEvent.MouseMove, b, modifiers)
        self.mouse(QEvent.MouseButtonRelease, b, modifiers)
        settle()

    def test_click_moves_the_playhead_and_drag_selects(self):
        self.ed.add_files([self.png])
        first, second = self.timeline.clips()
        y = self.point(first).y()
        beyond = QPoint(int(self.tl.x_of(second.end) + 30), y)
        self.doc.clip_sel = [first.uid]
        self.mouse(QEvent.MouseButtonPress, beyond)
        self.mouse(QEvent.MouseButtonRelease, beyond)
        self.assertEqual(self.doc.clip_sel, [])
        self.assertAlmostEqual(self.doc.time, min(self.doc.project.duration, self.tl.t_of(beyond.x())), delta=0.05)
        before = self.doc.time
        self.drag(beyond, self.point(first))
        self.assertEqual(set(self.doc.clip_sel), {first.uid, second.uid})
        self.assertEqual(self.doc.time, before)
        self.drag(beyond, self.point(second))
        self.assertEqual(self.doc.clip_sel, [second.uid])
        self.doc.clip_sel = [first.uid]
        self.drag(beyond, self.point(second), Qt.ControlModifier)          # adds
        self.assertEqual(set(self.doc.clip_sel), {first.uid, second.uid})

    def test_stretch_a_picture(self):
        clip = self.timeline.clips()[0]
        clip.fade_in = 1.0
        clip.track(PROPS["opacity"]).set_key(2.0, 50)
        self.doc.commit()
        end = self.point(clip, "end")
        wider = QPoint(int(self.tl.x_of(10.0)), end.y())
        for key in (Qt.ControlModifier, Qt.AltModifier, Qt.ShiftModifier):
            self.drag(self.point(self.timeline.clips()[0], "end"), wider, key)
            clip = self.timeline.clips()[0]
            self.assertAlmostEqual(clip.duration, 10.0, delta=0.1)
            self.assertAlmostEqual(clip.time_scale(), 50, delta=1)
            self.assertAlmostEqual(clip.tracks["opacity"].keys[0].t, 4.0, delta=0.05)
            self.assertAlmostEqual(clip.fade_in, 2.0, delta=0.05)
            self.assertEqual(self.doc.clip_sel, [clip.uid])
            self.doc.step_history(-1)
            settle()
            self.assertEqual(self.timeline.clips()[0].duration, 5.0)

    def test_stretch_from_the_start_and_speed_limits(self):
        clip = self.timeline.clips()[0]
        clip.kind, clip.media_duration = "video", 5.0          # only the timing is looked at
        clip.start = 4.0
        self.doc.project.sync_duration()
        start = self.point(clip, "start")
        self.drag(start, QPoint(int(self.tl.x_of(6.5)), start.y()), Qt.ControlModifier)
        clip = self.timeline.clips()[0]
        self.assertAlmostEqual(clip.start, 6.5, delta=0.1)
        self.assertAlmostEqual(clip.end, 9.0, delta=0.01)
        self.assertAlmostEqual(clip.time_scale(), 200, delta=5)
        self.assertAlmostEqual(clip.source_time(clip.duration), 5.0, delta=0.01)   # same footage
        start = self.point(clip, "start")
        self.drag(start, QPoint(int(self.tl.x_of(8.99)), start.y()), Qt.ControlModifier)
        clip = self.timeline.clips()[0]
        self.assertLessEqual(clip.tracks["speed"].value, 1000)        # the typed limit, past the slider
        self.assertAlmostEqual(clip.source_time(clip.duration), 5.0, delta=0.01)
        self.tl.repaint()

    def test_ctrl_click_on_an_end_still_toggles(self):
        clip = self.timeline.clips()[0]
        pos = self.point(clip, "end")
        for expected in ([clip.uid], []):
            self.mouse(QEvent.MouseButtonPress, pos, Qt.ControlModifier)
            self.mouse(QEvent.MouseButtonRelease, pos, Qt.ControlModifier)
            self.assertEqual(self.doc.clip_sel, expected)


if __name__ == "__main__":
    unittest.main()
