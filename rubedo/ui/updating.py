"""The app's side of updating: noticing a newer release, and handing over to update.py."""
import subprocess
import sys
import threading
from pathlib import Path

from PySide6.QtCore import QObject, QTimer, Qt
from PySide6.QtWidgets import QApplication, QMessageBox

from .. import VERSION, updates

ROOT = Path(__file__).resolve().parents[2]


class Updating(QObject):
    """Never updates by itself: it says that there is a newer version and waits to be asked."""

    def __init__(self, window):
        super().__init__(window)
        self.window = window
        self.available = ""
        self._found = None                        # filled in by the background look
        self._timer = QTimer(self)
        self._timer.timeout.connect(self._poll)

    def start(self):
        """Looks in the background, so starting is not slowed down."""
        userdata = self.window.settings.folder
        if not self.window.settings["check_updates"]:
            return
        self.show(updates.remembered(userdata))
        threading.Thread(target=lambda: setattr(self, "_found", updates.look(userdata)), daemon=True).start()
        self._timer.start(300)

    def _poll(self):
        if self._found is not None:
            self._timer.stop()
            self.show(self._found)

    def show(self, version):
        self.available = version
        self.window.show_update(version)

    def fetch(self):
        """Asks GitHub now; returns the release or None, telling the user about problems."""
        QApplication.setOverrideCursor(Qt.WaitCursor)
        try:
            return updates.latest()
        except updates.UpdateError as e:
            problem = str(e)
        finally:
            QApplication.restoreOverrideCursor()
        QMessageBox.warning(self.window, "Updates", problem)
        return False

    def check(self):
        """Help > Check for updates."""
        release = self.fetch()
        if release is False:
            return
        if not release or not updates.is_newer(release["version"]):
            self.show("")
            QMessageBox.information(self.window, "Updates", f"Rubedo v{VERSION} is up to date.")
            return
        self.show(release["version"])
        self.offer(release["version"])

    def update(self):
        """The notice or Help > Update."""
        release = self.fetch()
        if release is False:
            return
        if not release or not updates.is_newer(release["version"]):
            self.show("")
            QMessageBox.information(self.window, "Updates", f"Rubedo v{VERSION} is up to date.")
            return
        self.offer(release["version"])

    def offer(self, version):
        if (ROOT / ".git").exists():
            QMessageBox.information(self.window, "Updates", f"v{version} is available. This is a git "
                                    "repository (a development copy), so update it with git.")
            return
        if self.window.export_thread and self.window.export_thread.isRunning():
            QMessageBox.information(self.window, "Updates", "Wait for the export to finish, then update.")
            return
        answer = QMessageBox.question(
            self.window, "Update Rubedo", f"Version {version} is available (you have {VERSION}).\n\n"
            "Rubedo will close, update and open again. Close any other Rubedo windows too.",
            QMessageBox.Ok | QMessageBox.Cancel)
        if answer == QMessageBox.Ok:
            self.hand_over()

    def hand_over(self):
        """Saves if wanted, starts the updater and closes."""
        if not self.window.confirm_discard():
            return False
        python = Path(sys.executable)
        if python.name.lower() == "pythonw.exe":
            python = python.with_name("python.exe")
        command = [str(python), str(ROOT / "update.py"), "--restart"]
        if self.window.doc.path:
            command += ["--reopen", str(Path(self.window.doc.path).resolve())]
        try:
            subprocess.Popen(command, cwd=ROOT,
                             creationflags=getattr(subprocess, "CREATE_NEW_CONSOLE", 0))
        except OSError as e:
            QMessageBox.warning(self.window, "Updates", f"The updater could not be started: {e}")
            return False
        self.window.leaving = True               # already asked about saving
        self.window.close()
        return True
