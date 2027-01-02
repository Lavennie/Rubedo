import unittest

from test_app import settle
import test_editor

from rubedo.edit.model import solid_clip, solid_color
from rubedo.ui import color_picker


class Preview(unittest.TestCase):
    setUp, tearDown = test_editor.Editor.setUp, test_editor.Editor.tearDown

    def add(self, clip):
        track = next(t for t in self.doc.project.timeline.tracks if t.kind == "video")
        track.clips = [clip]
        self.ed.done()
        self.doc.clip_sel = [clip.uid]
        self.ed.done()
        self.ed.clip_doc.structure.emit()
        settle()
        return clip

    def button(self):
        found = self.ed.panel.findChildren(color_picker.HexColorButton)
        self.assertTrue(found)
        return found[0]

    def run_picker(self, accept, seen, clip):
        button = self.button()
        real = color_picker.ColorPicker.exec

        def fake(dialog):
            dialog.set_value(0x00ff00)
            settle()
            seen.append(solid_color(clip))
            return color_picker.QDialog.Accepted if accept else color_picker.QDialog.Rejected
        color_picker.ColorPicker.exec = fake
        try:
            button.choose()
        finally:
            color_picker.ColorPicker.exec = real
        settle()

    def test_preview_then_cancel_or_keep(self):
        clip = self.add(solid_clip("#ff0000", 2))
        steps = len(self.doc._undo)
        seen = []
        self.run_picker(False, seen, clip)
        self.assertEqual(seen, ["#00ff00"])                 # showed while choosing
        self.assertEqual(solid_color(clip), "#ff0000")      # and was put back
        self.assertEqual(len(self.doc._undo), steps)
        self.assertFalse(self.doc.interacting)
        self.run_picker(True, seen, clip)
        self.assertEqual(solid_color(clip), "#00ff00")
        self.assertEqual(len(self.doc._undo), steps + 1)    # one step, not one per preview
        self.doc.step_history(-1)
        self.assertEqual(solid_color(self.doc.project.timeline.tracks[0].clips[0]), "#ff0000")

    def test_icons_are_drawn(self):
        self.add(solid_clip("#ff0000", 2))
        button = self.button()
        for tool in (button.saved, button.drop):
            self.assertFalse(tool.icon().isNull())
            self.assertEqual(tool.text(), "")


if __name__ == "__main__":
    unittest.main()
