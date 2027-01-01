"""Picking a color has to show, also where another setting decides whether it is used."""
import os
import tempfile
import unittest
from unittest import mock

import numpy as np

import test_features                 # the module, so its tests are not run a second time
from test_effect_links import EFFECTS

from rubedo.edit.model import solid_color
from rubedo.model import Project
from rubedo.ui.color_picker import HexColorButton
from rubedo.ui.edit_dialogs import ProjectDialog
from rubedo.ui.panels import ParamRow


class ColorTest(unittest.TestCase):
    setUp, tearDown, add = (test_features.Interaction.setUp, test_features.Interaction.tearDown,
                            test_features.Interaction.add)

    def row(self, pid):
        return next(r for r in self.w.props.rows if isinstance(r, ParamRow) and r.param.id == pid)

    def value(self, pid):
        return self.doc.layer.value(self.doc.effect.param(pid), 0.0)

    def picture(self):
        return self.canvas.renderer.render(self.doc.project, 0.5).astype(int)

    def test_custom_slime_color(self):
        self.add("slime_drip")
        green = self.picture()
        self.row("custom").edit(0x0000FF)
        self.assertEqual(self.value("color"), 4)
        self.assertGreater(np.abs(self.picture() - green).max(), 60)
        self.doc.step_history(-1)                          # one step for both
        self.assertEqual(self.value("color"), 0)

    def test_cancel_puts_the_choice_back(self):
        self.add("slime_drip")
        row = self.row("custom")
        row.color_started()
        row.edit(0x0000FF)
        row.color_finished(None)
        self.assertEqual((self.value("color"), self.value("custom")), (0, 0xFF8A1F))

    def test_a_flat_color_video(self):
        def accept(dialog):
            dialog.width.setValue(320)
            dialog.height.setValue(180)
            dialog.length.setValue(3)
            dialog.list.setCurrentRow(1)            # picking a template keeps the color
            dialog.width.setValue(320)
            dialog.height.setValue(180)
            dialog.background = "#336699"
            return True

        self.w.confirm_discard = lambda: True
        with mock.patch.object(ProjectDialog, "exec", accept):
            self.w.new_color_video()
        self.assertEqual((self.w.mode, self.doc.project.duration), ("effects", 3.0))
        self.assertEqual(self.picture()[90, 160].tolist(), [0x33, 0x66, 0x99])
        self.assertEqual(self.picture()[0, 0].tolist(), [0x33, 0x66, 0x99])

        clip = self.doc.project.timeline.clips()[0]
        self.w.set_mode("edit")
        self.doc.clip_sel = [clip.uid]
        page = self.w.editor
        page.panel.rebuild()
        button = page.panel.findChild(HexColorButton)
        button.set_("#ff0000")
        self.assertEqual(self.picture()[90, 160].tolist(), [255, 0, 0])
        self.doc.step_history(-1)
        self.assertEqual(self.picture()[90, 160].tolist(), [0x33, 0x66, 0x99])

        with tempfile.TemporaryDirectory() as tmp:
            self.doc.project.save(os.path.join(tmp, "c.rubedo"))
            again = Project.load(os.path.join(tmp, "c.rubedo"))
        self.assertEqual(solid_color(again.timeline.clips()[0]), "#336699")

    def test_every_rule(self):
        seen = 0
        for effect_id, effect in EFFECTS.items():
            for param in effect.params:
                if not param.needs:
                    continue
                with self.subTest(effect=effect_id, color=param.id):
                    self.doc.project.layers.clear()
                    self.add(effect_id)
                    self.row(param.id).edit(0x123456)
                    for pid, rule in param.needs.items():
                        if isinstance(rule, list):
                            self.assertIn(self.value(pid), rule)
                        else:
                            self.assertNotEqual(self.value(pid), rule["instead_of"])
                    seen += 1
        self.assertGreater(seen, 20)


if __name__ == "__main__":
    unittest.main()
