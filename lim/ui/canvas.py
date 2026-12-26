"""Preview with zoom, pan and mask painting."""
import cv2
import numpy as np
from PySide6.QtCore import Qt, QPointF, QRectF, Signal
from PySide6.QtGui import QImage, QPainter, QPen, QColor
from PySide6.QtWidgets import QWidget

from .. import themes
from ..model import stamp_stroke
from .document import MASK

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
        self.radius = 60.0          # in full size pixels
        self.softness = 0.5
        self.show_mask = True
        self.zoom = 1.0
        self.pan = QPointF()
        self._image = None
        self._dirty = True
        self._stroke = None
        self._pan_from = None
        self._mouse = None
        self._error = ""
        self.setMouseTracking(True)
        self.setAcceptDrops(True)
        self.setFocusPolicy(Qt.ClickFocus)
        self.setMinimumSize(320, 240)
        doc.changed.connect(self.refresh)
        doc.structure.connect(self.refresh)
        doc.time_changed.connect(self.refresh)

    def preview_size(self):
        w, h = self.doc.project.size
        s = min(1.0, PREVIEW_MAX / max(w, h))
        return max(1, round(w * s)), max(1, round(h * s))

    def refresh(self):
        self._dirty = True
        self.update()

    def fit(self):
        self.zoom, self.pan = 1.0, QPointF()
        self.update()

    def target_rect(self):
        w, h = self.doc.project.size
        s = min((self.width() - 20) / w, (self.height() - 20) / h) * self.zoom
        r = QRectF(0, 0, w * s, h * s)
        r.moveCenter(QPointF(self.width() / 2, self.height() / 2) + self.pan)
        return r

    def to_image(self, pos):
        r = self.target_rect()
        s = self.doc.project.size[0] / r.width()
        return ((pos.x() - r.left()) * s - 0.5, (pos.y() - r.top()) * s - 0.5)

    def _render(self):
        live = self._stroke["masks"] if self._stroke else None
        size = self.preview_size()
        frame = self.renderer.render(self.doc.project, self.doc.time, size, live)
        layer = self.doc.layer
        if self.painting and self.show_mask and layer:
            mask = live[layer] if live and layer in live else layer.mask_at(self.doc.time)
            if mask is not None:
                m = cv2.resize(mask, size, interpolation=cv2.INTER_AREA)[..., None] * (0.5 / 255)
                tint = themes.c("mask")
                frame = (frame * (1 - m) + np.float32([tint.red(), tint.green(), tint.blue()]) * m).astype(np.uint8)
        self._image = to_qimage(frame)
        msg = "; ".join(f"{k}: {v}" for k, v in self.renderer.errors.items())
        if msg != self._error:
            self._error = msg
            self.errors_changed.emit(msg)

    def paintEvent(self, _):
        p = QPainter(self)
        p.fillRect(self.rect(), themes.c("preview"))
        themes.paint_background(p, self.rect(), "preview")
        if self.doc.project.source is None:
            p.setPen(themes.c("muted"))
            p.drawText(self.rect(), Qt.AlignCenter, "Drop an image or video here, or open one")
            return
        if self._dirty or self._image is None:
            self._dirty = False
            self._render()
        p.setRenderHint(QPainter.SmoothPixmapTransform)
        p.drawImage(self.target_rect(), self._image)
        if self.painting and self.doc.layer and len(self.doc.layer.mask_keys) > 1:
            self.draw_mask_path(p)
        if self.painting and self.doc.layer and self._mouse is not None:
            r = self.radius * self.target_rect().width() / self.doc.project.size[0]
            p.setRenderHint(QPainter.Antialiasing)
            for color, width in ((QColor(0, 0, 0, 180), 3), (QColor(255, 255, 255), 1)):
                p.setPen(QPen(color, width))
                p.drawEllipse(self._mouse, r, r)
                if self.softness > 0.01:
                    p.setPen(QPen(color, width, Qt.DotLine))
                    p.drawEllipse(self._mouse, r * (1 - self.softness), r * (1 - self.softness))

    def draw_mask_path(self, p):
        """The way the painted blobs will travel between mask keyframes."""
        r = self.target_rect()
        p.setRenderHint(QPainter.Antialiasing)
        p.setBrush(QColor(255, 255, 255))
        for line in self.doc.layer.mask_paths():
            points = [QPointF(r.left() + x * r.width(), r.top() + y * r.height()) for x, y in line]
            for color, width, style in ((QColor(0, 0, 0, 160), 3, Qt.SolidLine),
                                        (QColor(255, 255, 255), 1, Qt.DashLine)):
                p.setPen(QPen(color, width, style))
                p.drawPolyline(points)
            p.drawEllipse(points[0], 3, 3)
            p.drawEllipse(points[-1], 3, 3)

    # -- painting (on every selected effect) ----------------------------------
    def begin_stroke(self, point, erase):
        w, h = self.doc.project.size
        bases, masks = {}, {}
        for layer in self.doc.layers:
            base = layer.mask_at(self.doc.time)
            if base is None:   # first stroke: painting starts empty, erasing starts full
                base = np.full((h, w), 255 if erase else 0, np.uint8)
            bases[layer], masks[layer] = base, base.copy()
        self._stroke = {"bases": bases, "masks": masks, "erase": erase,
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
        buf = s["buf"][box]
        for layer, mask in s["masks"].items():
            base = s["bases"][layer][box]
            mask[box] = (base * (1 - buf) + 0.5).astype(np.uint8) if s["erase"] else \
                np.maximum(base, (buf * 255 + 0.5).astype(np.uint8))
        s["last"] = point
        self.refresh()

    def end_stroke(self):
        if not self._stroke:
            return
        s, self._stroke = self._stroke, None
        for layer, mask in s["masks"].items():
            if layer not in self.doc.project.layers:
                continue
            if layer.mask_keys:    # animated: this edits (or adds) the key at the playhead
                layer.set_mask_key(self.doc.key_time(layer, MASK), mask, self.doc.tol)
            else:
                layer.mask = mask
        self.doc.commit()
        self.doc.changed.emit()

    def mousePressEvent(self, e):
        if self.doc.project.source is None:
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
        if self.doc.project.source is None:
            return
        factor = 1.0015 ** e.angleDelta().y()
        if e.modifiers() & Qt.ControlModifier and self.painting:
            self.radius = max(2.0, min(1000.0, self.radius / factor))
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
