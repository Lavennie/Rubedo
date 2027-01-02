import tempfile
import unittest

from test_app import app, settle
import test_editor

from PySide6.QtWidgets import QDialog

from rubedo.ui import main_window
from rubedo.ui.export_dialog import ExportDialog


class Preview(unittest.TestCase):
    setUp, tearDown = test_editor.Editor.setUp, test_editor.Editor.tearDown

    def dialog(self, kind="video", mark=None):
        w = self.w
        return ExportDialog(w, w.doc.project, w.canvas.renderer, kind, mark)

    def test_plays_the_chosen_part_and_loops(self):
        d = self.dialog(mark=(0.5, 1.0))
        self.assertEqual(d.span(), (0.0, d.bar.duration))      # looping does not narrow an export
        d.looped.click()
        d.toggle_play()
        self.assertTrue(d.timer.isActive())
        self.assertEqual(d.play_button.text(), "Pause")
        seen = []
        for _ in range(60):
            settle()
            d.clock.elapsed()
            d.play_from += 0.04
            d.tick()
            seen.append(d.bar.head)
        self.assertTrue(all(0.5 <= t <= 1.0 for t in seen), seen)
        self.assertTrue(any(b < a for a, b in zip(seen, seen[1:])))      # it went around
        d.toggle_play()
        self.assertFalse(d.timer.isActive())
        d.deleteLater()

    def test_single_picture_pauses_on_a_moment_and_closing_stops(self):
        d = self.dialog("image")
        d.bar.set_at(0.0)
        d.toggle_play()
        d.play_from = 0.7
        d.tick()
        self.assertGreaterEqual(d.at(), 0.7)
        self.assertAlmostEqual(d.first.value(), d.at(), places=1)
        d.done(QDialog.Rejected)
        self.assertFalse(d.timer.isActive())
        d.deleteLater()

    def test_button_remembers_the_last_export(self):
        w = self.w
        self.assertEqual(w.export_button.text(), "Export video…")

        class Accept(ExportDialog):
            def exec(self):
                return QDialog.Accepted

        target = tempfile.mkdtemp() + "/shot.png"
        old = main_window.ExportDialog, main_window.QFileDialog.getSaveFileName, w.start_export
        main_window.ExportDialog = Accept
        main_window.QFileDialog.getSaveFileName = lambda *a: (target, "")
        w.start_export = lambda *a: None
        try:
            w.export_dialog("image")
        finally:
            main_window.ExportDialog, main_window.QFileDialog.getSaveFileName, w.start_export = old
        self.assertEqual(w.settings["last_export"], "image")
        self.assertEqual(w.export_button.text(), "Export image…")

    def test_playback_goes_around_the_marked_part(self):
        w = self.w
        w.doc.mark = (1.0, 1.5)
        w.doc.set_time(0.0)
        w.toggle_play()
        self.assertAlmostEqual(w.doc.time, 1.0, delta=0.05)
        real, seen = w.clock, []

        class Later:                          # a clock that says 0.07 s have gone by
            elapsed = lambda _: 70
            restart = lambda _: None

        w.clock = Later()
        for _ in range(20):
            w.tick()
            seen.append(w.doc.time)
            w.play_from = w.doc.time
        w.clock = real
        self.assertTrue(any(b < a for a, b in zip(seen, seen[1:])), seen)     # went around
        self.assertTrue(all(1.0 <= t < 1.5 for t in seen), seen)
        w.stop()
        w.clear_mark()
        self.assertIsNone(w.preview_loop())

    def test_effect_icons_in_the_list(self):
        w = self.w
        w.set_mode("effects")
        w.add_effect("blur" if "blur" in w.doc.effects else sorted(w.doc.effects)[0])
        settle()
        self.assertFalse(w.layers.list.item(0).icon().isNull())


if __name__ == "__main__":
    unittest.main()
