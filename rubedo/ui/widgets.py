"""Small reusable controls."""
from pathlib import Path

from PySide6.QtCore import Qt, Signal, QTimer, QSize, QPoint, QPointF, QRectF
from PySide6.QtGui import QValidator, QPainter, QPalette, QPen, QColor, QFont, QIcon, QPixmap
from PySide6.QtWidgets import (QLabel, QDoubleSpinBox, QComboBox, QStyledItemDelegate, QStyle)

from .. import themes


def effect_icon(icon):
    """A menu icon from an image file or an emoji, always the same size."""
    if icon and Path(icon).is_file():
        return QIcon(icon)
    pm = QPixmap(64, 64)
    pm.fill(Qt.transparent)
    if icon:
        painter = QPainter(pm)
        font = QFont()
        font.setPixelSize(48)
        painter.setFont(font)
        painter.setPen(themes.c("text"))
        painter.drawText(pm.rect(), Qt.AlignCenter, icon)
        painter.end()
    return QIcon(pm)


class ScrubLabel(QLabel):
    """A name you can drag left/right to change its value (Shift: fine, Ctrl: fast)."""
    started = Signal()
    moved = Signal(float)      # pixels from the start, already scaled by Shift/Ctrl
    finished = Signal()
    clicked = Signal(object)   # keyboard modifiers

    def __init__(self, text):
        super().__init__(text)
        self.setCursor(Qt.SizeHorCursor)
        self.setToolTip("Drag left/right to change. Shift: fine, Ctrl: fast.")
        self._x = None
        self._dragging = False

    def mousePressEvent(self, e):
        if e.button() == Qt.LeftButton:
            self._x, self._dragging = e.globalPosition().x(), False

    def mouseMoveEvent(self, e):
        if self._x is None:
            return
        dx = e.globalPosition().x() - self._x
        if not self._dragging and abs(dx) >= 3:
            self._dragging = True
            self.started.emit()
        if self._dragging:
            mods = e.modifiers()
            self.moved.emit(dx * (0.1 if mods & Qt.ShiftModifier else
                                  5 if mods & Qt.ControlModifier else 1))

    def mouseReleaseEvent(self, e):
        if self._x is None or e.button() != Qt.LeftButton:
            return
        self._x = None
        if self._dragging:
            self.finished.emit()
        else:
            self.clicked.emit(e.modifiers())


class SpinBox(QDoubleSpinBox):
    """Can show "multiple values"; gives the keyboard back after Enter."""
    MIXED = "multiple values"

    def __init__(self):
        self.mixed = False
        super().__init__()
        self._typed = False
        self.lineEdit().textEdited.connect(lambda _: setattr(self, "_typed", True))
        self.editingFinished.connect(self._finish)

    def set_mixed(self, mixed):
        self.mixed = mixed
        self._typed = False
        self.lineEdit().setText(self.MIXED if mixed else
                                self.prefix() + self.textFromValue(self.value()) + self.suffix())

    def textFromValue(self, value):
        return self.MIXED if self.mixed else super().textFromValue(value)

    def valueFromText(self, text):
        return self.value() if text.startswith(self.MIXED) else super().valueFromText(text)

    def validate(self, text, pos):
        if text.startswith(self.MIXED):
            return QValidator.Acceptable, text, pos
        return super().validate(text, pos)

    def focusInEvent(self, e):
        super().focusInEvent(e)
        if self.mixed:
            QTimer.singleShot(0, self.selectAll)

    def _finish(self):
        # typing the value already stored for the first item still has to reach the others
        if self.mixed and self._typed:
            self._typed = False
            self.mixed = False
            self.valueChanged.emit(self.value())

    def keyPressEvent(self, e):
        super().keyPressEvent(e)
        if e.key() in (Qt.Key_Return, Qt.Key_Enter, Qt.Key_Escape):
            self.clearFocus()


def spin(lo, hi, value, step, decimals=2, suffix=""):
    s = SpinBox()
    s.setDecimals(decimals)
    s.setRange(lo, hi)
    s.setSingleStep(step)
    s.setValue(value)
    s.setSuffix(suffix)
    s.setKeyboardTracking(False)
    s.setFocusPolicy(Qt.StrongFocus)
    return s


def scrub_for(text, control, doc, per_pixel=None):
    """A draggable name for a spin box or slider."""
    label = ScrubLabel(text)
    start = [0]

    def begin():
        start[0] = control.value()
        doc.interacting = True

    def move(dx):
        step = per_pixel if per_pixel is not None else control.singleStep() / 4
        value = start[0] + dx * step
        control.setValue(round(value) if isinstance(control.value(), int) else value)

    label.started.connect(begin)
    label.moved.connect(move)
    label.finished.connect(doc.end_interaction)
    return label


class _Marked(QStyledItemDelegate):
    """Draws the drop-down list with the chosen entry ticked."""

    def __init__(self, combo):
        super().__init__(combo)
        self.combo = combo

    def initStyleOption(self, option, index):
        super().initStyleOption(option, index)
        if index.row() == self.combo.currentIndex():
            option.font.setBold(True)

    def sizeHint(self, option, index):
        size = super().sizeHint(option, index)
        return QSize(size.width() + 30, max(size.height() + 4, 20))

    def paint(self, painter, option, index):
        super().paint(painter, option, index)
        if index.row() != self.combo.currentIndex():
            return
        r, color = option.rect, option.palette.color(QPalette.Highlight)
        painter.save()
        painter.setRenderHint(QPainter.Antialiasing)
        painter.fillRect(r.x(), r.y(), 4, r.height(), color)
        if option.state & QStyle.State_Selected:          # on the highlight it must still show
            color = option.palette.color(QPalette.HighlightedText)
        painter.setPen(QPen(color, 2.2, Qt.SolidLine, Qt.RoundCap, Qt.RoundJoin))
        x, y = r.right() - 20, r.center().y()
        painter.drawPolyline([QPoint(x, y), QPoint(x + 4, y + 4), QPoint(x + 12, y - 5)])
        painter.restore()


class Combo(QComboBox):
    def __init__(self, parent=None):
        super().__init__(parent)
        self.setItemDelegate(_Marked(self))
        self.setMaxVisibleItems(20)

    def showPopup(self):
        self.view().setMinimumWidth(self.view().sizeHintForColumn(0) + 24)
        super().showPopup()


class WheelCombo(Combo):
    """In a scrolling panel: the wheel over the marked right end steps through the choices,
    anywhere else it scrolls the panel."""
    ZONE = 30

    def __init__(self, parent=None):
        super().__init__(parent)
        self._turned = 0
        self.setToolTip("Roll the wheel over the striped right end to step through the choices")

    def in_wheel_zone(self, x):
        return x >= self.width() - self.ZONE

    def wheelEvent(self, event):
        if not self.in_wheel_zone(event.position().x()) or not self.isEnabled():
            event.ignore()
            return
        event.accept()
        self._turned += event.angleDelta().y()
        steps = int(self._turned / 120)
        if not steps:
            return
        self._turned -= steps * 120
        row = 0 if self.currentIndex() < 0 else max(0, min(self.count() - 1, self.currentIndex() - steps))
        if row != self.currentIndex():
            self.setCurrentIndex(row)
            self.activated.emit(row)

    def paintEvent(self, event):
        super().paintEvent(event)
        p = QPainter(self)
        p.setRenderHint(QPainter.Antialiasing)
        color = self.palette().color(QPalette.Highlight)
        zone = QRectF(self.width() - self.ZONE, 1.5, self.ZONE - 1.5, self.height() - 3)
        p.setPen(Qt.NoPen)
        p.setBrush(self.palette().color(QPalette.Button))
        p.drawRoundedRect(zone, 3, 3)
        tint = QColor(color)
        tint.setAlpha(70)
        p.setBrush(tint)
        p.drawRoundedRect(zone, 3, 3)
        p.setPen(QPen(color, 1.6))
        p.drawLine(QPointF(zone.left(), zone.top()), QPointF(zone.left(), zone.bottom()))
        p.setPen(Qt.NoPen)
        p.setBrush(self.palette().color(QPalette.ButtonText))
        cx, cy = zone.center().x(), zone.center().y()
        for way in (-1, 1):                             # arrows up and down: "roll here"
            p.drawPolygon([QPointF(cx - 5, cy + way * 2), QPointF(cx + 5, cy + way * 2),
                           QPointF(cx, cy + way * 8)])
