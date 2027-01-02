"""Templates, project settings and lyrics import."""
from pathlib import Path

from PySide6.QtCore import Qt, QThread
from PySide6.QtWidgets import (QDialog, QDialogButtonBox, QFormLayout, QHBoxLayout, QVBoxLayout, QDoubleSpinBox,
                               QListWidget, QPushButton, QLineEdit, QFileDialog, QLabel, QInputDialog,
                               QSpinBox, QProgressDialog, QApplication)

from ..edit import lyrics
from ..edit.model import TEMPLATES
from .clip_panel import color_button
from .widgets import Combo


def all_templates(settings):
    return [dict(t, background="#000000") for t in TEMPLATES] + [dict(t) for t in settings["templates"]]


def describe(t):
    return f"{t['name']}   ({t['width']} x {t['height']}, {t['fps']} fps)"


class ProjectDialog(QDialog):
    """For a new project (pick a template) and for the settings of the current one.
    solid: a new video that starts as one flat color, so it also asks how long it is."""

    def __init__(self, parent, settings, current=None, solid=False, preview=None):
        """preview(color) shows the background in the player while it is being chosen."""
        super().__init__(parent)
        self.settings = settings
        self.solid = solid
        self.setWindowTitle("New color video" if solid else
                            "New project" if current is None else "Project settings")
        self.setMinimumWidth(420)
        outer = QVBoxLayout(self)
        outer.addWidget(QLabel("Templates"))
        self.list = QListWidget()
        self.list.setMinimumHeight(230)
        outer.addWidget(self.list)
        form = QFormLayout()
        self.width, self.height, self.fps = QSpinBox(), QSpinBox(), QSpinBox()
        self.width.setRange(16, 7680)
        self.height.setRange(16, 7680)
        self.fps.setRange(1, 120)
        self.background = "#20121a" if solid else "#000000"
        def set_background(value):
            self.background = value
            if preview:
                preview(value)

        def hold():
            before = self.background
            return lambda: set_background(before)
        self.color = color_button(lambda: self.background, set_background, hold if preview else None)
        form.addRow("Width", self.width)
        form.addRow("Height", self.height)
        form.addRow("Frames per second", self.fps)
        form.addRow("Color" if solid else "Background", self.color)
        self.length = QDoubleSpinBox()
        self.length.setRange(0.1, 3600)
        self.length.setValue(10)
        self.length.setSuffix(" s")
        if solid:
            form.addRow("Length", self.length)
        outer.addLayout(form)
        row = QHBoxLayout()
        save = QPushButton("Save as template…")
        self.delete = QPushButton("Delete template")
        save.clicked.connect(self.save_template)
        self.delete.clicked.connect(self.delete_template)
        row.addWidget(save)
        row.addWidget(self.delete)
        row.addStretch()
        outer.addLayout(row)
        buttons = QDialogButtonBox(QDialogButtonBox.Ok | QDialogButtonBox.Cancel)
        buttons.button(QDialogButtonBox.Ok).setText("Create" if current is None else "Apply")
        buttons.accepted.connect(self.accept)
        buttons.rejected.connect(self.reject)
        outer.addWidget(buttons)
        self.list.currentRowChanged.connect(self.picked)
        self.list.itemDoubleClicked.connect(lambda _: self.accept())
        self.fill()
        if current is None:
            self.list.setCurrentRow(0)
        else:
            self.show_values(current)
            self.delete.setEnabled(False)

    def fill(self):
        self.templates = all_templates(self.settings)
        self.list.blockSignals(True)
        self.list.clear()
        self.list.addItems([describe(t) for t in self.templates])
        self.list.blockSignals(False)

    def show_values(self, t):
        self.width.setValue(t["width"])
        self.height.setValue(t["height"])
        self.fps.setValue(t["fps"])
        if not self.solid:              # a size template must not take the chosen color away
            self.background = t.get("background", "#000000")
            self.color.refresh()

    def picked(self, row):
        if 0 <= row < len(self.templates):
            self.show_values(self.templates[row])
        self.delete.setEnabled(row >= len(TEMPLATES))

    def values(self):
        return {"width": self.width.value() // 2 * 2, "height": self.height.value() // 2 * 2,
                "fps": self.fps.value(), "background": self.background}

    def save_template(self, name=None):
        if not isinstance(name, str):
            name, ok = QInputDialog.getText(self, "Save template", "Name:")
            if not ok:
                return
        name = name.strip()
        if not name:
            return
        mine = [t for t in self.settings["templates"] if t["name"] != name]
        self.settings["templates"] = mine + [dict(self.values(), name=name)]
        self.settings.save()
        self.fill()
        self.list.setCurrentRow(len(self.templates) - 1)

    def delete_template(self):
        row = self.list.currentRow() - len(TEMPLATES)
        if row >= 0:
            mine = list(self.settings["templates"])
            del mine[row]
            self.settings["templates"] = mine
            self.settings.save()
            self.fill()
            self.list.setCurrentRow(0)


class Worker(QThread):
    def __init__(self, fn):
        super().__init__()
        self.fn, self.result, self.error = fn, None, None

    def run(self):
        try:
            self.result = self.fn()
        except Exception as e:
            self.error = e


def run_busy(parent, text, fn):
    """Runs a slow function without freezing the window."""
    worker = Worker(fn)
    box = QProgressDialog(text, "", 0, 0, parent)
    box.setCancelButton(None)
    box.setWindowModality(Qt.ApplicationModal)
    box.setMinimumDuration(300)
    worker.start()
    while not worker.wait(30):
        QApplication.processEvents()
    box.close()
    if worker.error:
        raise worker.error
    return worker.result


class LyricsDialog(QDialog):
    def __init__(self, parent, tracks, chosen, has_mark, has_sound):
        super().__init__(parent)
        self.setWindowTitle("Import lyrics")
        self.setMinimumWidth(560)
        form = QFormLayout(self)
        help_ = QLabel("One line of text per line of the song.\n"
                       "<Name> switches the singer for everything after it.\n"
                       "A line starting with & is sung at the same time as the line before.\n"
                       "Files with time stamps like [01:12.50] keep their times.")
        form.addRow(help_)
        row = QHBoxLayout()
        self.path = QLineEdit()
        browse = QPushButton("Browse…")
        browse.clicked.connect(self.browse)
        row.addWidget(self.path, 1)
        row.addWidget(browse)
        form.addRow("Lyrics file", row)
        self.found = QLabel("No file chosen")
        self.found.setWordWrap(True)
        form.addRow(self.found)
        self.track = Combo()
        for track in tracks:
            self.track.addItem(track.name, track)
        self.track.addItem("New lyrics track", None)
        self.track.setCurrentIndex(self.track.findData(chosen) if chosen in tracks else len(tracks) if not tracks else 0)
        form.addRow("Add to", self.track)
        self.method = Combo()
        if has_sound:
            self.method.addItem("Follow the sound (guesses where someone sings)", "sound")
        self.method.addItem("Spread evenly by line length", "even")
        self.method.addItem("Speech recognition (needs faster-whisper)", "whisper")
        if not (has_sound and lyrics.whisper_available()):
            item = self.method.model().item(self.method.count() - 1)
            item.setEnabled(False)
        form.addRow("Timing", self.method)
        self.range = Combo()
        self.range.addItem("The whole video", "all")
        if has_mark:
            self.range.addItem("Only the marked section", "mark")
            self.range.setCurrentIndex(1)
        form.addRow("Between", self.range)
        tip = QLabel("Tip: Shift+drag on the timeline ruler first to mark where the singing is "
                     "(without the intro and outro). The timing is a first guess: drag the blocks to fix it.")
        tip.setWordWrap(True)
        form.addRow(tip)
        self.buttons = QDialogButtonBox(QDialogButtonBox.Ok | QDialogButtonBox.Cancel)
        self.buttons.accepted.connect(self.accept)
        self.buttons.rejected.connect(self.reject)
        form.addRow(self.buttons)
        self.lines = []
        self.path.textChanged.connect(self.load)
        self.buttons.button(QDialogButtonBox.Ok).setEnabled(False)

    def browse(self):
        path, _ = QFileDialog.getOpenFileName(self, "Lyrics file", "",
                                              "Lyrics (*.txt *.lrc);;All files (*)")
        if path:
            self.path.setText(path)

    def load(self, path):
        self.lines = []
        message = "No file chosen"
        if path:
            try:
                raw = Path(path).read_bytes()
                if len(raw) > 2_000_000:
                    raise ValueError("this is too big to be a lyrics file")
                try:
                    text = raw.decode("utf-8-sig")
                except UnicodeDecodeError:
                    text = raw.decode("cp1250", errors="replace")
                self.lines = lyrics.parse(text)
                singers = list(dict.fromkeys(line["singer"] for line in self.lines))
                stamped = sum(line["time"] is not None for line in self.lines)
                message = (f"{len(self.lines)} lines, singers: {', '.join(singers)}" if self.lines
                           else "No lines found in this file")
                if stamped:
                    message += f". {stamped} lines have time stamps, which are used."
            except (OSError, ValueError) as e:
                message = f"Could not read: {e}"
        self.found.setText(message)
        self.buttons.button(QDialogButtonBox.Ok).setEnabled(bool(self.lines))
