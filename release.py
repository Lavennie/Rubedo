"""Packs what a release contains into dist/Rubedo-<version>.zip (run release.bat).

The zip gets a manifest.json listing its files and their fingerprints; the updater compares it with the
installed one to know what to replace and what to delete. Publish the zip on GitHub with the tag
v<version>."""
import hashlib
import json
import re
import subprocess
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))
from rubedo import updates                    # noqa: E402

# what a release is made of; everything else (tests, userdata, this script...) stays out
FILES = ["README.md", "Rubedo.exe", "main.py", "requirements.txt", "rubedo.pyw", "update.bat",
         "update.py"]
FOLDERS = ["effects", "launcher", "rubedo", "transitions"]
SKIP_FILES = (".pyc", ".pyo", ".tmp", ".new", ".res", ".obj")


def collect(root=ROOT):
    missing = [n for n in FILES if not (root / n).is_file()] + [n for n in FOLDERS if not (root / n).is_dir()]
    if missing:
        raise SystemExit("Missing, so nothing was packed: " + ", ".join(missing))
    names = list(FILES)
    for folder in FOLDERS:
        for path in sorted((root / folder).rglob("*")):
            if path.is_file() and "__pycache__" not in path.parts and not path.name.endswith(SKIP_FILES):
                names.append(path.relative_to(root).as_posix())
    return names


def not_in_git(names, root=ROOT):
    """Files that would be shipped although git does not know them: often something of your own."""
    try:
        out = subprocess.run(["git", "-c", "core.quotepath=off", "ls-files"], cwd=root, capture_output=True,
                             encoding="utf-8", check=True).stdout
    except (OSError, subprocess.SubprocessError):
        return []
    known = set(out.splitlines())
    return [n for n in names if n not in known] if known else []


def set_version(version, root=ROOT):
    path = root / "rubedo" / "__init__.py"
    text = path.read_bytes().decode("utf-8")
    text, count = re.subn(r'(?m)^VERSION = "[^"]*"', f'VERSION = "{version}"', text)
    if count != 1:
        raise SystemExit("VERSION was not found in rubedo/__init__.py")
    path.write_bytes(text.encode("utf-8"))


def installed_version(root=ROOT):
    return re.search(r'(?m)^VERSION = "([^"]*)"', (root / "rubedo" / "__init__.py").read_text("utf-8"))[1]


def build(version, root=ROOT, out=None):
    names = collect(root)
    contents = {}
    for name in names:
        data = (root / name).read_bytes()
        if name.endswith(".bat"):             # Windows needs these line ends
            data = data.replace(b"\r\n", b"\n").replace(b"\n", b"\r\n")
        contents[name] = data
    manifest = {"version": version,
                "files": {n: hashlib.sha256(d).hexdigest() for n, d in contents.items()}}
    out = Path(out) if out else root / "dist" / f"Rubedo-{version}.zip"
    out.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        for name, data in contents.items():
            z.writestr(f"{updates.TOP}/{name}", data)
        z.writestr(f"{updates.TOP}/{updates.MANIFEST}", json.dumps(manifest, indent=1))
    return out, len(contents)


def main():
    current = installed_version()
    answer = input(f"Version of this release (Enter for {current}): ").strip() or current
    parsed = updates.parse(answer)
    if not parsed:
        raise SystemExit("A version looks like 1.2.3. Nothing was packed.")
    version = ".".join(map(str, parsed))
    if version != current:
        print(f"The app itself still says v{current}. It must say v{version}, or it would offer this "
              "update again and again.")
        if input(f"Write {version} into rubedo/__init__.py? [y/N] ").strip().lower() != "y":
            raise SystemExit("Nothing was packed.")
    strangers = not_in_git(collect())
    if strangers:
        print("These would be in the release but are not in git:\n  " + "\n  ".join(strangers[:30]))
        if input("Include them? [y/N] ").strip().lower() != "y":
            raise SystemExit("Nothing was packed.")
    if version != current:
        set_version(version)
        print("Remember to commit rubedo/__init__.py.")
    out, count = build(version)
    print(f"\n{count} files packed into {out}\n"
          f"On GitHub: new release, tag v{version}, attach this zip, publish.")


if __name__ == "__main__":
    main()
