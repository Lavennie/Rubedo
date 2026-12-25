"""Keyframe rows (top) and the curve editor (bottom)."""
from PySide6.QtCore import Qt, QPointF, QRectF
from PySide6.QtGui import QPainter, QPen, QColor, QPolygonF, QPainterPath
from PySide6.QtWidgets import QWidget, QMenu, QStyle

LEFT, RIGHT, RULER, ROW = 130, 16, 24, 20
BG, PANEL, TEXT = QColor(30, 31, 35), QColor(40, 42, 48), QColor(205, 207, 214)
ACCENT, KEY, HEAD = QColor(76, 141, 255), QColor(255, 196, 61), QColor(255, 82, 82)
MODE_NAMES = {"smooth": "Smooth", "linear": "Linear", "hold": "Hold (step)",
              "free": "Free (drag handles)"}


def diamond(p, pos, color, r=5):
    p.setBrush(color)
    p.setPen(QPen(QColor(0, 0, 0), 1))
    x, y = pos.x(), pos.y()
    p.drawPolygon(QPolygonF([QPointF(x, y - r), QPointF(x + r, y),
                             QPointF(x, y + r), QPointF(x - r, y)]))


class TimeView(QWidget):
    extra_right = 0     # room taken by a neighbour's scroll bar

    def __init__(self, doc):
        super().__init__()
        self.doc = doc
        self.drag = None
        for s in (doc.changed, doc.structure, doc.time_changed):
            s.connect(self.on_change)

    def on_change(self):
        self.update()

    def x_of(self, t):
        return LEFT + t / self.doc.project.duration * self.span()

    def span(self):
        return max(1, self.width() - LEFT - RIGHT - self.extra_right)

    def t_of(self, x):
        d = self.doc.project.duration
        t = (x - LEFT) / self.span() * d
        fps = self.doc.project.fps
        return round(max(0.0, min(d, t)) * fps) / fps

    def draw_loop(self, p, top, height):
        layer = self.doc.layer
        if layer and layer.loop:
            x0 = self.x_of(min(layer.start, self.doc.project.duration))
            x1 = self.x_of(min(layer.start + layer.period, self.doc.project.duration))
            p.fillRect(QRectF(x0, top, x1 - x0, height), QColor(76, 141, 255, 30))
            p.setPen(QPen(ACCENT, 1, Qt.DashLine))
            p.drawLine(QPointF(x1, top), QPointF(x1, top + height))

    def draw_playhead(self, p):
        x = self.x_of(self.doc.time)
        p.setPen(QPen(HEAD, 1))
        p.drawLine(QPointF(x, 0), QPointF(x, self.height()))

    def mouseReleaseEvent(self, e):
        if self.drag:
            self.drag = None
            self.doc.commit()


class DopeSheet(TimeView):
    """Time ruler, active range of the effect, and one row of keys per property."""

    def on_change(self):
        rows = len(self.doc.effect.params) if self.doc.effect else 0
        self.setMinimumHeight(RULER + ROW * (rows + 1) + 4)
        self.update()

    def row_at(self, y):
        i = int((y - RULER - ROW) // ROW)
        e = self.doc.effect
        return e.params[i] if e and 0 <= i < len(e.params) and y >= RULER + ROW else None

    def paintEvent(self, _):
        doc = self.doc
        p = QPainter(self)
        p.setRenderHint(QPainter.Antialiasing)
        p.fillRect(self.rect(), BG)
        dur = doc.project.duration
        step = next(s for s in (0.1, 0.25, 0.5, 1, 2, 5, 10, 30, 60, 300)
                    if self.x_of(s) - self.x_of(0) >= 55 or s == 300)
        for i in range(int(dur / step) + 1):
            x = self.x_of(i * step)
            p.setPen(QColor(70, 72, 80))
            p.drawLine(QPointF(x, RULER - 6), QPointF(x, self.height()))
            p.setPen(TEXT)
            p.drawText(QPointF(x + 3, 14), f"{i * step:g}s")
        p.setPen(TEXT)
        p.drawText(8, 15, f"{doc.time:.2f} / {dur:g} s")
        if doc.effect:
            layer = doc.layer
            x0, x1 = self.x_of(min(layer.start, dur)), self.x_of(min(layer.end, dur))
            p.drawText(8, RULER + 14, "Active range")
            p.fillRect(QRectF(x0, RULER + 3, max(2, x1 - x0), ROW - 6), QColor(76, 141, 255, 150))
            for x in (x0, x1):
                p.fillRect(QRectF(x - 3, RULER + 2, 6, ROW - 4), TEXT)
            for i, param in enumerate(doc.effect.params):
                top = RULER + ROW * (i + 1)
                if param.id == doc.param.id:
                    p.fillRect(0, top, self.width(), ROW, QColor(255, 255, 255, 22))
                p.setPen(TEXT)
                p.drawText(8, top + 14, p.fontMetrics().elidedText(param.label, Qt.ElideRight, LEFT - 12))
                for k in layer.track(param).keys:
                    if k.t <= dur:
                        diamond(p, QPointF(self.x_of(k.t), top + ROW / 2), KEY)
            self.draw_loop(p, RULER, self.height() - RULER)
        else:
            p.drawText(8, RULER + 18, "Add an effect to animate its properties.")
        self.draw_playhead(p)

    def mousePressEvent(self, e):
        if e.button() != Qt.LeftButton or self.doc.project.image is None:
            return
        pos, doc = e.position(), self.doc
        if pos.y() >= RULER and doc.effect:
            if pos.y() < RULER + ROW:
                for edge in ("end", "start"):
                    if abs(pos.x() - self.x_of(min(getattr(doc.layer, edge), doc.project.duration))) < 7:
                        self.drag = ("edge", edge)
                        return
            param = self.row_at(pos.y())
            if param:
                doc.select_param(param.id)
                track = doc.layer.track(param)
                for k in track.keys:
                    if abs(self.x_of(k.t) - pos.x()) < 7:
                        self.drag = ("key", track, k)
                        doc.set_time(k.t)
                        return
        self.drag = ("scrub",)
        doc.set_time(self.t_of(pos.x()))

    def contextMenuEvent(self, e):
        doc, param = self.doc, self.row_at(e.pos().y())
        if not param:
            return
        track = doc.layer.track(param)
        key = next((k for k in track.keys if abs(self.x_of(k.t) - e.pos().x()) < 7), None)
        if key:
            menu = QMenu(self)
            delete = menu.addAction("Delete keyframe")
            if menu.exec(e.globalPos()) is delete and key in track.keys:
                track.remove(key)
                doc.changed.emit()
                doc.commit()

    def mouseMoveEvent(self, e):
        if not self.drag:
            return
        t, doc = self.t_of(e.position().x()), self.doc
        if self.drag[0] == "scrub":
            doc.set_time(t)
            return
        gap = 1 / doc.project.fps
        if self.drag[0] == "key":
            self.drag[1].move(self.drag[2], t)
        elif self.drag[1] == "start":
            doc.layer.start = max(0.0, min(t, doc.layer.end - gap))
        else:
            doc.layer.end = max(t, doc.layer.start + gap)
        doc.changed.emit()

    def mouseReleaseEvent(self, e):
        rebuild = self.drag and self.drag[0] == "edge"
        super().mouseReleaseEvent(e)
        if rebuild:
            self.doc.structure.emit()


class CurveEditor(TimeView):
    """Double-click adds a key, drag moves it, right-click sets the curve type."""

    def __init__(self, doc):
        super().__init__(doc)
        self.setMinimumHeight(130)
        self.selected = None
        self.extra_right = self.style().pixelMetric(QStyle.PM_ScrollBarExtent)

    def range(self):
        p = self.doc.param
        return p.min, p.max if p.max > p.min else p.min + 1

    def y_of(self, v):
        lo, hi = self.range()
        return self.height() - 12 - (v - lo) / (hi - lo) * (self.height() - 24)

    def v_of(self, y):
        lo, hi = self.range()
        return self.doc.param.clamp(lo + (self.height() - 12 - y) / max(1, self.height() - 24) * (hi - lo))

    def keys(self):
        return self.doc.layer.track(self.doc.param).keys if self.doc.effect else []

    def handle_pos(self, i, direction):
        k = self.keys()[i]
        slope = self.doc.layer.track(self.doc.param).slope(i)
        dx = self.x_of(1) - self.x_of(0)
        dy = self.y_of(k.v + slope) - self.y_of(k.v)
        n = max(1e-6, (dx * dx + dy * dy) ** 0.5)
        return QPointF(self.x_of(k.t) + direction * 40 * dx / n, self.y_of(k.v) + direction * 40 * dy / n)

    def paintEvent(self, _):
        doc = self.doc
        p = QPainter(self)
        p.setRenderHint(QPainter.Antialiasing)
        p.fillRect(self.rect(), PANEL)
        if not doc.effect:
            return
        param, track = doc.param, doc.layer.track(doc.param)
        lo, hi = self.range()
        for v in (lo, (lo + hi) / 2, hi):
            p.setPen(QColor(75, 77, 86))
            p.drawLine(QPointF(LEFT, self.y_of(v)), QPointF(self.width() - RIGHT, self.y_of(v)))
            p.setPen(TEXT)
            label = param.options[int(round(v))] if param.type == "choice" else f"{v:g}"
            p.drawText(QRectF(0, self.y_of(v) - 8, LEFT - 8, 16), Qt.AlignRight | Qt.AlignVCenter, label)
        p.drawText(8, int(self.height() / 2 - 16), p.fontMetrics().elidedText(param.label, Qt.ElideRight, 85))
        self.draw_loop(p, 0, self.height())
        path = QPainterPath()
        for x in range(LEFT, LEFT + self.span() + 1, 2):
            t = doc.layer.local_time((x - LEFT) / self.span() * doc.project.duration)
            pt = QPointF(x, self.y_of(param.clamp(track.eval(t))))
            path.moveTo(pt) if x == LEFT else path.lineTo(pt)
        p.setPen(QPen(ACCENT, 2))
        p.setBrush(Qt.NoBrush)
        p.drawPath(path)
        for i, k in enumerate(track.keys):
            if k.t > doc.project.duration:
                continue
            pos = QPointF(self.x_of(k.t), self.y_of(k.v))
            if k.mode == "free":
                for d in (-1, 1):
                    p.setPen(QPen(TEXT, 1))
                    p.drawLine(pos, self.handle_pos(i, d))
                    p.setBrush(TEXT)
                    p.drawEllipse(self.handle_pos(i, d), 3.5, 3.5)
            diamond(p, pos, QColor(255, 255, 255) if k is self.selected else KEY, 6)
        if not track.animated:
            p.setPen(TEXT)
            p.drawText(LEFT + 8, 16, "Not animated. Double-click to add a keyframe.")
        self.draw_playhead(p)

    def key_near(self, pos):
        for k in self.keys():
            if abs(self.x_of(k.t) - pos.x()) < 8 and abs(self.y_of(k.v) - pos.y()) < 8:
                return k
        return None

    def mousePressEvent(self, e):
        if e.button() != Qt.LeftButton or not self.doc.effect:
            return
        pos = e.position()
        for i, k in enumerate(self.keys()):
            if k.mode == "free":
                for d in (-1, 1):
                    if (self.handle_pos(i, d) - pos).manhattanLength() < 10:
                        self.drag = ("handle", k, d)
                        return
        k = self.key_near(pos)
        self.selected = k
        if k:
            self.drag = ("key", k)
            self.doc.set_time(k.t)
        else:
            self.drag = ("scrub",)
            self.doc.set_time(self.t_of(pos.x()))
        self.update()

    def mouseDoubleClickEvent(self, e):
        doc = self.doc
        if e.button() == Qt.LeftButton and doc.effect and not self.key_near(e.position()):
            mode = "hold" if doc.param.type in ("bool", "choice") else None
            self.selected = doc.layer.track(doc.param).set_key(
                self.t_of(e.position().x()), self.v_of(e.position().y()), mode,
                tol=0.5 / doc.project.fps)
            doc.changed.emit()
            doc.commit()

    def mouseMoveEvent(self, e):
        if not self.drag or not self.doc.effect:
            return
        pos, doc = e.position(), self.doc
        if self.drag[0] == "scrub":
            doc.set_time(self.t_of(pos.x()))
            return
        k = self.drag[1]
        if k not in self.keys():
            return
        if self.drag[0] == "key":
            doc.layer.track(doc.param).move(k, self.t_of(pos.x()), self.v_of(pos.y()))
        else:
            d = self.drag[2]
            dt = max(4, (pos.x() - self.x_of(k.t)) * d) / (self.x_of(1) - self.x_of(0))
            lo, hi = self.range()
            dv = -(pos.y() - self.y_of(k.v)) * d / max(1, self.height() - 24) * (hi - lo)
            k.slope = dv / dt
        doc.changed.emit()

    def delete_selected(self):
        if self.doc.effect and self.selected in self.keys():
            self.doc.layer.track(self.doc.param).remove(self.selected)
            self.selected = None
            self.doc.changed.emit()
            self.doc.commit()

    def contextMenuEvent(self, e):
        k = self.key_near(QPointF(e.pos()))
        if not k:
            return
        self.selected = k
        menu = QMenu(self)
        for mode, name in MODE_NAMES.items():
            if self.doc.param.type in ("bool", "choice") and mode != "hold":
                continue
            a = menu.addAction(name)
            a.setCheckable(True)
            a.setChecked(k.mode == mode)
            a.setData(mode)
        menu.addSeparator()
        delete = menu.addAction("Delete keyframe")
        chosen = menu.exec(e.globalPos())
        if chosen is delete:
            self.delete_selected()
        elif chosen:
            track = self.doc.layer.track(self.doc.param)
            if chosen.data() == "free":
                k.slope = track.slope(track.keys.index(k))
            k.mode = chosen.data()
            self.doc.changed.emit()
            self.doc.commit()
