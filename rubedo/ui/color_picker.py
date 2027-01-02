"""Colour picker (wheel, boxes in several colour spaces, named colours) and screen eyedropper."""
import math

import numpy as np
from PySide6.QtCore import Qt, Signal, QPointF, QRectF, QEventLoop, QTimer, QSignalBlocker, QSize, QEvent
from PySide6.QtGui import (QImage, QPainter, QPen, QColor, QPixmap, QIcon, QGuiApplication,
                           QCursor, QPolygonF, QPainterPath)
from PySide6.QtWidgets import (QWidget, QDialog, QVBoxLayout, QHBoxLayout, QGridLayout, QTabWidget,
                               QLabel, QSlider, QDoubleSpinBox, QLineEdit, QPushButton, QDialogButtonBox,
                               QListWidget, QListWidgetItem, QInputDialog, QMenu,
                               QToolButton)

from .. import colorspace as cs, themes
from .widgets import Combo

_settings = None


def configure(settings):
    """Where named colours are kept."""
    global _settings
    _settings = settings


def named_colors():
    out = []
    for c in (_settings["colors"] if _settings else []):
        try:
            out.append((str(c["name"]), int(str(c["color"]).lstrip("#"), 16) & 0xFFFFFF))
        except (KeyError, TypeError, ValueError):
            pass
    return out


def store_named(colors):
    if _settings:
        _settings["colors"] = [{"name": n, "color": f"#{v:06x}"} for n, v in colors]
        try:
            _settings.save()
        except OSError:
            pass


def save_named(name, value):
    store_named([c for c in named_colors() if c[0] != name] + [(name, value)])


def swatch(value, w=32, h=16):
    pm = QPixmap(w, h)
    pm.fill(QColor.fromRgb(0xFF000000 | int(value)))
    p = QPainter(pm)
    p.setPen(QColor(0, 0, 0, 120))
    p.drawRect(0, 0, w - 1, h - 1)
    p.end()
    return QIcon(pm)


def tool_icon(kind, size=64):
    """The eyedropper and the saved-colours star, drawn in the theme's accent."""
    pm = QPixmap(size, size)
    pm.fill(Qt.transparent)
    p = QPainter(pm)
    p.setRenderHint(QPainter.Antialiasing)
    p.scale(size / 64, size / 64)
    p.setPen(Qt.NoPen)
    p.setBrush(themes.c("accent"))
    if kind == "star":
        points = []
        for i in range(10):
            r, a = (29 if i % 2 == 0 else 13), math.radians(-90 + i * 36)
            points.append(QPointF(32 + r * math.cos(a), 34 + r * math.sin(a)))
        p.drawPolygon(QPolygonF(points))
    else:                                              # an eyedropper, tip to the lower left
        p.translate(32, 32)
        p.rotate(45)
        p.drawRoundedRect(QRectF(-10, -36, 20, 24), 10, 10)          # rubber bulb
        p.drawRoundedRect(QRectF(-15, -15, 30, 8), 3, 3)             # collar
        glass = QPainterPath(QPointF(-8, -6))
        for x, y in ((8, -6), (8, 20), (2.5, 35), (-2.5, 35), (-8, 20)):
            glass.lineTo(x, y)
        glass.closeSubpath()
        p.setPen(QPen(themes.c("accent"), 4.5, Qt.SolidLine, Qt.RoundCap, Qt.RoundJoin))
        p.setBrush(Qt.NoBrush)
        p.drawPath(glass)
        p.setPen(Qt.NoPen)
        p.setBrush(themes.c("accent"))
        p.drawRect(QRectF(-6, 9, 12, 14))                            # colour taken up
    p.end()
    return QIcon(pm)


def _image(rgb, alpha=None):
    h, w = rgb.shape[:2]
    data = np.empty((h, w, 4), np.uint8)
    data[..., :3] = np.clip(rgb * 255 + 0.5, 0, 255)
    data[..., 3] = 255 if alpha is None else alpha
    return QImage(data.data, w, h, 4 * w, QImage.Format_RGBA8888).copy()


def _marker(p, pos):
    p.setRenderHint(QPainter.Antialiasing)
    p.setBrush(Qt.NoBrush)
    for color, width in ((QColor(0, 0, 0), 3), (QColor(255, 255, 255), 1.5)):
        p.setPen(QPen(color, width))
        p.drawEllipse(pos, 6, 6)


class Wheel(QWidget):
    """Hue ring with a saturation/value square inside."""
    changed = Signal(float, float, float)
    SIZE, RING = 260, 26

    def __init__(self):
        super().__init__()
        self.setFixedSize(self.SIZE, self.SIZE)
        self.h, self.s, self.v = 0.0, 0.0, 0.0
        self._drag = None
        half = self.SIZE / 2
        ys, xs = np.mgrid[0:self.SIZE, 0:self.SIZE] + 0.5 - half
        d = np.hypot(xs, ys)
        hue = np.degrees(np.arctan2(-ys, xs)) % 360
        alpha = np.clip(np.minimum(half - d, d - (half - self.RING)) + 0.5, 0, 1) * 255
        self._ring = _image(cs.hsv_to_rgb(hue, 100, 100), alpha)
        side = int((half - self.RING - 6) * math.sqrt(2))
        self.square = QRectF(half - side / 2, half - side / 2, side, side)
        self._square, self._square_hue = None, None

    def set_hsv(self, h, s, v):
        self.h, self.s, self.v = h, s, v
        self.update()

    def paintEvent(self, _):
        p = QPainter(self)
        p.drawImage(0, 0, self._ring)
        side = int(self.square.width())
        if self._square_hue != self.h:
            s, v = np.meshgrid(np.linspace(0, 100, side), np.linspace(100, 0, side))
            self._square, self._square_hue = _image(cs.hsv_to_rgb(self.h, s, v)), self.h
        p.drawImage(self.square.topLeft(), self._square)
        half, r = self.SIZE / 2, self.SIZE / 2 - self.RING / 2
        a = math.radians(self.h)
        _marker(p, QPointF(half + r * math.cos(a), half - r * math.sin(a)))
        _marker(p, QPointF(self.square.left() + self.s / 100 * side,
                           self.square.top() + (1 - self.v / 100) * side))

    def mousePressEvent(self, e):
        if e.button() != Qt.LeftButton:
            return
        half = self.SIZE / 2
        d = math.hypot(e.position().x() - half, e.position().y() - half)
        self._drag = "ring" if d > half - self.RING - 3 else "square"
        self._move(e.position())

    def mouseMoveEvent(self, e):
        if self._drag:
            self._move(e.position())

    def mouseReleaseEvent(self, _):
        self._drag = None

    def _move(self, pos):
        half = self.SIZE / 2
        if self._drag == "ring":
            self.h = math.degrees(math.atan2(half - pos.y(), pos.x() - half)) % 360
        else:
            sq = self.square
            self.s = max(0.0, min(1.0, (pos.x() - sq.left()) / sq.width())) * 100
            self.v = max(0.0, min(1.0, 1 - (pos.y() - sq.top()) / sq.height())) * 100
        self.update()
        self.changed.emit(self.h, self.s, self.v)


class Field(QWidget):
    """A 2D box over two channels of a colour model."""
    changed = Signal(float, float)
    W, H = 260, 220

    def __init__(self):
        super().__init__()
        self.setFixedSize(self.W, self.H)
        self.model, self.values, self.ax, self.ay = "HSV", [0, 0, 0], 1, 2
        self._cache = (None, None)

    def show_values(self, model, values, ax, ay):
        self.model, self.values, self.ax, self.ay = model, list(values), ax, ay
        self.update()

    def paintEvent(self, _):
        p = QPainter(self)
        channels, to_rgb, _, _ = cs.MODELS[self.model]
        others = tuple(round(v, 4) for i, v in enumerate(self.values) if i not in (self.ax, self.ay))
        key = (self.model, self.ax, self.ay, others)
        if self._cache[0] != key:
            x, y = channels[self.ax], channels[self.ay]
            gx, gy = np.meshgrid(np.linspace(x[1], x[2], self.W // 2),
                                 np.linspace(y[2], y[1], self.H // 2))
            values = [np.full(gx.shape, v, float) for v in self.values]
            values[self.ax], values[self.ay] = gx, gy
            self._cache = (key, _image(np.clip(to_rgb(*values), 0, 1)))
        p.setRenderHint(QPainter.SmoothPixmapTransform)
        p.drawImage(QRectF(self.rect()), self._cache[1])
        x, y = channels[self.ax], channels[self.ay]
        _marker(p, QPointF((self.values[self.ax] - x[1]) / (x[2] - x[1]) * self.W,
                           (y[2] - self.values[self.ay]) / (y[2] - y[1]) * self.H))

    def mousePressEvent(self, e):
        if e.button() == Qt.LeftButton:
            self._move(e.position())

    def mouseMoveEvent(self, e):
        if e.buttons() & Qt.LeftButton:
            self._move(e.position())

    def _move(self, pos):
        channels = cs.MODELS[self.model][0]
        x, y = channels[self.ax], channels[self.ay]
        fx = max(0.0, min(1.0, pos.x() / self.W))
        fy = max(0.0, min(1.0, pos.y() / self.H))
        self.changed.emit(x[1] + fx * (x[2] - x[1]), y[2] - fy * (y[2] - y[1]))


class GradientSlider(QSlider):
    """A channel slider showing the colours it would give."""
    STEPS = 1000

    def __init__(self):
        super().__init__(Qt.Horizontal)
        self.setRange(0, self.STEPS)
        self.setMinimumWidth(180)
        self.setFixedHeight(20)
        self.strip = None

    def set_colors(self, rgb):
        self.strip = _image(np.clip(rgb, 0, 1)[None])
        self.update()

    def paintEvent(self, _):
        p = QPainter(self)
        r = QRectF(4, 3, self.width() - 8, self.height() - 6)
        if self.strip is not None:
            p.drawImage(r, self.strip)
        x = r.left() + self.value() / self.STEPS * r.width()
        p.setPen(QPen(QColor(0, 0, 0), 3))
        p.drawLine(QPointF(x, 1), QPointF(x, self.height() - 1))
        p.setPen(QPen(QColor(255, 255, 255), 1))
        p.drawLine(QPointF(x, 1), QPointF(x, self.height() - 1))

    def mousePressEvent(self, e):
        if e.button() == Qt.LeftButton:
            self.setSliderDown(True)
            self._move(e.position().x())

    def mouseMoveEvent(self, e):
        if self.isSliderDown():
            self._move(e.position().x())

    def mouseReleaseEvent(self, _):
        self.setSliderDown(False)

    def _move(self, x):
        self.setValue(round(max(0.0, min(1.0, (x - 4) / max(1, self.width() - 8))) * self.STEPS))


class ColorPicker(QDialog):
    changed = Signal(int)

    def __init__(self, parent, value, alpha=None):
        super().__init__(parent)
        self.setWindowTitle("Choose a colour")
        self.value = self.old = int(value)
        self.model = "HSV"
        self.channel_values = []
        outer = QHBoxLayout(self)
        left = QVBoxLayout()
        outer.addLayout(left)

        self.tabs = QTabWidget()
        wheel_page = QWidget()
        lay = QVBoxLayout(wheel_page)
        self.wheel = Wheel()
        lay.addWidget(self.wheel, 0, Qt.AlignCenter)
        lay.addStretch()
        self.tabs.addTab(wheel_page, "Wheel")
        box_page = QWidget()
        lay = QVBoxLayout(box_page)
        axes = QHBoxLayout()
        self.x_axis, self.y_axis = Combo(), Combo()
        axes.addWidget(QLabel("Across"))
        axes.addWidget(self.x_axis, 1)
        axes.addWidget(QLabel("Up"))
        axes.addWidget(self.y_axis, 1)
        lay.addLayout(axes)
        self.field = Field()
        lay.addWidget(self.field, 0, Qt.AlignCenter)
        self.tabs.addTab(box_page, "Box")
        left.addWidget(self.tabs)

        model_row = QHBoxLayout()
        model_row.addWidget(QLabel("Colour space"))
        self.models = Combo()
        self.models.addItems(list(cs.MODELS))
        model_row.addWidget(self.models, 1)
        left.addLayout(model_row)
        self.channel_grid = QGridLayout()
        left.addLayout(self.channel_grid)
        self.rows = []
        for i in range(4):
            label, slider, box = QLabel(), GradientSlider(), QDoubleSpinBox()
            box.setKeyboardTracking(False)
            box.setFixedWidth(84)
            self.channel_grid.addWidget(label, i, 0)
            self.channel_grid.addWidget(slider, i, 1)
            self.channel_grid.addWidget(box, i, 2)
            slider.valueChanged.connect(lambda v, i=i: self.slid(i, v))
            box.valueChanged.connect(lambda v, i=i: self.set_channel(i, v))
            self.rows.append((label, slider, box))

        self.alpha = None
        if alpha is not None:
            opacity = QHBoxLayout()
            opacity.addWidget(QLabel("Opacity"))
            self.alpha = QSlider(Qt.Horizontal)
            self.alpha.setRange(0, 255)
            self.alpha.setValue(alpha)
            opacity.addWidget(self.alpha, 1)
            left.addLayout(opacity)

        right = QVBoxLayout()
        outer.addLayout(right)
        preview = QHBoxLayout()
        self.old_label, self.new_label = QLabel(), QLabel()
        for label, tip in ((self.old_label, "Before"), (self.new_label, "Now")):
            label.setFixedSize(70, 44)
            label.setToolTip(tip)
            preview.addWidget(label)
        right.addLayout(preview)
        hex_row = QHBoxLayout()
        hex_row.addWidget(QLabel("Hex"))
        self.hex = QLineEdit()
        self.hex.setMaxLength(7)
        hex_row.addWidget(self.hex)
        right.addLayout(hex_row)
        self.pick_button = QPushButton("Eyedropper (anywhere on screen)")
        self.pick_button.setIcon(tool_icon("eyedropper"))
        self.pick_button.setAutoDefault(False)
        right.addWidget(self.pick_button)
        right.addWidget(QLabel("Saved colours"))
        self.names = QListWidget()
        self.names.setContextMenuPolicy(Qt.CustomContextMenu)
        self.names.setMinimumWidth(190)
        right.addWidget(self.names, 1)
        buttons_row = QHBoxLayout()
        save, remove = QPushButton("Save this colour…"), QPushButton("Delete")
        for b in (save, remove):
            b.setAutoDefault(False)
            buttons_row.addWidget(b)
        right.addLayout(buttons_row)
        buttons = QDialogButtonBox(QDialogButtonBox.Ok | QDialogButtonBox.Cancel)
        buttons.accepted.connect(self.accept)
        buttons.rejected.connect(self.reject)
        right.addWidget(buttons)

        self.wheel.changed.connect(self.from_wheel)
        self.field.changed.connect(self.from_field)
        self.models.currentTextChanged.connect(self.set_model)
        self.x_axis.currentIndexChanged.connect(lambda _: self.sync())
        self.y_axis.currentIndexChanged.connect(lambda _: self.sync())
        self.hex.editingFinished.connect(self.from_hex)
        self.pick_button.clicked.connect(self.eyedrop)
        self.names.itemClicked.connect(lambda item: self.set_value(item.data(Qt.UserRole)))
        self.names.customContextMenuRequested.connect(self.name_menu)
        save.clicked.connect(self.save_current)
        remove.clicked.connect(self.delete_current)
        self.old_label.mousePressEvent = lambda e: self.set_value(self.old)
        self.old_label.setStyleSheet(f"background: #{self.old:06x}; border: 1px solid #000;")
        self.fill_names()
        self.set_model("HSV")

    # -- the value ----------------------------------------------------------
    def set_model(self, name):
        self.model = name
        channels, _, from_rgb, axes = cs.MODELS[name]
        self.channel_values = [float(v) for v in from_rgb(cs.from_int(self.value))]
        for combo, axis in ((self.x_axis, axes[0]), (self.y_axis, axes[1])):
            with QSignalBlocker(combo):
                combo.clear()
                combo.addItems([c[0] for c in channels])
                combo.setCurrentIndex(axis)
        for i, (label, slider, box) in enumerate(self.rows):
            shown = i < len(channels)
            for w in (label, slider, box):
                w.setVisible(shown)
            if shown:
                title, lo, hi, decimals = channels[i]
                label.setText(title)
                with QSignalBlocker(box):
                    box.setDecimals(decimals)
                    box.setRange(lo, hi)
                    box.setSingleStep((hi - lo) / 100)
        self.sync()

    def set_value(self, value):
        """A colour from outside the sliders: every control follows."""
        self.value = int(value)
        from_rgb = cs.MODELS[self.model][2]
        self.channel_values = [float(v) for v in from_rgb(cs.from_int(self.value))]
        self.sync()
        self.changed.emit(self.value)

    def _from_channels(self):
        to_rgb = cs.MODELS[self.model][1]
        self.value = cs.to_int(np.clip(to_rgb(*self.channel_values), 0, 1))
        self.sync()
        self.changed.emit(self.value)

    def set_channel(self, i, v):
        if i < len(self.channel_values):
            self.channel_values[i] = float(v)
            self._from_channels()

    def slid(self, i, tick):
        _, lo, hi, _ = cs.MODELS[self.model][0][i]
        self.set_channel(i, lo + (hi - lo) * tick / GradientSlider.STEPS)

    def from_field(self, x, y):
        ax, ay = self.x_axis.currentIndex(), self.y_axis.currentIndex()
        self.channel_values[ay] = y
        self.channel_values[ax] = x
        self._from_channels()

    def from_wheel(self, h, s, v):
        if self.model == "HSV":
            self.channel_values = [h, s, v]
            self._from_channels()
        else:
            self.value = cs.to_int(cs.hsv_to_rgb(h, s, v))
            self.channel_values = [float(x) for x in
                                   cs.MODELS[self.model][2](cs.from_int(self.value))]
            self.sync(wheel=False)
            self.changed.emit(self.value)

    def from_hex(self):
        text = self.hex.text().strip().lstrip("#")
        if len(text) == 3:
            text = "".join(c * 2 for c in text)
        try:
            value = int(text, 16) if len(text) == 6 else None
        except ValueError:
            value = None
        if value is None:
            self.hex.setText(f"#{self.value:06x}")
        elif value != self.value:
            self.set_value(value)

    def sync(self, wheel=True):
        channels, to_rgb, _, _ = cs.MODELS[self.model]
        for i, (title, lo, hi, _) in enumerate(channels):
            label, slider, box = self.rows[i]
            with QSignalBlocker(box):
                box.setValue(self.channel_values[i])
            if not slider.isSliderDown():
                with QSignalBlocker(slider):
                    slider.setValue(round((self.channel_values[i] - lo) / (hi - lo)
                                          * GradientSlider.STEPS))
            values = [np.full(48, v) for v in self.channel_values]
            values[i] = np.linspace(lo, hi, 48)
            slider.set_colors(to_rgb(*values))
        self.field.show_values(self.model, self.channel_values,
                               self.x_axis.currentIndex(), self.y_axis.currentIndex())
        if wheel:
            if self.model == "HSV":
                self.wheel.set_hsv(*self.channel_values)
            else:
                h, s, v = (float(x) for x in cs.rgb_to_hsv(cs.from_int(self.value)))
                if s < 0.5:                  # keep the hue while on the grey line
                    h = self.wheel.h
                self.wheel.set_hsv(h, s, v)
        self.new_label.setStyleSheet(f"background: #{self.value:06x}; border: 1px solid #000;")
        if not self.hex.hasFocus():
            self.hex.setText(f"#{self.value:06x}")

    # -- named colours --------------------------------------------------------
    def fill_names(self):
        self.names.clear()
        for name, value in named_colors():
            item = QListWidgetItem(swatch(value), name)
            item.setData(Qt.UserRole, value)
            self.names.addItem(item)

    def save_current(self):
        name, ok = QInputDialog.getText(self, "Save colour", "Name for this colour:")
        if ok and name.strip():
            save_named(name.strip(), self.value)
            self.fill_names()

    def delete_current(self):
        item = self.names.currentItem()
        if item:
            store_named([c for c in named_colors() if c[0] != item.text()])
            self.fill_names()

    def name_menu(self, pos):
        item = self.names.itemAt(pos)
        if not item:
            return
        menu = QMenu(self)
        rename = menu.addAction("Rename…")
        replace = menu.addAction("Replace with the current colour")
        delete = menu.addAction("Delete")
        chosen = menu.exec(self.names.mapToGlobal(pos))
        colors = named_colors()
        if chosen == rename:
            name, ok = QInputDialog.getText(self, "Rename", "Name:", text=item.text())
            if ok and name.strip():
                store_named([(name.strip() if n == item.text() else n, v) for n, v in colors])
        elif chosen == replace:
            store_named([(n, self.value if n == item.text() else v) for n, v in colors])
        elif chosen == delete:
            store_named([c for c in colors if c[0] != item.text()])
        self.fill_names()

    def eyedrop(self):
        was = self.windowOpacity()
        self.setWindowOpacity(0.0)          # hidden from the screenshot, still modal
        try:
            value = pick_from_screen()
        finally:
            self.setWindowOpacity(was)
            self.activateWindow()
        if value is not None:
            self.set_value(value)


class _Lens(QWidget):
    """A frozen picture of one screen, with a magnifier following the mouse."""

    def __init__(self, session, screen, shot):
        super().__init__(None, Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool)
        self.session, self.shot = session, shot
        self.image = shot.toImage()
        self.mouse = None
        self.setGeometry(screen.geometry())
        self.setCursor(Qt.CrossCursor)
        self.setMouseTracking(True)
        self.setFocusPolicy(Qt.StrongFocus)

    def color_at(self, pos):
        x = max(0, min(self.image.width() - 1, int(pos.x() * self.image.width() / self.width())))
        y = max(0, min(self.image.height() - 1, int(pos.y() * self.image.height() / self.height())))
        return self.image.pixel(x, y) & 0xFFFFFF, x, y

    def paintEvent(self, _):
        p = QPainter(self)
        p.drawPixmap(self.rect(), self.shot)
        if self.mouse is None:
            return
        value, x, y = self.color_at(self.mouse)
        size, zoom = 11, 12
        side = size * zoom
        left, top = self.mouse.x() + 24, self.mouse.y() + 24
        if left + side + 4 > self.width():
            left = self.mouse.x() - 24 - side
        if top + side + 30 > self.height():
            top = self.mouse.y() - 40 - side
        box = QRectF(left, top, side, side)
        p.fillRect(box, QColor(0, 0, 0))
        p.drawImage(box, self.image.copy(x - size // 2, y - size // 2, size, size))
        p.setPen(QPen(QColor(255, 255, 255), 1))
        p.setBrush(Qt.NoBrush)
        p.drawRect(box)
        centre = QRectF(left + (size // 2) * zoom, top + (size // 2) * zoom, zoom, zoom)
        p.drawRect(centre)
        label = QRectF(left, top + side, side, 26)
        p.fillRect(label, QColor(20, 20, 20))
        p.fillRect(QRectF(left + 4, top + side + 4, 18, 18), QColor.fromRgb(0xFF000000 | value))
        p.drawText(label.adjusted(24, 0, 0, 0), Qt.AlignCenter, f"#{value:06x}")

    def mouseMoveEvent(self, e):
        self.mouse = e.position()
        for other in self.session.lenses:
            if other is not self and other.mouse is not None:
                other.mouse = None
                other.update()
        self.update()

    def mousePressEvent(self, e):
        if e.button() == Qt.LeftButton:
            self.session.finish(self.color_at(e.position())[0])
        else:
            self.session.finish(None)

    def keyPressEvent(self, e):
        if e.key() == Qt.Key_Escape:
            self.session.finish(None)
        elif e.key() in (Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space) and self.mouse is not None:
            self.session.finish(self.color_at(self.mouse)[0])
        elif e.key() in (Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down):
            dx = {Qt.Key_Left: -1, Qt.Key_Right: 1}.get(e.key(), 0)
            dy = {Qt.Key_Up: -1, Qt.Key_Down: 1}.get(e.key(), 0)
            QCursor.setPos(QCursor.pos().x() + dx, QCursor.pos().y() + dy)


class Eyedropper:
    def __init__(self):
        self.lenses, self.result, self.loop = [], None, QEventLoop()

    def open(self):
        shots = [(s, s.grabWindow(0)) for s in QGuiApplication.screens()]
        self.lenses = [_Lens(self, s, shot) for s, shot in shots if not shot.isNull()]
        for lens in self.lenses:
            lens.show()
            lens.raise_()
        under = next((l for l in self.lenses if l.geometry().contains(QCursor.pos())),
                     self.lenses[0] if self.lenses else None)
        if under:
            under.mouse = QPointF(under.mapFromGlobal(QCursor.pos()))
            under.activateWindow()
            under.setFocus()
            under.grabKeyboard()
        return bool(self.lenses)

    def finish(self, value):
        self.result = value
        for lens in self.lenses:
            lens.releaseKeyboard()
            lens.close()
            lens.deleteLater()
        self.lenses = []
        self.loop.quit()


def pick_from_screen():
    """The colour of any pixel on any screen, or None if cancelled."""
    wait = QEventLoop()
    QTimer.singleShot(180, wait.quit)      # let our own windows fade out first
    wait.exec()
    session = Eyedropper()
    if not session.open():
        return None
    session.loop.exec()
    return session.result


def _hex(value, alpha):
    return f"#{value:06x}" if alpha >= 255 else f"#{alpha:02x}{value:06x}"


def pick_hex(parent, text, live=None):
    """For colours stored as "#rrggbb" or "#aarrggbb". Returns the new text, or None.
    live(text) previews while choosing."""
    color = QColor(text)
    dialog = ColorPicker(parent, color.rgb() & 0xFFFFFF, color.alpha())
    if live:
        def show(_=None):
            live(_hex(dialog.value, dialog.alpha.value()))
        dialog.changed.connect(show)
        dialog.alpha.valueChanged.connect(show)
    ok = dialog.exec() == QDialog.Accepted
    value, alpha = dialog.value, dialog.alpha.value()
    dialog.deleteLater()
    return _hex(value, alpha) if ok else None


def pick_color(parent, value, live=None):
    """Returns the chosen 0xRRGGBB, or None. live(value) previews while choosing."""
    dialog = ColorPicker(parent, value)
    if live:
        dialog.changed.connect(live)
    ok = dialog.exec() == QDialog.Accepted
    result = dialog.value if ok else None
    dialog.deleteLater()
    return result


class ColorButton(QWidget):
    """Swatch button, saved-colours menu and eyedropper, for one colour value."""
    started = Signal()                   # the dialog is opening
    picked = Signal(int)                 # the final choice
    previewed = Signal(int)              # while the dialog is open
    cancelled = Signal(int)              # dialog closed without choosing: the old value

    def __init__(self):
        super().__init__()
        self.value, self.mixed = 0, False
        row = QHBoxLayout(self)
        row.setContentsMargins(0, 0, 0, 0)
        row.setSpacing(3)
        self.button = QPushButton()
        self.button.setIconSize(QSize(36, 16))
        self.button.setAutoDefault(False)
        self.button.clicked.connect(lambda _=False: self.choose())
        row.addWidget(self.button, 1)
        self.saved = QToolButton()
        self.saved.setIconSize(QSize(16, 16))
        self.saved.setToolTip("Saved colours")
        self.saved.setPopupMode(QToolButton.InstantPopup)
        menu = QMenu(self.saved)
        menu.aboutToShow.connect(lambda: self.fill_menu(menu))
        self.saved.setMenu(menu)
        row.addWidget(self.saved)
        self.drop = QToolButton()
        self.drop.setIconSize(QSize(16, 16))
        self.drop.setToolTip("Eyedropper: take a colour from anywhere on any screen")
        self.drop.clicked.connect(lambda _=False: self.eyedrop())
        row.addWidget(self.drop)
        self.paint_icons()
        self.set_value(0)

    def paint_icons(self):
        self.saved.setIcon(tool_icon("star"))
        self.drop.setIcon(tool_icon("eyedropper"))

    def changeEvent(self, e):
        if e.type() in (QEvent.StyleChange, QEvent.PaletteChange) and hasattr(self, "drop"):
            self.paint_icons()                           # the theme may have another accent
        super().changeEvent(e)

    def set_value(self, value, mixed=False):
        self.value, self.mixed = int(value), mixed
        self.button.setIcon(swatch(self.value, 36, 16))
        self.button.setText("multiple values" if mixed else f"#{self.value:06x}")

    def choose(self):
        old = self.value
        self.started.emit()
        result = pick_color(self.window(), old, self.previewed.emit)
        if result is None:
            self.cancelled.emit(old)
        else:
            self.picked.emit(result)

    def fill_menu(self, menu):
        menu.clear()
        for name, value in named_colors():
            menu.addAction(swatch(value), name, lambda v=value: self.picked.emit(v))
        if not menu.actions():
            menu.addAction("No saved colours yet").setEnabled(False)
        menu.addSeparator()
        menu.addAction("Save current colour…", self.save_current)

    def save_current(self):
        name, ok = QInputDialog.getText(self, "Save colour", "Name for this colour:")
        if ok and name.strip():
            save_named(name.strip(), self.value)

    def eyedrop(self):
        window = self.window()
        value = pick_from_screen()
        window.activateWindow()
        if value is not None:
            self.picked.emit(value)


class HexColorButton(ColorButton):
    """The same controls for a colour kept as text."""

    def __init__(self, get, set_, hold=None):
        """hold() is called before previewing and returns what puts everything back as it was."""
        self.get, self.set_, self.hold = get, set_, hold
        super().__init__()
        self.picked.connect(self._picked)
        self.refresh()

    def refresh(self):
        color = QColor(self.get())
        super().set_value(color.rgb() & 0xFFFFFF)

    def choose(self):
        restore = self.hold() if self.hold else None
        try:
            result = pick_hex(self.window(), self.get(), self.set_ if restore else None)
        finally:
            if restore:
                restore()
                self.refresh()
        if result is not None:
            self.set_(result)
            self.refresh()

    def _picked(self, value):               # saved colour or eyedropper: keep the opacity
        alpha = QColor(self.get()).alpha()
        self.set_(f"#{value:06x}" if alpha >= 255 else f"#{alpha:02x}{value:06x}")
        self.refresh()
