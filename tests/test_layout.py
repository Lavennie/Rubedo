"""Timeline with nothing selected, scrolling, effect search, colour sets, horizon handle."""
import tempfile
import unittest

import cv2

from test_app import app, picture, settle
from test_features import drag

from PySide6.QtCore import Qt, QPoint, QPointF
from PySide6.QtGui import QWheelEvent
from PySide6.QtWidgets import QApplication, QSlider, QComboBox

from rubedo.ui.effect_search import EffectSearch, matches
from rubedo.ui.main_window import MainWindow, effect_icon


def window():
    folder = tempfile.mkdtemp()
    cv2.imwrite(folder + "/a.png", picture(640, 360))
    w = MainWindow(data_dir=folder + "/u")
    w.resize(1400, 850)
    w.show()
    w.set_mode("effects")
    w.open_path(folder + "/a.png")
    settle()
    return w


def wheel(widget):
    centre = QPointF(widget.width() / 2, widget.height() / 2)
    event = QWheelEvent(centre, widget.mapToGlobal(centre), QPoint(), QPoint(0, -120), Qt.NoButton,
                        Qt.NoModifier, Qt.NoScrollPhase, False)
    QApplication.sendEvent(widget, event)
    settle()


class Layout(unittest.TestCase):
    def test_timeline_stays_and_nothing_moves(self):
        w = window()
        self.assertTrue(w.sheet.isVisible())
        area = w.sheet.parentWidget()             # the visible part; its rows may scroll inside
        before = (w.canvas.size(), area.size())
        w.doc.set_time(1.0)                       # scrubbing works without any effect
        w.add_effect("swirl")
        settle()
        self.assertEqual(before, (w.canvas.size(), area.size()))
        w.doc.select(-1)
        settle()
        self.assertEqual(before, (w.canvas.size(), area.size()))
        w.hide()

    def test_video_editor_keeps_the_space_for_properties(self):
        w = window()
        w.set_mode("edit")
        settle()
        clips = w.doc.project.timeline.clips()
        w.doc.clip_sel = []
        w.doc.changed.emit()
        settle()
        before = (w.editor.canvas.size(), w.editor.timeline.size())
        w.doc.clip_sel = [clips[0].uid]
        w.doc.changed.emit()
        settle()
        self.assertEqual(before, (w.editor.canvas.size(), w.editor.timeline.size()))
        w.hide()

    def test_wheel_over_a_slider_does_not_change_it(self):
        w = window()
        w.add_effect("swirl")
        settle()
        for widget in [*w.props.findChildren(QSlider), *w.props.findChildren(QComboBox)]:
            if not widget.isVisible():
                continue
            now = widget.value() if isinstance(widget, QSlider) else widget.currentIndex()
            wheel(widget)
            self.assertEqual(now, widget.value() if isinstance(widget, QSlider) else widget.currentIndex())
        w.hide()


class Effects(unittest.TestCase):
    def test_search_finds_by_name_style_and_category(self):
        w = window()
        found = lambda text: [e.id for e in matches(w.doc.effects.values(), text)]
        self.assertIn("ground_floor", found("lava ground"))
        self.assertIn("flower_frame", found("rose"))
        self.assertIn("magic_circle", found("magic circle"))
        self.assertEqual(found("qqqqq"), [])
        dialog = EffectSearch(w, w.doc.effects.values(), effect_icon)
        dialog.box.setText("campfire")
        dialog.choose()
        self.assertEqual(dialog.chosen, "flame_source")
        w.hide()

    def test_choosing_a_flower_sets_its_colours(self):
        w = window()
        w.add_effect("flower_frame")
        settle()
        layer = w.doc.project.layers[-1]
        effect = w.doc.effects["flower_frame"]
        param = effect.param("flower")
        for index, values in enumerate(param.sets):
            combo = next(c for c in w.props.findChildren(QComboBox)
                         if c.count() == len(param.options) and c.itemText(0) == param.options[0])
            combo.setCurrentIndex(index)
            combo.activated.emit(index)
            settle()
            for pid, value in values.items():
                self.assertEqual(layer.tracks[pid].value, int(str(value).lstrip("#"), 16)
                                 if isinstance(value, str) else value, f"{index} {pid}")
        w.hide()

    def test_dragging_the_horizon(self):
        w = window()
        w.add_effect("ground_floor")
        settle()
        overlay = w.canvas.overlay
        before = overlay.val("horizon")
        drag(w.canvas, overlay.screen(0.8, before), overlay.screen(0.8, 0.4))
        self.assertAlmostEqual(overlay.val("horizon"), 0.4, delta=0.02)
        w.hide()


if __name__ == "__main__":
    unittest.main()
