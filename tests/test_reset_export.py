"""Reset buttons, the export choices and the effect icons."""
import json
import os
import tempfile
import unittest
from pathlib import Path

import cv2
from PySide6.QtWidgets import QToolButton

from test_app import app, picture, settle
from rubedo import export as exporter
from rubedo.edit.model import PROPS
from rubedo.ui.export_dialog import ExportDialog
from rubedo.ui.main_window import MainWindow, EFFECTS_DIR


class Window(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.png = os.path.join(self.tmp.name, "in.png")
        cv2.imwrite(self.png, picture(64, 36))
        self.w = MainWindow(data_dir=Path(self.tmp.name, "userdata"))
        self.w.resize(1360, 920)
        self.w.show()
        self.w.open_path(self.png)
        settle()
        self.doc = self.w.doc

    def tearDown(self):
        self.doc.mark_saved()
        self.w.close()
        self.tmp.cleanup()

    def resets(self, widget):
        return [b for b in widget.findChildren(QToolButton) if b.objectName() == "reset" and b.isVisible()]

    def test_effect_property_goes_back(self):
        self.w.actions_by_id["effect.pixelate"].trigger()
        settle()
        layer = self.doc.layer
        param = next(p for p in self.doc.effect.params if p.type in ("int", "float"))
        other = param.min if param.default == param.max else param.max
        before = [b for b in self.resets(self.w) if b.isEnabled()]
        self.doc.set_value(layer, param, other)
        self.doc.changed.emit()
        self.doc.commit()
        settle()
        lit = [b for b in self.resets(self.w) if b.isEnabled() and b not in before]
        self.assertEqual(len(lit), 1)
        lit[0].click()
        settle()
        self.assertEqual(layer.value(param, self.doc.time), param.default)
        self.assertFalse(lit[0].isEnabled())
        self.doc.step_history(-1)
        self.assertEqual(self.doc.layer.value(param, self.doc.time), other)

    def test_clip_settings_go_back(self):
        self.w.set_mode("edit")
        editor = self.w.editor
        editor.add_text()
        settle()
        clip = editor.selected()[0]
        lit = [b for b in self.resets(editor.panel) if b.isEnabled()]
        self.assertEqual(lit, [])
        clip.fade_in = 1.0
        clip.style = {"size": 20.0, "bold": False}
        clip.track(PROPS["opacity"]).value = 40
        editor.done()
        editor.clip_doc.changed.emit()
        settle()
        for _ in range(6):
            lit = [b for b in self.resets(editor.panel) if b.isEnabled()]
            if not lit:
                break
            lit[0].click()
            settle()
        clip = editor.selected()[0]
        self.assertEqual((clip.fade_in, clip.style, clip.value("opacity", 0)), (0.0, {}, 100))

    def test_export_choices_and_range(self):
        project, renderer = self.doc.project, self.w.canvas.renderer
        dialog = ExportDialog(self.w, project, renderer, "video", (1.0, 2.0), 0.5, False)
        videos = [dialog.format.itemData(i) for i in range(dialog.format.count())]
        self.assertIn("Animated GIF", videos)
        self.assertNotIn("PNG sequence", videos)
        self.assertEqual(dialog.span(), (0.0, project.duration))
        dialog.looped.click()
        self.assertEqual(dialog.span(), (1.0, 2.0))
        dialog.first.setValue(0.5)
        self.assertEqual(dialog.span(), (0.5, 2.0))
        dialog.kind.setCurrentIndex(dialog.kind.findData("sequence"))
        self.assertEqual([dialog.format.itemData(i) for i in range(dialog.format.count())],
                         list(exporter.IMAGE_FORMATS))
        dialog.kind.setCurrentIndex(dialog.kind.findData("image"))
        self.assertAlmostEqual(dialog.at(), 0.5, delta=0.05)
        self.assertFalse(dialog.last.isVisibleTo(dialog))
        out = Path(self.tmp.name)
        for name, ext in exporter.IMAGE_FORMATS.items():
            one = exporter.export_image(project, renderer, out / name, name, 1.0)
            self.assertEqual((one.suffix, cv2.imread(str(one)).shape), (ext, (36, 64, 3)))
            folder = exporter.export(project, renderer, out / f"seq{name}", name, span=(1.0, 1.2))
            self.assertEqual(len(list(folder.glob(f"*{ext}"))), round(0.2 * project.fps))

    def test_export_entries(self):
        entries = [self.w.actions_by_id[a] for a in ("export", "export_sequence", "export_image")]
        self.assertEqual(self.w.export_button.menu().actions(), entries)     # one button, all three
        for action in entries:
            self.assertNotIn(action, self.w.toolbar.actions())
        self.assertEqual(self.w.export_button.text(), "Export video…")
        self.assertEqual(self.w.actions_by_id["open"].text(), "Open…")


class Icons(unittest.TestCase):
    def test_every_effect_has_its_own_drawing(self):
        seen = {}
        for folder in sorted(EFFECTS_DIR.iterdir()):
            if not (folder / "effect.json").is_file():
                continue
            self.assertEqual(json.loads((folder / "effect.json").read_text(encoding="utf-8"))["icon"],
                             "icon.png", folder.name)
            image = cv2.imread(str(folder / "icon.png"), cv2.IMREAD_UNCHANGED)
            self.assertEqual(image.shape, (64, 64, 4), folder.name)
            seen.setdefault(image.tobytes(), []).append(folder.name)
        self.assertEqual([names for names in seen.values() if len(names) > 1], [])
        self.assertGreater(len(seen), 300)


if __name__ == "__main__":
    unittest.main()
