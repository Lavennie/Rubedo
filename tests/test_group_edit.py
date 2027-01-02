import unittest

from test_app import settle
import test_editor

from PySide6.QtWidgets import QComboBox

from rubedo.edit.model import solid_clip


class Group(unittest.TestCase):
    setUp, tearDown = test_editor.Editor.setUp, test_editor.Editor.tearDown

    def lay(self, *spans):
        """Flat colour clips at (start, length) on the first video track."""
        track = next(t for t in self.doc.project.timeline.tracks if t.kind == "video")
        track.clips = []
        for i, (start, length) in enumerate(spans):
            clip = solid_clip(["#ff0000", "#00ff00", "#0000ff"][i % 3], length)
            clip.start = start
            track.clips.append(clip)
        self.ed.done()
        settle()
        return track.clips

    def choose(self, *clips):
        self.doc.clip_sel = [c.uid for c in clips]
        self.doc.changed.emit()
        self.doc.structure.emit()
        self.ed.clip_doc.structure.emit()
        settle()

    def test_selected_clips_stretch_together_and_stay_glued(self):
        a, b, c = self.lay((1, 1), (2, 2), (8, 1))
        self.choose(a, b)
        state = self.ed.stretch_state(a)
        self.ed.stretch(a, "end", 3.0, state)          # a's end: 2 -> 3, anchored at 1
        self.assertAlmostEqual(a.start, 1)
        self.assertAlmostEqual(a.duration, 2)
        self.assertAlmostEqual(b.start, a.end)
        self.assertAlmostEqual(b.duration, 4)
        self.assertAlmostEqual(c.start, 8)             # not selected: untouched
        self.ed.stretch(a, "end", 30.0, state)         # may cover the next clip, never swallow it
        self.assertLess(b.end, c.end)
        self.assertGreater(b.end, 8.5)
        self.assertAlmostEqual(b.start, a.end)

    def test_start_handle_anchors_the_far_end(self):
        a, b = self.lay((2, 1), (3, 1))
        self.choose(a, b)
        self.ed.stretch(b, "start", 2.5, self.ed.stretch_state(b))   # b: 1 s -> 1.5 s
        self.assertAlmostEqual(b.end, 4)
        self.assertAlmostEqual(a.start, 1)
        self.assertAlmostEqual(a.end, b.start)

    def test_one_clip_alone_still_stretches_alone(self):
        a, b = self.lay((0, 1), (3, 1))
        self.choose(a)
        self.ed.stretch(a, "end", 2.0, self.ed.stretch_state(a))
        self.assertAlmostEqual(a.duration, 2)
        self.assertAlmostEqual(b.duration, 1)

    def combos(self):
        panel = self.ed.panel
        return [w for w in panel.findChildren(QComboBox) if w.findData("cross_dissolve") >= 0]

    def test_overlap_has_one_transition(self):
        a, b = self.lay((0, 2), (1.5, 2))
        a.transition_out = "wipe"
        self.choose(a)
        leaving = self.combos()[-1]                    # "Leaves with" of the first clip
        self.assertEqual(leaving.currentData(), "wipe")
        self.choose(b)
        coming = self.combos()[0]
        self.assertEqual(coming.currentData(), "wipe")
        coming.setCurrentIndex(coming.findData("zoom"))
        settle()
        self.assertEqual((a.transition_out, b.transition), ("zoom", "zoom"))
        self.choose(a)
        self.assertEqual(self.combos()[-1].currentData(), "zoom")

    def test_overlapped_sides_do_not_run_a_second_transition(self):
        a, b = self.lay((0, 2), (1.5, 2))
        project, renderer = self.doc.project, self.w.canvas.renderer
        frames = lambda: [renderer.render(project, t, (64, 36)).copy() for t in (1.2, 2.2)]
        plain = frames()
        a.transition_out, b.transition = "wipe", "wipe"
        a.transition_out_len = b.transition_len = 1.0
        for before, after in zip(plain, frames()):
            self.assertTrue((before == after).all())


if __name__ == "__main__":
    unittest.main()
