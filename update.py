"""Updates Rubedo to the newest release: run update.bat, or choose Help > Update in the app.

Keeps userdata/, .venv/, splash.png and your own effects and transitions. The work is done in
rubedo/updates.py. Standard library only.

  --restart        start Rubedo again afterwards
  --reopen FILE    ...and open this project
"""
import argparse
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))
from rubedo import VERSION, updates          # noqa: E402  (loaded before any file is replaced)


def say(text=""):
    print(text, flush=True)


def wait_until_closed(userdata, seconds=600):
    if not updates.app_is_open(userdata):
        return
    say("Waiting for Rubedo to close...")
    end = time.time() + seconds
    while updates.app_is_open(userdata):
        if time.time() > end:
            raise updates.UpdateError("Rubedo is still open. Close it and run the update again.")
        time.sleep(0.5)


def show_progress(done, total):
    if total:
        print(f"\r  {done * 100 // total:3d} %", end="", flush=True)


def update(root=ROOT):
    """Returns the lines worth reading afterwards (empty when there is nothing special)."""
    userdata = root / "userdata"
    if (root / ".git").exists():
        raise updates.UpdateError("This folder is a git repository (your development copy). "
                                  "Use git to update it.")
    say(f"Installed: v{VERSION}\nLooking for a newer release...")
    release = updates.latest()
    if release is None:
        say("No release has been published yet.")
        return []
    if not updates.is_newer(release["version"]):
        say("Rubedo is up to date.")
        return []
    say(f"Newer version: v{release['version']}")
    wait_until_closed(userdata)
    with tempfile.TemporaryDirectory(prefix="rubedo_download_") as temp:
        package = Path(temp) / "release.zip"
        say("Downloading...")
        updates.download(release, package, show_progress)
        say("\nInstalling...")
        wait_until_closed(userdata)          # it may have been opened while downloading
        result = updates.install(root, package, release["version"])
    say(f"Updated to v{release['version']}: {len(result['written'])} files written, "
        f"{len(result['deleted'])} removed.")
    notes = []
    for name in result["kept"]:
        notes.append(f"Kept your own {name}; the new one of the same name was not installed.")
    if result["backed_up"]:
        notes.append(f"Copies of files that differed from the release are in:\n  {result['backup']}")
    return notes


def restart(project):
    python = Path(sys.executable)
    if python.name.lower() == "python.exe":
        python = python.with_name("pythonw.exe")
    subprocess.Popen([str(python), str(ROOT / "rubedo.pyw"), *([project] if project else [])], cwd=ROOT)


def main(argv=None):
    parser = argparse.ArgumentParser(description="Update Rubedo to the newest release.")
    parser.add_argument("--restart", action="store_true")
    parser.add_argument("--reopen", default="")
    args = parser.parse_args(argv)
    failed, notes = False, []
    try:
        notes = update()
    except updates.UpdateError as e:
        failed = True
        say(f"\n{e}")
    except Exception as e:
        failed = True
        say(f"\nThe update stopped: {type(e).__name__}: {e}")
    for note in notes:
        say(note)
    if args.restart:                     # started by the app: stay only if there is something to read
        if failed or notes:
            input("\nPress Enter to start Rubedo.")
        restart(args.reopen)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
