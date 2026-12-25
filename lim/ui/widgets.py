"""Small reusable controls."""
from PySide6.QtCore import Qt, Signal
from PySide6.QtWidgets import QLabel, QDoubleSpinBox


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
    """Gives the keyboard back after Enter, so shortcuts like Space work again."""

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
