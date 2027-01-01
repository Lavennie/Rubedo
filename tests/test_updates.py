"""The release script and the updater, on made-up app folders and without the internet."""
import io
import json
import shutil
import ssl
import subprocess
import sys
import tempfile
import unittest
import urllib.error
import zipfile
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

import release                                   # noqa: E402
import update                                    # noqa: E402
from rubedo import VERSION, updates              # noqa: E402


def write(root, name, text):
    path = Path(root) / name
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def app_folder(root, extra):
    files = {"README.md": "r", "Rubedo.exe": "exe", "main.py": "m", "requirements.txt": "q",
             "rubedo.pyw": "p", "update.bat": "@echo off\n", "update.py": "u", "launcher/l.c": "c",
             "rubedo/__init__.py": 'VERSION = "1.0.0"\n', "transitions/fade/transition.glsl": "t",
             "effects/glow/effect.json": "glow 1", **extra}
    for name, text in files.items():
        write(root, name, text)


def tree(root):
    return {p.relative_to(root).as_posix(): p.read_bytes() for p in Path(root).rglob("*") if p.is_file()}


class Releases(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp, True)
        one, two = self.tmp / "one", self.tmp / "two"
        app_folder(one, {"rubedo/old.py": "goes away", "effects/retired/effect.json": "r",
                         "rubedo/same.py": "same"})
        app_folder(two, {"rubedo/same.py": "same", "rubedo/new.py": "n", "effects/glow/effect.json": "glow 2",
                         "effects/sparkle/effect.json": "shipped sparkle"})
        write(two, "userdata/settings.json", "the developer's own: must not be packed")
        write(two, "tests/t.py", "not packed")
        self.first = release.build("1.0.0", one, self.tmp / "1.zip")[0]
        self.second = release.build("1.1.0", two, self.tmp / "2.zip")[0]
        self.app = self.tmp / "installed" / "Rubedo"
        with zipfile.ZipFile(self.first) as z:
            z.extractall(self.app.parent)

    def test_the_zip_holds_only_the_app(self):
        with zipfile.ZipFile(self.second) as z:
            names = z.namelist()
            self.assertIn("Rubedo/manifest.json", names)
            self.assertFalse([n for n in names if "userdata" in n or "tests" in n or "release" in n])
            self.assertIn(b"\r\n", z.read("Rubedo/update.bat"))

    def test_update_replaces_removes_and_keeps_yours(self):
        write(self.app, "userdata/settings.json", "mine")
        write(self.app, "splash.png", "picture")
        write(self.app, ".venv/x", "env")
        write(self.app, "effects/my_effect/effect.json", "my own")
        write(self.app, "effects/sparkle/effect.json", "my sparkle, same name as a new one")
        write(self.app, "transitions/mine/transition.glsl", "my transition")
        write(self.app, "rubedo/__pycache__/old.cpython.pyc", "cache")
        result = updates.install(self.app, self.second, "1.1.0")
        self.assertFalse((self.app / "rubedo/old.py").exists())
        self.assertFalse((self.app / "effects/retired").exists())
        self.assertEqual((self.app / "rubedo/new.py").read_text(), "n")
        self.assertEqual((self.app / "effects/glow/effect.json").read_text(), "glow 2")
        for name, text in (("userdata/settings.json", "mine"), ("splash.png", "picture"), (".venv/x", "env"),
                           ("effects/my_effect/effect.json", "my own"),
                           ("effects/sparkle/effect.json", "my sparkle, same name as a new one"),
                           ("transitions/mine/transition.glsl", "my transition")):
            self.assertEqual((self.app / name).read_text(), text, name)
        self.assertEqual(result["kept"], ["effects/sparkle"])
        self.assertEqual(result["backed_up"], [])
        self.assertEqual((Path(result["backup"]) / "userdata/settings.json").read_text(), "mine")
        listed = updates.read_manifest(self.app)
        self.assertNotIn("effects/sparkle/effect.json", listed)
        self.assertIn("rubedo/new.py", listed)
        # ...and it stays yours at the update after this one
        self.assertEqual(updates.install(self.app, self.second, "1.1.0")["kept"], ["effects/sparkle"])

    def test_changed_app_files_are_copied_aside(self):
        write(self.app, "effects/glow/effect.json", "tuned by me")
        write(self.app, "rubedo/old.py", "edited")
        result = updates.install(self.app, self.second, "1.1.0")
        self.assertEqual(sorted(result["backed_up"]), ["effects/glow/effect.json", "rubedo/old.py"])
        self.assertEqual((Path(result["backup"]) / "effects/glow/effect.json").read_text(), "tuned by me")

    def test_without_a_list_nothing_is_deleted(self):
        (self.app / "manifest.json").unlink()
        result = updates.install(self.app, self.second, "1.1.0")
        self.assertEqual(result["deleted"], [])
        self.assertTrue((self.app / "rubedo/old.py").exists())
        self.assertIn("effects/glow/effect.json", result["backed_up"])

    def test_a_failure_puts_everything_back(self):
        before = tree(self.app)
        real, count = updates._copy, []

        def failing(source, target):
            if Path(target).name == "new.py" and self.app in Path(target).parents:
                raise PermissionError("in use")
            real(source, target)

        with mock.patch.object(updates, "_copy", failing):
            with self.assertRaisesRegex(updates.UpdateError, "previous version was restored"):
                updates.install(self.app, self.second, "1.1.0")
        after = {n: d for n, d in tree(self.app).items() if not n.startswith("userdata/")}
        self.assertEqual(after, before)

    def test_bad_zips_change_nothing(self):
        before = tree(self.app)
        with self.assertRaises(updates.UpdateError):
            updates.install(self.app, self.second, "2.0.0")          # not the version of the release
        for name in ("../escape.py", "userdata/settings.json", "UserData/x", "C:/x", "a\\b", ".git/config"):
            bad = self.tmp / "bad.zip"
            with zipfile.ZipFile(bad, "w") as z:
                z.writestr("Rubedo/manifest.json", json.dumps({"version": "1.1.0", "files": {name: "0"}}))
            with self.assertRaisesRegex(updates.UpdateError, "may not contain"):
                updates.install(self.app, bad, "1.1.0")
        (self.tmp / "junk.zip").write_bytes(b"not a zip")
        with self.assertRaises(updates.UpdateError):
            updates.install(self.app, self.tmp / "junk.zip")
        self.assertEqual(tree(self.app), before)

    def test_a_git_folder_is_left_alone(self):
        (self.app / ".git").mkdir()
        with self.assertRaisesRegex(updates.UpdateError, "git"):
            updates.install(self.app, self.second, "1.1.0")

    def test_the_whole_of_update_py(self):
        newer = {"version": "1.1.0", "url": self.second.as_uri(), "size": self.second.stat().st_size,
                 "digest": "sha256:" + updates.file_hash(self.second)}
        with mock.patch.object(updates, "latest", lambda: newer), mock.patch("builtins.print"):
            update.update(self.app)
        self.assertEqual((self.app / "rubedo/new.py").read_text(), "n")
        with mock.patch.object(updates, "latest", lambda: None), mock.patch("builtins.print"):
            self.assertEqual(update.update(self.app), [])

    def test_a_download_that_does_not_match_is_refused(self):
        newer = {"version": "1.1.0", "url": self.second.as_uri(), "size": 0, "digest": "sha256:" + "0" * 64}
        with self.assertRaisesRegex(updates.UpdateError, "does not match"):
            updates.download(newer, self.tmp / "out.zip")


class Looking(unittest.TestCase):
    def answer(self, data):
        return mock.patch.object(updates, "_open", lambda url, timeout: io.BytesIO(json.dumps(data).encode()))

    def test_versions(self):
        self.assertTrue(updates.is_newer("v1.10.0", "1.9.3"))
        self.assertFalse(updates.is_newer("1.0.0", "1.0.0"))
        self.assertFalse(updates.is_newer("latest", "1.0.0"))

    def test_latest_release(self):
        data = {"tag_name": "v9.1.0", "assets": [{"name": "notes.txt"},
                {"name": "Rubedo-9.1.0.zip", "browser_download_url": "u", "size": 5, "digest": None}]}
        with self.answer(data):
            self.assertEqual(updates.latest(), {"version": "9.1.0", "url": "u", "size": 5, "digest": ""})
        with tempfile.TemporaryDirectory() as d:
            with self.answer(data):
                self.assertEqual(updates.look(d), "9.1.0")
            self.assertEqual(updates.remembered(d), "9.1.0")

    def test_offline_and_no_releases_are_quiet_at_start(self):
        def offline(url, timeout):
            raise OSError("no network")

        def none(url, timeout):
            raise urllib.error.HTTPError(url, 404, "Not Found", {}, None)

        with tempfile.TemporaryDirectory() as d:
            with mock.patch.object(updates, "_open", offline):
                self.assertEqual(updates.look(d), "")
                self.assertRaises(updates.UpdateError, updates.latest)
            with mock.patch.object(updates, "_open", none):
                self.assertIsNone(updates.latest())
                self.assertEqual(updates.look(d), "")

    def test_windows_curl_is_used_when_python_rejects_the_certificate(self):
        def rejected(*a, **k):
            raise urllib.error.URLError(ssl.SSLCertVerificationError("certificate has expired"))

        def curl(status, code=0):
            def run(command, **k):
                Path(command[command.index("--output") + 1]).write_bytes(b'{"tag_name": "v9.0.0", "assets": '
                    b'[{"name": "Rubedo.zip", "browser_download_url": "u"}]}')
                self.assertNotIn("--insecure", command)
                return subprocess.CompletedProcess(command, code, status, "curl: it failed")
            return run

        with mock.patch.object(updates.urllib.request, "urlopen", rejected):
            with mock.patch.object(updates, "system_curl", lambda: "curl.exe"):
                with mock.patch.object(updates.subprocess, "run", curl("200")):
                    self.assertEqual(updates.latest()["version"], "9.0.0")
                with mock.patch.object(updates.subprocess, "run", curl("404")):
                    self.assertIsNone(updates.latest())                 # no release yet
                with mock.patch.object(updates.subprocess, "run", curl("000", 60)):
                    self.assertRaisesRegex(updates.UpdateError, "it failed", updates.latest)
            with mock.patch.object(updates, "system_curl", lambda: None):
                self.assertRaisesRegex(updates.UpdateError, "computer's date", updates.latest)

    def test_running_app_is_noticed(self):
        with tempfile.TemporaryDirectory() as d:
            self.assertFalse(updates.app_is_open(d))
            held = updates.mark_running(d)
            self.assertTrue(updates.app_is_open(d))
            held.close()
            self.assertFalse(updates.app_is_open(d))
