"""What to export (video, image sequence or single image), in which format, and which part."""
from PySide6.QtCore import Qt, Signal, QRectF, QPointF, QSignalBlocker, QTimer, QElapsedTimer
from PySide6.QtGui import QPainter, QImage, QPixmap, QPen
from PySide6.QtWidgets import (QDialog, QDialogButtonBox, QVBoxLayout, QHBoxLayout, QFormLayout, QLabel,
                               QCheckBox, QDoubleSpinBox, QPushButton, QWidget)

from .. import export as exporter, themes
from .widgets import Combo

KINDS = (("video", "Video"), ("sequence", "Image sequence"), ("image", "Single image"))
GRAB = 8
PREVIEW = (420, 236)


class RangeBar(QWidget):
    """The timeline in small: drag the two ends (or the middle) of the part to export.
    With `single`, there is one handle that picks a moment."""
    changed = Signal(float)              # the time that was just moved, for the preview

    def __init__(self, duration, frame):
        super().__init__()
        self.duration, self.frame = duration, frame       # frame: length of one frame in seconds
        self.start, self.end, self.at = 0.0, duration, 0.0
        self.single = False
        self.head = None                 # where the preview is playing
        self._drag = None
        self.setMinimumHeight(30)
        self.setCursor(Qt.PointingHandCursor)

    def x_of(self, t):
        return GRAB + t / self.duration * (self.width() - 2 * GRAB)

    def t_of(self, x):
        t = (x - GRAB) / max(1, self.width() - 2 * GRAB) * self.duration
        return max(0.0, min(self.duration, round(t / self.frame) * self.frame))

    def set_span(self, start, end):
        start = max(0.0, min(start, self.duration - self.frame))
        self.start, self.end = start, min(self.duration, max(end, start + self.frame))
        self.update()

    def set_at(self, t):
        self.at = max(0.0, min(t, self.duration))
        self.update()

    def mousePressEvent(self, e):
        x = e.position().x()
        t = self.t_of(x)
        if self.single:
            self._drag = ("at",)
        elif abs(x - self.x_of(self.start)) <= GRAB:
            self._drag = ("start",)
        elif abs(x - self.x_of(self.end)) <= GRAB:
            self._drag = ("end",)
        elif self.start < t < self.end and self.end - self.start < self.duration - 1e-6:
            self._drag = ("move", t - self.start, self.end - self.start)
        else:                                         # outside: draw a new part from here
            self._drag = ("new", t)
        if self._drag[0] != "new":
            self.mouseMoveEvent(e)

    def mouseMoveEvent(self, e):
        if not self._drag:
            return
        t = self.t_of(e.position().x())
        kind = self._drag[0]
        if kind == "at":
            self.set_at(t)
        elif kind == "start":
            self.set_span(min(t, self.end - self.frame), self.end)
            t = self.start
        elif kind == "end":
            self.set_span(self.start, max(t, self.start + self.frame))
            t = self.end
        elif kind == "new":
            self.set_span(*sorted((self._drag[1], t)))
        else:
            _, offset, length = self._drag
            start = max(0.0, min(self.duration - length, t - offset))
            self.set_span(start, start + length)
            t = self.start
        self.changed.emit(t)

    def mouseReleaseEvent(self, _):
        self._drag = None

    def paintEvent(self, _):
        p = QPainter(self)
        p.setRenderHint(QPainter.Antialiasing)
        track = QRectF(GRAB, 8, self.width() - 2 * GRAB, self.height() - 16)
        p.setPen(QPen(themes.c("border"), 1))
        p.setBrush(themes.c("timeline"))
        p.drawRoundedRect(track, 4, 4)
        accent = themes.c("accent")
        if self.single:
            handles = [self.at]
        else:
            handles = [self.start, self.end]
            p.setPen(Qt.NoPen)
            p.setBrush(accent)
            p.drawRect(QRectF(self.x_of(self.start), track.top() + 1,
                              self.x_of(self.end) - self.x_of(self.start), track.height() - 2))
        p.setPen(QPen(themes.c("text"), 1))
        p.setBrush(accent.lighter(150))
        for t in handles:
            p.drawRoundedRect(QRectF(self.x_of(t) - 4, 2, 8, self.height() - 4), 3, 3)
        if self.head is not None:
            p.setPen(QPen(themes.c("playhead"), 2))
            p.drawLine(QPointF(self.x_of(self.head), 2), QPointF(self.x_of(self.head), self.height() - 2))


class ExportDialog(QDialog):
    def __init__(self, parent, project, renderer, kind="video", mark=None, time=0.0, sound=False,
                 sound_path=None, audio=None):
        super().__init__(parent)
        self.project, self.renderer = project, renderer
        self.sound_path, self.audio = sound_path, audio      # for hearing the preview
        self.timer = QTimer(self, interval=15)
        self.timer.timeout.connect(self.tick)
        self.clock = QElapsedTimer()
        self.play_from = 0.0
        self.setWindowTitle("Export")
        self.setMinimumWidth(PREVIEW[0] + 40)
        box = QVBoxLayout(self)
        form = self.form = QFormLayout()
        box.addLayout(form)
        self.kind, self.format, self.quality, self.size = Combo(), Combo(), Combo(), Combo()
        for key, name in KINDS:
            self.kind.addItem(name, key)
        self.quality.addItems(list(exporter.QUALITY))
        for percent in (100, 75, 50, 25):
            w, h = exporter.output_size(project, percent)
            self.size.addItem(f"{percent}%  ({w} x {h})", percent)
        form.addRow("Export", self.kind)
        form.addRow("Format", self.format)
        form.addRow("Quality", self.quality)
        form.addRow("Size", self.size)
        self.sound = QCheckBox("Include sound")
        self.sound.setChecked(True)
        self.has_sound = sound
        form.addRow(self.sound)

        self.preview = QLabel()
        self.preview.setAlignment(Qt.AlignCenter)
        self.preview.setMinimumHeight(PREVIEW[1])
        box.addWidget(self.preview)
        duration, frame = project.duration, 1 / project.fps
        self.bar = RangeBar(duration, frame)
        box.addWidget(self.bar)
        row = QHBoxLayout()
        self.setMinimumWidth(600)
        self.play_button = QPushButton("Play")
        self.play_button.setAutoDefault(False)
        self.play_button.clicked.connect(lambda _=False: self.toggle_play())
        row.addWidget(self.play_button)
        self.first, self.last = QDoubleSpinBox(), QDoubleSpinBox()
        for spin in (self.first, self.last):
            spin.setRange(0, duration)
            spin.setDecimals(2)
            spin.setSingleStep(frame)
            spin.setSuffix(" s")
            spin.setKeyboardTracking(False)
        self.first_label, self.last_label = QLabel("From"), QLabel("To")
        row.addWidget(self.first_label)
        row.addWidget(self.first)
        row.addWidget(self.last_label)
        row.addWidget(self.last)
        self.whole = QPushButton("Whole timeline")
        self.whole.clicked.connect(lambda: self.choose(0.0, duration))
        self.whole.setAutoDefault(False)
        self.looped = QPushButton("Looped part")
        self.looped.setToolTip("Take the part you marked for looping in the preview")
        self.looped.setAutoDefault(False)
        self.looped.clicked.connect(lambda: self.choose(*mark))
        row.addStretch()
        if mark:
            row.addWidget(self.looped)
        row.addWidget(self.whole)
        box.addLayout(row)
        self.info = QLabel()
        box.addWidget(self.info)
        self.finished.connect(lambda _: self.stop())
        buttons = QDialogButtonBox(QDialogButtonBox.Ok | QDialogButtonBox.Cancel)
        buttons.button(QDialogButtonBox.Ok).setText("Export…")
        buttons.accepted.connect(self.accept)
        buttons.rejected.connect(self.reject)
        box.addWidget(buttons)

        self.bar.set_span(0.0, duration)          # looping is for the preview only
        self.bar.set_at(min(time, duration - frame))
        self.kind.currentIndexChanged.connect(self.kind_changed)
        self.format.currentIndexChanged.connect(self.update_state)
        self.bar.changed.connect(self.dragged)
        self.first.valueChanged.connect(self.typed)
        self.last.valueChanged.connect(self.typed)
        self.kind.setCurrentIndex(self.kind.findData(kind))
        self.kind_changed()

    # -- what is chosen ----------------------------------------------------------
    def span(self):
        return self.bar.start, self.bar.end

    def at(self):
        return self.bar.at

    def extension(self):
        if self.kind.currentData() == "video":
            return exporter.FORMATS[self.format.currentData()][0]
        return exporter.IMAGE_FORMATS[self.format.currentData()]

    def choose(self, start, end):
        self.stop()
        self.bar.head = None
        self.bar.set_span(start, end)
        self.moved(self.bar.start)

    # -- keeping the window in step ------------------------------------------------
    def kind_changed(self, *_):
        self.stop()
        kind = self.kind.currentData()
        with QSignalBlocker(self.format):
            self.format.clear()
            if kind == "video":
                for name, (_, args) in exporter.FORMATS.items():
                    if args is not None:
                        self.format.addItem("GIF (animated)" if name == "Animated GIF" else name, name)
            else:
                for name in exporter.IMAGE_FORMATS:
                    self.format.addItem(name, name)
        single = kind == "image"
        self.bar.single = single
        self.first_label.setText("Moment" if single else "From")
        for widget in (self.last_label, self.last, self.whole, self.looped):
            widget.setVisible(not single)
        self.bar.update()
        self.update_state()
        self.moved(self.bar.at if single else self.bar.start)

    def update_state(self, *_):
        kind, fmt = self.kind.currentData(), self.format.currentData()
        self.quality.setEnabled(fmt.startswith(("MP4", "WebM")) if kind == "video" else fmt in ("JPEG", "WebP"))
        self.form.setRowVisible(self.sound, kind == "video" and self.has_sound)
        self.sound.setEnabled(kind == "video" and self.extension() in exporter.AUDIO)
        self.describe()

    def describe(self):
        start, end = self.span()
        frames = len(exporter.frame_range(self.project, self.span()))
        self.info.setText({"video": f"{end - start:.2f} s, {frames} frames",
                           "sequence": f"{frames} images, in a new folder",
                           "image": "One picture of the moment shown above"}[self.kind.currentData()])

    def typed(self, *_):
        self.stop()
        if self.bar.single:
            self.bar.set_at(self.first.value())
            self.moved(self.bar.at)
        else:
            moved_end = self.sender() is self.last
            self.bar.set_span(self.first.value(), self.last.value())
            self.moved(self.bar.end if moved_end else self.bar.start)

    # -- playing the preview -------------------------------------------------------
    def play_span(self):
        """What plays: the part to export, or everything while choosing a single picture."""
        return (0.0, self.bar.duration) if self.bar.single else self.span()

    def toggle_play(self):
        if self.timer.isActive():
            return self.stop()
        start, end = self.play_span()
        t = self.bar.at if self.bar.single else self.bar.head
        if t is None or not start <= t < end - self.bar.frame:
            t = start
        path = self.sound_path() if self.sound_path else None
        self.play_from = self.bar.head = t
        self.play_button.setText("Pause")
        self.clock.start()
        self.timer.start()
        if self.audio and path:
            self.audio.play(path, t)

    def tick(self):
        start, end = self.play_span()
        t = start + (self.play_from - start + self.clock.elapsed() / 1000) % max(end - start, self.bar.frame)
        if self.bar.single:                  # pausing leaves this moment chosen
            self.bar.set_at(min(t, self.bar.duration - self.bar.frame))
            with QSignalBlocker(self.first):
                self.first.setValue(self.bar.at)
        self.bar.head = t
        self.bar.update()
        self.show_frame(t)
        if self.audio:
            self.audio.sync(t)

    def stop(self):
        if self.timer.isActive():
            self.timer.stop()
            self.play_button.setText("Play")
            if self.audio:
                self.audio.stop()

    def dragged(self, t):
        self.stop()
        self.bar.head = None
        self.moved(t)

    def moved(self, t):
        values = (self.bar.at, 0) if self.bar.single else self.span()
        for spin, value in zip((self.first, self.last), values):
            with QSignalBlocker(spin):
                spin.setValue(value)
        self.describe()
        self.show_frame(min(t, self.bar.duration - self.bar.frame))

    def show_frame(self, t):
        w, h = self.project.size
        scale = min(PREVIEW[0] / w, PREVIEW[1] / h, 1.0)
        size = max(2, round(w * scale)), max(2, round(h * scale))
        try:
            frame = self.renderer.render(self.project, max(0.0, t), size).copy(order="C")
        except Exception as e:
            self.preview.setText(str(e))
            return
        image = QImage(frame.data, frame.shape[1], frame.shape[0], frame.strides[0], QImage.Format_RGB888)
        self.preview.setPixmap(QPixmap.fromImage(image.copy()))
