"""Extra folders for effects and themes, and the loading screen's messages."""
import json
import shutil
import tempfile
import unittest
from pathlib import Path

from test_app import app          # noqa: F401 (sets up Qt)

from rubedo import plugins, themes

ROOT = Path(__file__).resolve().parents[1]


class FoldersTest(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp, True)
        self.addCleanup(themes.set_folder, self.tmp)

    def effect(self, root, name, title):
        (root / name).mkdir(parents=True)
        (root / name / "effect.json").write_text(json.dumps({"name": title, "params": []}))
        (root / name / "effect.glsl").write_text("vec3 effect(vec2 uv) { return tex(uv); }")

    def test_effects_come_from_both_folders_and_the_extra_one_wins(self):
        app_folder, extra = self.tmp / "app", self.tmp / "mine"
        self.effect(app_folder, "one", "One")
        self.effect(app_folder, "two", "Two")
        self.effect(extra, "two", "My two")
        self.effect(extra, "three", "Three")
        effects, errors = plugins.discover([app_folder, extra])
        self.assertEqual((sorted(effects), effects["two"].name, errors),
                         (["one", "three", "two"], "My two", []))
        effects, errors = plugins.discover([app_folder, self.tmp / "gone"])
        self.assertEqual(sorted(effects), ["one", "two"])
        self.assertEqual(len(errors), 1)

    def test_themes_are_saved_to_the_extra_folder_with_their_pictures(self):
        picture = self.tmp / "back.png"
        picture.write_bytes(b"not really a picture")
        theme = themes.spec("Dark")
        themes.set_folder(self.tmp / "data", self.tmp / "keep")
        theme.update(name="Mine", images={"window": str(picture)})
        themes.save(theme)
        picture.unlink()
        themes.set_folder(self.tmp / "other data", self.tmp / "keep")      # the app was reinstalled
        self.assertIn("Mine", themes.names())
        loaded = themes.load("Mine")
        self.assertTrue(Path(loaded["images"]["window"][0]).is_file())
        themes.save(themes.spec("Mine"))                                                  # saving again is fine
        themes.delete("Mine")
        self.assertNotIn("Mine", themes.names())


if __name__ == "__main__":
    unittest.main()
