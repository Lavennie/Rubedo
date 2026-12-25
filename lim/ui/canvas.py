"""Preview with zoom, pan and mask painting."""
import numpy as np
from PySide6.QtCore import Qt, QPointF, QRectF, Signal
from PySide6.QtGui import QImage, QPainter, QPen, QColor
from PySide6.QtWidgets import QWidget

from ..model import stamp_stroke

PREVIEW_MAX = 960


def to_qimage(rgb):
    h, w = rgb.shape[:2]
    data = np.ascontiguousarray(rgb)
    return QImage(data.data, w, h, 3 * w, QImage.Format_RGB888).copy()


class Canvas(QWidget):
    brush_changed = Signal()
    paint_toggled = Signal()
    file_dropped = Signal(str)
    errors_changed = Signal(str)

    def __init__(self, doc, renderer):
        super().__init__()
        self.doc, self.renderer = doc, renderer
        self.painting = False       # paint tool active
        self.erase = False
        self.radius = 60.0          # in full image pixels
        self.softness = 0.5
        self.show_mask = True
        self.zoom = 1.0
        self.pan = QPointF()
        self._image = None
        self._stroke = None
        self._pan_from = None
        self._mouse = None
        self._error = ""
        self.setMouseTracking(True)
        self.setAcceptDrops(True)
        self.setMinimumSize(320, 240)
        doc.changed.connect(self.refresh)
        doc.structure.connect(self.refresh)
        doc.time_changed.connect(self.refresh)

    def preview_size(self):
        h, w = self.doc.project.image.shape[:2]
        s = min(1.0, PREVIEW_MAX / max(w, h))
        return max(1, round(w * s)), max(1, round(h * s))

    def refresh(self):
        self._dirty = True
        self.update()

    def fit(self):
        self.zoom, self.pan = 1.0, QPointF()
        self.update()

    def target_rect(self):
        h, w = self.doc.project.image.shape[:2]
        s = min((self.width() - 20) / w, (self.height() - 20) / h) * self.zoom
        r = QRectF(0, 0, w * s, h * s)
        r.moveCenter(QPointF(self.width() / 2, self.height() / 2) + self.pan)
        return r

    def to_image(self, pos):
        r = self.target_rect()
        s = self.doc.project.image.shape[1] / r.width()
        return ((pos.x() - r.left()) * s - 0.5, (pos.y() - r.top()) * s - 0.5)

    def _render(self):
        live = (self._stroke["layer"], self._stroke["mask"]) if self._stroke else None
        frame = self.renderer.render(self.doc.project, self.doc.time, self.preview_size(), live)
        layer = self.doc.layer
        if self.painting and self.show_mask and layer:
            mask = live[1] if live else layer.mask
            if mask is not None:
                import cv2
                m = cv2.resize(mask, self.preview_size(), interpolation=cv2.INTER_AREA)[..., None] * 0.5
                frame = (frame * (1 - m) + np.float32([255, 40, 90]) * m).astype(np.uint8)
        self._image = to_qimage(frame)
        msg = "; ".join(f"{k}: {v}" for k, v in self.renderer.errors.items())
        if msg != self._error:
            self._error = msg
            self.errors_changed.emit(msg)

    def paintEvent(self, _):
        p = QPainter(self)
        p.fillRect(self.rect(), QColor(24, 25, 28))
        if self.doc.project.image is None:
            p.setPen(QColor(170, 170, 180))
            p.drawText(self.rect(), Qt.AlignCenter,
                       "Drop an image here, or press Ctrl+O to open one")
            return
        if getattr(self, "_dirty", True) or self._image is None:
            self._dirty = False
            self._render()
        p.setRenderHint(QPainter.SmoothPixmapTransform)
        p.drawImage(self.target_rect(), self._image)
        if self.painting and self.doc.layer and self._mouse is not None:
            r = self.radius * self.target_rect().width() / self.doc.project.image.shape[1]
            p.setRenderHint(QPainter.Antialiasing)
            for color, width in ((QColor(0, 0, 0, 180), 3), (QColor(255, 255, 255), 1)):
                p.setPen(QPen(color, width))
                p.drawEllipse(self._mouse, r, r)
                if self.softness > 0.01:
                    p.setPen(QPen(color, width, Qt.DotLine))
                    p.drawEllipse(self._mouse, r * (1 - self.softness), r * (1 - self.softness))

    # -- painting ----------------------------------------------------------
    def begin_stroke(self, point, erase):
        layer = self.doc.layer
        h, w = self.doc.project.image.shape[:2]
        if layer.mask is not None:
            base = layer.mask
        else:  # first stroke: painting starts empty, erasing starts full
            base = np.full((h, w), 1.0 if erase else 0.0, np.float32)
        self._stroke = {"layer": layer, "base": base, "mask": base.copy(), "erase": erase,
                        "buf": np.zeros((h, w), np.float32), "last": point}
        self.extend_stroke(point)

    def extend_stroke(self, point):
        s = self._stroke
        stamp_stroke(s["buf"], s["last"], point, self.radius, self.softness)
        x0, x1 = sorted((s["last"][0], point[0]))
        y0, y1 = sorted((s["last"][1], point[1]))
        r = self.radius + 2
        box = (slice(max(0, int(y0 - r)), max(0, int(y1 + r) + 1)),
               slice(max(0, int(x0 - r)), max(0, int(x1 + r) + 1)))
        base, buf = s["base"][box], s["buf"][box]
        s["mask"][box] = base * (1 - buf) if s["erase"] else np.maximum(base, buf)
        s["last"] = point
        self.refresh()

    def end_stroke(self):
        if not self._stroke:
            return
        s, self._stroke = self._stroke, None
        if s["layer"] in self.doc.project.layers:
            s["layer"].mask = s["mask"]
            self.doc.commit()
        self.doc.changed.emit()

    def mousePressEvent(self, e):
        if self.doc.project.image is None:
            return
        if e.button() == Qt.MiddleButton:
            self._pan_from = e.position() - self.pan
        elif self.painting and self.doc.layer and not self._stroke \
                and e.button() in (Qt.LeftButton, Qt.RightButton):
            erase = self.erase or e.button() == Qt.RightButton
            self.begin_stroke(self.to_image(e.position()), erase)

    def mouseMoveEvent(self, e):
        self._mouse = e.position()
        if self._pan_from is not None:
            self.pan = e.position() - self._pan_from
        if self._stroke:
            self.extend_stroke(self.to_image(e.position()))
        self.update()

    def mouseReleaseEvent(self, e):
        if e.button() == Qt.MiddleButton:
            self._pan_from = None
        else:
            self.end_stroke()

    def leaveEvent(self, _):
        self._mouse = None
        self.update()

    def wheelEvent(self, e):
        if self.doc.project.image is None:
            return
        factor = 1.0015 ** e.angleDelta().y()
        if e.modifiers() & Qt.ControlModifier and self.painting:
            self.radius = max(2.0, min(1000.0, self.radius * factor))
            self.brush_changed.emit()
        else:
            new = max(0.2, min(16.0, self.zoom * factor))
            center = QPointF(self.width() / 2, self.height() / 2)
            offset = e.position() - center - self.pan
            self.pan += offset * (1 - new / self.zoom)
            self.zoom = new
        self.update()

    def dragEnterEvent(self, e):
        if e.mimeData().hasUrls():
            e.acceptProposedAction()

    def dropEvent(self, e):
        for url in e.mimeData().urls():
            if url.isLocalFile():
                self.file_dropped.emit(url.toLocalFile())
                break
