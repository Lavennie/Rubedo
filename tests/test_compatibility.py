"""Whatever v1.0.0 saved must keep opening. The files in data/v1.0.0 were written by v1.0.0 and are
never regenerated; when one of these fails, add an upgrade step (rubedo/formats.py) instead."""
import json
import shutil
import tempfile
import unittest
import zipfile
from pathlib import Path

from test_app import app          # noqa: F401 (sets up Qt)

from rubedo import formats, hotkeys, plugins, themes
from rubedo.edit import transitions
from rubedo.model import Project
from rubedo.render import Renderer
from rubedo.store import Settings

ROOT = Path(__file__).resolve().parents[1]
OLD = Path(__file__).resolve().parent / "data" / "v1.0.0"
NAMES = json.loads((OLD / "names.json").read_text(encoding="utf-8"))
EFFECTS = plugins.discover(ROOT / "effects")[0]
TRANSITIONS = transitions.discover()[0]


class OldFiles(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp, True)
        self.addCleanup(themes.set_folder, themes._folder)

    def test_settings(self):
        shutil.copyfile(OLD / "settings.json", self.tmp / "settings.json")
        s = Settings(self.tmp)
        self.assertEqual(s.warning, "")
        self.assertEqual((s["text_size"], s["theme"], s["recent_count"], s["handle_opacity"]),
                         (13, "Mine", 4, 80))
        self.assertEqual(s["hotkey_schemes"]["My keys"]["split"], ["S", "Ctrl+K"])
        self.assertEqual(s["favorites"][1], {"group": "Mine", "effects": ["rain", "monsters"]})
        self.assertEqual(s["templates"][0]["width"], 1080)
        self.assertEqual(s["colors"][0]["color"], "#123456")
        self.assertEqual(hotkeys.resolve(s["hotkey_schemes"]["My keys"])[1], [])

    def test_theme(self):
        (self.tmp / "themes").mkdir()
        shutil.copyfile(OLD / "theme.json", self.tmp / "themes" / "Mine.json")
        themes.set_folder(self.tmp)
        theme = themes.load("Mine")
        self.assertEqual((theme["name"], theme["colors"]["accent"]), ("Mine", "#e0405a"))
        self.assertEqual(themes.spec("Mine")["shift"]["hue"], 40)

    def test_project(self):
        p = Project.load(OLD / "project.rubedo", transitions=TRANSITIONS)
        self.assertEqual((p.fps, p.size), (24, (320, 180)))
        self.assertEqual([c.name for c in p.timeline.tracks[0].clips][:2], ["Picture", "Second"])
        glow, friend = p.layers
        self.assertEqual((glow.name, friend.targets, friend.how), ("My glow", [glow.uid], 1))
        self.assertEqual(int(glow.mask[0, 0]), 120)
        self.assertEqual(len(glow.mask_keys), 1)
        renderer = Renderer(EFFECTS)
        for t in (0.0, 1.0, 2.5, 5.5):
            renderer.render(p, t)
            self.assertEqual(renderer.errors, {})

    def test_names_that_saved_files_use_still_exist(self):
        """Effects, their properties, the places of their choices, transitions and shortcut names."""
        for kind, current, old in (("effect", EFFECTS, NAMES["effects"]),
                                   ("transition", TRANSITIONS, NAMES["transitions"])):
            for eid, params in old.items():
                self.assertIn(eid, current, f"{kind} removed or renamed")
                now = {p.id: p for p in current[eid].params}
                for pid, info in params.items():
                    self.assertIn(pid, now, f"{kind} {eid} lost a property")
                    self.assertEqual(now[pid].type, info["type"], f"{eid}.{pid}")
                    if "choices" in info:      # a project stores the number: only add at the end
                        self.assertEqual(list(now[pid].options)[:len(info["choices"])], info["choices"], f"{eid}.{pid}")
        self.assertEqual([a for a in NAMES["actions"] if a not in hotkeys.DEFAULTS], [])

    def test_a_newer_project_is_refused_with_a_reason(self):
        path = self.tmp / "new.rubedo"
        with zipfile.ZipFile(path, "w") as z:
            z.writestr("project.json", json.dumps({"format": formats.PROJECT + 1, "app_version": "9.0.0"}))
        with self.assertRaisesRegex(ValueError, "newer Rubedo \\(v9.0.0\\)"):
            Project.load(path)

    def test_newer_settings_keep_what_is_not_understood(self):
        data = {"format": formats.SETTINGS + 1, "text_size": 14, "theme": {"name": "x"}, "shiny": [1]}
        (self.tmp / "settings.json").write_text(json.dumps(data))
        s = Settings(self.tmp)
        self.assertIn("newer", s.warning)
        s.save()
        saved = json.loads((self.tmp / "settings.json").read_text())
        self.assertEqual((saved["format"], saved["shiny"], saved["theme"], saved["text_size"]),
                         (formats.SETTINGS + 1, [1], {"name": "x"}, 14))
        self.assertTrue((self.tmp / f"settings.format{formats.SETTINGS + 1}.json").is_file())

    def test_unreadable_settings_are_set_aside(self):
        (self.tmp / "settings.json").write_text("{ broken")
        s = Settings(self.tmp)
        s.save()
        self.assertEqual((self.tmp / "settings.unreadable.json").read_text(), "{ broken")

    def test_an_upgrade_step_is_applied(self):
        original = formats.SETTINGS
        formats.LATEST["settings"] = original + 1
        formats.UPGRADES["settings"][original] = lambda d: dict(d, text_size=d["text_size"] + 1)
        try:
            shutil.copyfile(OLD / "settings.json", self.tmp / "settings.json")
            self.assertEqual(Settings(self.tmp)["text_size"], 14)
        finally:
            formats.LATEST["settings"] = original
            del formats.UPGRADES["settings"][original]
