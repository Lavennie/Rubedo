"""Looking for a newer release on GitHub and installing it. Standard library only: the loading screen
and update.py use this before (or without) anything else being installed.

A release zip holds one folder, "Rubedo", with manifest.json in it: every file of that version and its
SHA-256. Comparing the installed manifest with the new one says what to replace and what to delete.
Files that are in neither are yours and are never touched."""
import hashlib
import io
import json
import os
import re
import shutil
import ssl
import subprocess
import tempfile
import time
import urllib.error
import urllib.request
import zipfile
from pathlib import Path, PurePosixPath

from . import REPO, VERSION

API = f"https://api.github.com/repos/{REPO}/releases/latest"
MANIFEST = "manifest.json"
TOP = "Rubedo"                                   # the folder inside the zip
YOURS = ("userdata", ".venv", ".git", "splash.png")        # never written, never deleted
PLUGINS = ("effects", "transitions")             # your own folders may sit next to the app's
LARGEST = 500 * 1024 * 1024


class UpdateError(Exception):
    pass


# ---- looking ----

def parse(version):
    """"v1.2.3" -> (1, 2, 3), or None."""
    found = re.fullmatch(r"v?(\d+)\.(\d+)\.(\d+)", str(version).strip())
    return tuple(int(n) for n in found.groups()) if found else None


def is_newer(version, than=VERSION):
    return bool(parse(version)) and parse(version) > parse(than)


HEADERS = {"User-Agent": f"Rubedo/{VERSION}", "Accept": "application/vnd.github+json"}


def _open(url, timeout):
    try:
        return urllib.request.urlopen(urllib.request.Request(url, headers=HEADERS), timeout=timeout)
    except urllib.error.URLError as e:
        # Python on Windows checks certificates against a copy of the system's list, which can hold
        # expired entries and miss current ones. Windows' own curl asks Windows itself to check.
        curl = system_curl()
        if not (isinstance(e.reason, ssl.SSLCertVerificationError) and curl and url.startswith("https://")):
            raise
        return _with_curl(curl, url, timeout)


def system_curl():
    """curl.exe as shipped with Windows 10 and 11, or None. Only the one in System32 is trusted."""
    if os.name != "nt":
        return None
    path = os.path.join(os.environ.get("SystemRoot", r"C:\Windows"), "System32", "curl.exe")
    return path if os.path.isfile(path) else None


def _with_curl(curl, url, timeout):
    """The same request made by curl, returned like urlopen's answer. Certificates are still checked."""
    handle, name = tempfile.mkstemp(prefix="rubedo_net_")
    os.close(handle)
    command = [curl, "--silent", "--show-error", "--location", "--proto", "=https", "--proto-redir", "=https",
               "--connect-timeout", str(timeout), "--speed-limit", "1", "--speed-time", str(timeout),
               "--max-filesize", str(LARGEST), "--output", name, "--write-out", "%{http_code}"]
    for key, value in HEADERS.items():
        command += ["--header", f"{key}: {value}"]
    try:
        done = subprocess.run([*command, url], stdin=subprocess.DEVNULL, capture_output=True, text=True,
                              errors="replace", creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        if done.returncode:
            raise OSError(done.stderr.strip() or f"curl failed with code {done.returncode}")
        status = int(done.stdout.strip() or 0)
        if status >= 400:
            raise urllib.error.HTTPError(url, status, "request refused", {}, None)
        return io.BytesIO(Path(name).read_bytes())
    finally:
        Path(name).unlink(missing_ok=True)


def latest(timeout=8, url=API):
    """The newest release as {"version", "url", "size", "digest"}, or None when there is none."""
    try:
        with _open(url, timeout) as answer:
            data = json.loads(answer.read(4 * 1024 * 1024))
    except urllib.error.HTTPError as e:
        if e.code == 404:                        # no release yet
            return None
        raise UpdateError(f"GitHub answered with error {e.code}. Try again later.") from e
    except (OSError, ValueError) as e:
        hint = ("\nCheck that the computer's date is right. An antivirus that inspects secure "
                "connections can also cause this.") if "certificate" in str(e).lower() else ""
        raise UpdateError(f"GitHub could not be reached: {e}{hint}") from e
    version = parse(data.get("tag_name", ""))
    if not version:
        raise UpdateError(f"The latest release has an unexpected tag: {data.get('tag_name')!r}")
    for asset in data.get("assets", []):
        if re.fullmatch(r"Rubedo.*\.zip", asset.get("name", ""), re.IGNORECASE):
            return {"version": ".".join(map(str, version)), "url": asset["browser_download_url"],
                    "size": asset.get("size", 0), "digest": asset.get("digest") or ""}
    raise UpdateError("The latest release has no Rubedo zip attached.")


def remembered(userdata):
    """The newer version seen last time, or "" (known at once, without the internet)."""
    try:
        version = json.loads((Path(userdata) / "update.json").read_text(encoding="utf-8"))["version"]
    except (OSError, ValueError, KeyError, TypeError):
        return ""
    return version if is_newer(version) else ""


def look(userdata, timeout=8):
    """For the start of the app: the newer version or "". Never raises."""
    try:
        release = latest(timeout)
    except Exception:                            # offline is not worth a message
        return remembered(userdata)
    version = release["version"] if release else ""
    try:
        Path(userdata).mkdir(parents=True, exist_ok=True)
        (Path(userdata) / "update.json").write_text(json.dumps({"version": version}), encoding="utf-8")
    except OSError:
        pass
    return version if is_newer(version) else ""


def wanted(userdata):
    """Whether the settings allow looking at start (they do unless switched off)."""
    try:
        text = (Path(userdata) / "settings.json").read_text(encoding="utf-8-sig")
        return json.loads(text).get("check_updates", True) is not False
    except (OSError, ValueError, AttributeError):
        return True


# ---- knowing whether the app is open ----

def _lock(handle):
    if os.name == "nt":
        import msvcrt
        msvcrt.locking(handle.fileno(), msvcrt.LK_NBLCK, 1)
    else:
        import fcntl
        fcntl.flock(handle, fcntl.LOCK_EX | fcntl.LOCK_NB)


def mark_running(userdata):
    """Keep the returned file open for as long as the app runs."""
    try:
        folder = Path(userdata) / "running"
        folder.mkdir(parents=True, exist_ok=True)
        handle = open(folder / f"{os.getpid()}.lock", "w")
        _lock(handle)
        return handle
    except OSError:
        return None


def app_is_open(userdata):
    for path in (Path(userdata) / "running").glob("*.lock"):
        try:
            with open(path, "r+") as handle:
                _lock(handle)
            path.unlink()                        # left over from a run that is gone
        except OSError:
            return True
    return False


# ---- installing ----

def file_hash(path):
    digest = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def safe_name(name):
    """A relative path that stays inside the app folder and outside what is yours."""
    path = PurePosixPath(name)
    if (not name or "\\" in name or ":" in name or path.is_absolute() or ".." in path.parts
            or path.parts[0].rstrip(". ").lower() in YOURS or name.lower() == MANIFEST):
        return False
    return True


def read_manifest(root):
    """{relative path: hash} of the installed version, empty when there is none."""
    try:
        files = json.loads((Path(root) / MANIFEST).read_text(encoding="utf-8"))["files"]
        return {name: str(value) for name, value in files.items() if safe_name(name)}
    except (OSError, ValueError, KeyError, TypeError, AttributeError):
        return {}


def download(release, target, progress=lambda done, total: None, timeout=30):
    total, done, digest = release.get("size") or 0, 0, hashlib.sha256()
    try:
        with _open(release["url"], timeout) as answer, open(target, "wb") as out:
            for block in iter(lambda: answer.read(1 << 16), b""):
                done += len(block)
                if done > LARGEST:
                    raise UpdateError("The download is far too large; it was stopped.")
                out.write(block)
                digest.update(block)
                progress(done, total)
    except (OSError, ValueError) as e:
        raise UpdateError(f"The download failed: {e}") from e
    if total and done != total:
        raise UpdateError("The download is incomplete. Try again.")
    expected = release.get("digest", "")
    if expected.startswith("sha256:") and expected[7:].lower() != digest.hexdigest():
        raise UpdateError("The download does not match what GitHub lists. Try again.")


def unpack(zip_path, folder, version=None):
    """Unpacks a release and checks it. Returns (its folder, {name: hash})."""
    folder = Path(folder)
    try:
        with zipfile.ZipFile(zip_path) as z:
            data = json.loads(z.read(f"{TOP}/{MANIFEST}"))
            files = data["files"]
            if version and data["version"] != version:
                raise UpdateError(f"The zip says it is v{data['version']}, but the release is v{version}. "
                                  "Nothing was changed.")
            for name, expected in files.items():
                if not safe_name(name):
                    raise UpdateError(f"The release lists a file it may not contain: {name}")
                content = z.read(f"{TOP}/{name}")
                if hashlib.sha256(content).hexdigest() != expected:
                    raise UpdateError(f"A file in the release is damaged: {name}")
                target = folder / name
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(content)
            (folder / MANIFEST).write_text(json.dumps(data, indent=1), encoding="utf-8")
    except (zipfile.BadZipFile, KeyError, ValueError, TypeError, AttributeError) as e:
        raise UpdateError(f"This is not a Rubedo release zip: {e}") from e
    return folder, files


def your_plugins(root, new, old):
    """Folders of your own effects and transitions that have the same name as a new one of the app."""
    if not old:
        return set()
    shipped = {"/".join(name.split("/")[:2]).lower() for name in old}
    found = set()
    for name in new:
        parts = name.split("/")
        if len(parts) < 3 or parts[0] not in PLUGINS:
            continue
        key = "/".join(parts[:2])
        folder = Path(root) / key
        if key.lower() in shipped or not folder.is_dir():
            continue
        own = [f for f in folder.rglob("*") if f.is_file() and "__pycache__" not in f.parts]
        if any(f.relative_to(root).as_posix() not in new
               or file_hash(f) != new[f.relative_to(root).as_posix()] for f in own):
            found.add(key)
    return found


def _copy(source, target):
    target.parent.mkdir(parents=True, exist_ok=True)
    part = target.with_name(target.name + ".new")
    shutil.copyfile(source, part)
    os.replace(part, target)


def _prune(root, folder):
    """Removes folders that deleting files has left empty (Python's caches do not count)."""
    while folder != root and folder.is_dir():
        if any(item.name != "__pycache__" for item in folder.iterdir()):
            return
        shutil.rmtree(folder, ignore_errors=True)
        folder = folder.parent


def install(root, zip_path, version=None):
    """Puts the release over the app in `root`. All or nothing: a failure restores what was there.
    Returns {"written", "deleted", "kept" (your folders), "backed_up" (your versions), "backup"}."""
    root = Path(root).resolve()
    if (root / ".git").exists():
        raise UpdateError("This folder is a git repository (your development copy). "
                          "Use git to update it; nothing was changed.")
    with tempfile.TemporaryDirectory(prefix="rubedo_update_") as temp:
        source, new = unpack(zip_path, Path(temp) / "new", version)
        old = read_manifest(root)
        kept = your_plugins(root, new, old)
        new = {n: h for n, h in new.items() if "/".join(n.split("/")[:2]) not in kept}
        lower = {n.lower() for n in new}
        deletes = [n for n in old if n.lower() not in lower and (root / n).is_file()]
        writes = [n for n, h in new.items() if not (root / n).is_file() or file_hash(root / n) != h]

        # what you changed (or, without a list of the old version, everything replaced) is copied aside
        yours = [n for n in writes + deletes
                 if (root / n).is_file() and file_hash(root / n) != old.get(n)]
        backup = root / "userdata" / "update_backup" / f"{VERSION}-{time.strftime('%Y%m%d-%H%M%S')}"
        for n in yours:
            _copy(root / n, backup / n)
        for extra in ("settings.json", "themes"):          # in case the new version rewrites them
            item = root / "userdata" / extra
            if item.is_file():
                _copy(item, backup / "userdata" / extra)
            elif item.is_dir():
                shutil.copytree(item, backup / "userdata" / extra, dirs_exist_ok=True)

        undo = Path(temp) / "undo"
        existed = []
        for n in [*deletes, *writes, MANIFEST]:
            if (root / n).is_file():
                _copy(root / n, undo / n)
                existed.append(n)
        try:
            for n in deletes:                    # first, so a change of upper and lower case works
                (root / n).unlink()
                _prune(root, (root / n).parent)
            for n in writes:
                _copy(source / n, root / n)
            listed = json.loads((source / MANIFEST).read_text(encoding="utf-8"))
            listed["files"] = new
            (Path(temp) / MANIFEST).write_text(json.dumps(listed, indent=1), encoding="utf-8")
            _copy(Path(temp) / MANIFEST, root / MANIFEST)
        except BaseException as e:
            failed = []
            for n in [*writes, MANIFEST]:
                if n not in existed:
                    try:
                        (root / n).unlink(missing_ok=True)
                        _prune(root, (root / n).parent)
                    except OSError:
                        failed.append(n)
            for n in existed:
                try:
                    if not (root / n).is_file() or file_hash(root / n) != file_hash(undo / n):
                        _copy(undo / n, root / n)
                except OSError:
                    failed.append(n)
            if failed:
                rescue = backup / "before_update"
                shutil.copytree(undo, rescue, dirs_exist_ok=True)
                raise UpdateError(f"The update failed ({e}) and some files could not be restored. "
                                  f"The previous ones are in {rescue}") from e
            raise UpdateError(f"The update failed and the previous version was restored: {e}") from e
    return {"written": writes, "deleted": deletes, "kept": sorted(kept), "backed_up": yours,
            "backup": str(backup) if backup.exists() else ""}
