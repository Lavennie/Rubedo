"""Curves of all selected properties and layers."""
from contextlib import contextmanager

from PySide6.QtCore import Qt, QPointF, QRectF
from PySide6.QtGui import QPainter, QPen, QColor, QPainterPath
from PySide6.QtWidgets import QStyle

from .. import themes
from . import keyops
from .timeline import TimeView, diamond, layer_color, RIGHT

HANDLE = 40
LINE = 18


def ticks(param, low, high):
    """[(value, label)] for the vertical axis, which covers low..high."""
    if param.type == "color":
        return []
    if param.type == "bool":
        return [(0, "Off"), (1, "On")]
    if param.type == "choice":
        return list(enumerate(param.options))
    if param.type == "int" and high - low <= 12:
        return [(v, str(v)) for v in range(int(low), int(high) + 1)]
    values = [low, (low + high) / 2, high]
    if param.type == "int":
        values = sorted({int(round(v)) for v in values})
    return [(v, f"{v:g}") for v in values]


class CurveEditor(TimeView):
    """With several properties selected, each is drawn scaled to its own range.

    One effect: a colour per property. Several effects: a colour per effect (as in the
    effect list) and a line style per property."""

    def __init__(self, doc):
        self._legend = None
        self._views = {}
        super().__init__(doc)
        self.setMinimumHeight(130)
        self.extra_right = self.style().pixelMetric(QStyle.PM_ScrollBarExtent)

    @contextmanager
    def _laid_out(self):
        """Works the legend out once for a whole drawing or mouse event, not per pixel."""
        if self._legend is not None:
            yield
            return
        self._legend = self.legend()
        try:
            yield
        finally:
            self._legend = None

    def curves(self):
        """(layer, param, color), the primary one last so it is on top."""
        out = [(l, p, self.color_of(l, p)) for l, p in self.doc.pairs()]
        out.sort(key=lambda c: (c[1].id == self.doc.param.id, c[0] is self.doc.layer))
        return out

    def color_of(self, layer, param):
        if not layer.track(param).animated:
            return themes.c("static")
        if len(self.doc.selected) > 1:
            return layer_color(self.doc, layer)
        return themes.curve_color([p.id for p in self.doc.params()].index(param.id))

    def style_of(self, param):
        if len(self.doc.selected) == 1:
            return Qt.SolidLine
        return themes.curve_style([p.id for p in self.doc.params()].index(param.id))

    def legend(self):
        """[(x, y, text, color, style)] wrapped over as many lines as needed."""
        if self._legend is not None:
            return self._legend
        pairs = self.doc.pairs() if self.doc.param else []
        if len(pairs) < 2:
            return []
        items, x, y = [], self.left + 4, 12
        for layer, param in sorted(pairs, key=lambda c: self.doc.layers.index(c[0])):
            text = param.label if len(self.doc.selected) == 1 else f"{layer.name}: {param.label}"
            width = self.fontMetrics().horizontalAdvance(text) + 42
            if x + width > self.width() - RIGHT and x > self.left + 4:
                x, y = self.left + 4, y + LINE
            items.append((x, y, text, self.color_of(layer, param), self.style_of(param)))
            x += width
        return items

    def top(self):
        items = self.legend()
        return (items[-1][1] + 14) if items else 12

    def plot_height(self):
        return max(1, self.height() - 12 - self.top())

    def view_range(self, param):
        """The values the height of the editor stands for: the slider's range, made wider when
        a value was typed outside it. It holds still while something is dragged."""
        drag = getattr(self, "drag", None)
        if drag and param.id in self._views:
            return self._views[param.id]
        low, high = param.min, param.max
        if param.type in ("float", "int"):
            for layer in self.doc.layers:
                track = layer.tracks.get(param.id)
                if track:
                    values = [k.v for k in track.keys] if track.keys else [track.value]
                    low, high = min(low, *values), max(high, *values)
        self._views[param.id] = low, high
        return low, high

    def y_of(self, v, param):
        if param.type == "color":            # colours have no height: a row in the middle
            return self.height() - 12 - self.plot_height() / 2
        low, high = self.view_range(param)
        return self.height() - 12 - (v - low) / ((high - low) or 1) * self.plot_height()

    def fraction(self, y):
        return (self.height() - 12 - y) / self.plot_height()

    def v_of(self, y, param):
        low, high = self.view_range(param)
        return param.clamp(max(low, min(high, low + self.fraction(y) * (high - low))))

    def point(self, param, key):
        return QPointF(self.x_of(key.t), self.y_of(key.v, param))

    def handle_pos(self, layer, param, key, side):
        track = layer.track(param)
        i = next(n for n, k in enumerate(track.keys) if k is key)
        direction = -1 if side == "left" else 1
        dx = self.x_of(1) - self.x_of(0)
        dy = self.y_of(key.v + track.slope(i, side), param) - self.y_of(key.v, param)
        n = max(1e-6, (dx * dx + dy * dy) ** 0.5)
        p = self.point(param, key)
        return QPointF(p.x() + direction * HANDLE * dx / n, p.y() + direction * HANDLE * dy / n)

    def handles(self):
        for layer, param, _ in self.curves():
            if param.type == "color":
                continue
            for key in layer.track(param).keys:
                if keyops.is_selected(self.doc, key):
                    for side in ("left", "right"):
                        if getattr(key, side) == "free":
                            yield layer, param, key, side

    def paintEvent(self, _):
        with self._laid_out():
            self._paintEvent(_)

    def _paintEvent(self, _):
        doc = self.doc
        p = QPainter(self)
        p.setRenderHint(QPainter.Antialiasing)
        p.fillRect(self.rect(), themes.c("curves"))
        themes.paint_background(p, self.rect(), "curves")
        if not doc.param:           # still a time axis with the playhead
            p.setPen(themes.c("grid"))
            start, length = doc.view()
            step = next((s for s in (0.1, 0.25, 0.5, 1, 2, 5, 10, 30, 60, 300, 600)
                         if s / length * self.span() >= 55), 600)
            for i in range(int(start / step), int((start + length) / step) + 1):
                if self.visible(i * step, 0):
                    x = self.x_of(i * step)
                    p.drawLine(QPointF(x, 0), QPointF(x, self.height()))
            self.draw_mark(p)
            self.draw_playhead(p)
            if doc.effect:
                p.setPen(themes.c("muted"))
                p.drawText(self.rect(), Qt.AlignCenter, "Click a property name to see its curve")
            return
        curves = self.curves()
        param, single = doc.param, len(doc.params()) == 1
        bottom = self.height() - 12
        if single:
            low, high = self.view_range(param)
            marks = [(bottom - (v - low) / ((high - low) or 1) * self.plot_height(), t)
                     for v, t in ticks(param, low, high)]
        else:
            marks = [(bottom - f * self.plot_height(), f"{f:.0%}") for f in (0, 0.5, 1)]
        last = float("inf")
        for y, label in marks:
            p.setPen(themes.c("grid"))
            p.drawLine(QPointF(self.left, y), QPointF(self.width() - RIGHT, y))
            if last - y >= self.fontMetrics().height() * 0.8:      # skip labels that would overlap
                p.setPen(themes.c("text"))
                p.drawText(QRectF(0, y - 10, self.left - 8, 20), Qt.AlignRight | Qt.AlignVCenter, label)
                last = y
        if single:
            p.setPen(themes.c("text"))
            p.drawText(8, int(self.height() / 2 - 16),
                       p.fontMetrics().elidedText(param.label, Qt.ElideRight, self.left - 50))
        for x, y, text, color, style in self.legend():
            p.setPen(QPen(color, 3, style))
            p.drawLine(QPointF(x, y), QPointF(x + 22, y))
            p.setPen(themes.c("text"))
            p.drawText(QPointF(x + 28, y + 4), text)
        p.setClipRect(QRectF(self.left - 8, 0, self.span() + 16, self.height()))
        self.draw_mark(p)
        for layer, q, color in curves:
            track = layer.track(q)
            if q.type == "color":
                y = self.y_of(0, q)
                for x in range(self.left, self.left + self.span() + 1, 3):
                    t = layer.local_time(self.raw_t(x))
                    p.fillRect(QRectF(x, y - 8, 3, 16),
                               QColor.fromRgb(0xFF000000 | track.eval_color(track.local(t))))
                continue
            path = QPainterPath()
            for x in range(self.left, self.left + self.span() + 1, 2):
                t = layer.local_time(self.raw_t(x))
                pt = QPointF(x, self.y_of(q.clamp(track.eval(track.local(t))), q))
                path.moveTo(pt) if x == self.left else path.lineTo(pt)
            p.setPen(QPen(color, 3 if layer is doc.layer else 2, self.style_of(q)))
            p.setBrush(Qt.NoBrush)
            p.drawPath(path)
        for layer, q, color in curves:
            for k in layer.track(q).keys:
                if k.t <= doc.project.duration + 1e-6 and self.visible(k.t):
                    selected = keyops.is_selected(doc, k)
                    diamond(p, self.point(q, k), themes.c("key_selected") if selected else
                            (themes.c("keyframe") if single and len(doc.selected) == 1 else color),
                            6, k is self.hover)
        for layer, q, key, side in self.handles():
            end = self.handle_pos(layer, q, key, side)
            p.setPen(QPen(themes.c("text"), 1))
            p.drawLine(self.point(q, key), end)
            p.setBrush(themes.c("text"))
            p.drawEllipse(end, 3.5, 3.5)
        if not any(layer.track(q).animated for layer, q, _ in curves):
            p.setPen(themes.c("muted"))
            p.drawText(self.left + 8, self.height() - 20, "Not animated. Double-click to add a keyframe.")
        if self.drag and self.drag[0] == "box":
            p.setPen(QPen(themes.c("accent"), 1))
            fill = themes.c("accent")
            fill.setAlpha(40)
            p.setBrush(fill)
            p.drawRect(QRectF(self.drag[1], self.drag[2]).normalized())
        self.draw_playhead(p)

    def key_near(self, pos):
        for layer, param, _ in reversed(self.curves()):
            for k in layer.track(param).keys:
                d = self.point(param, k) - pos
                if abs(d.x()) < 8 and abs(d.y()) < 8:
                    return (layer, param.id, k), param
        return None, None

    def mousePressEvent(self, e):
        with self._laid_out():
            self._mousePressEvent(e)

    def _mousePressEvent(self, e):
        doc, pos = self.doc, e.position()
        if self.common_press(e):
            return
        if e.button() != Qt.LeftButton or not doc.param:
            return
        toggle = bool(e.modifiers() & (Qt.ControlModifier | Qt.ShiftModifier))
        for layer, param, key, side in self.handles():
            if (self.handle_pos(layer, param, key, side) - pos).manhattanLength() < 10:
                doc.interacting = True
                self.drag = ("handle", layer, param, key, side, bool(e.modifiers() & Qt.AltModifier))
                return
        item, param = self.key_near(pos)
        if item:
            keyops.click(doc, item, toggle)
            doc.set_time(item[2].t)
            if keyops.is_selected(doc, item[2]):
                doc.interacting = True
                self.drag = ("keys", keyops.Move(doc), item[2].t, self.fraction(pos.y()))
            doc.changed.emit()
        elif abs(pos.x() - self.x_of(doc.time)) < 5:
            self.start_scrub(pos.x())
        else:
            self.drag = ("box", pos, pos, toggle)

    def mouseDoubleClickEvent(self, e):
        with self._laid_out():
            self._mouseDoubleClickEvent(e)

    def _mouseDoubleClickEvent(self, e):
        doc = self.doc
        if e.button() != Qt.LeftButton or not doc.param or self.key_near(e.position())[0]:
            return
        param = doc.param
        t, value = self.t_of(e.position().x()), self.v_of(e.position().y(), param)
        mode = "hold" if param.type in ("bool", "choice") else None
        new = []
        for layer, q in doc.pairs([param]):
            track = layer.track(q)
            v = track.eval_color(track.local(t)) if q.type == "color" else q.clamp(value)
            new.append((layer, q.id, track.set_key(t, v, mode, tol=doc.tol)))
        doc.keys = new
        doc.changed.emit()
        doc.commit()

    def mouseMoveEvent(self, e):
        with self._laid_out():
            self._mouseMoveEvent(e)

    def _mouseMoveEvent(self, e):
        if self.common_move(e):
            return
        if not self.drag:
            item = self.key_near(e.position())[0] if self.doc.param else None
            cursor = Qt.PointingHandCursor if item else Qt.ArrowCursor
            if not item and self.doc.param:
                if any((self.handle_pos(*h) - e.position()).manhattanLength() < 10 for h in self.handles()):
                    cursor = Qt.PointingHandCursor
                elif abs(e.position().x() - self.x_of(self.doc.time)) < 5:
                    cursor = Qt.SizeHorCursor
            self.set_hover(item, cursor)
            return
        pos, doc, kind = e.position(), self.doc, self.drag[0]
        if kind == "scrub":
            doc.set_time(self.t_of(pos.x()))
            return
        if kind == "box":
            self.drag = ("box", self.drag[1], pos, self.drag[3])
            self.update()
            return
        if kind == "keys":
            change = self.fraction(pos.y()) - self.drag[3]

            def value(layer, pid, v0):
                q = doc.effects[layer.effect_id].param(pid)
                if q.type == "color":
                    return v0
                low, high = self.view_range(q)
                return q.clamp(max(low, min(high, v0 + change * (high - low))))

            self.drag[1].to(self.t_of(pos.x()) - self.drag[2], value)
        else:
            _, layer, param, key, side, both = self.drag
            d = -1 if side == "left" else 1
            dt = max(4, (pos.x() - self.x_of(key.t)) * d) / (self.x_of(1) - self.x_of(0))
            dv = -(pos.y() - self.y_of(key.v, param)) * d / self.plot_height() \
                * (self.view_range(param)[1] - self.view_range(param)[0])
            setattr(key, side + "_slope", dv / dt)
            if both:                       # Alt: keep the two handles in line
                other = "right" if side == "left" else "left"
                setattr(key, other, "free")
                setattr(key, other + "_slope", dv / dt)
        doc.changed.emit()

    def mouseReleaseEvent(self, e):
        with self._laid_out():
            self._mouseReleaseEvent(e)

    def _mouseReleaseEvent(self, e):
        if e.button() == Qt.LeftButton and self.drag and self.drag[0] == "box":
            _, a, b, add = self.drag
            if (b - a).manhattanLength() < 4:
                if not add:
                    self.doc.keys = []
                self.doc.set_time(self.t_of(b.x()))
            else:
                rect = QRectF(a, b).normalized()
                found = [(l, q.id, k) for l, q, _ in self.curves() for k in l.track(q).keys
                         if rect.contains(self.point(q, k))]
                old = self.doc.keys if add else []
                ids = {id(s[2]) for s in old}
                self.doc.keys = old + [s for s in found if id(s[2]) not in ids]
            self.drag = None
            self.doc.changed.emit()
        else:
            super().mouseReleaseEvent(e)

    def contextMenuEvent(self, e):
        with self._laid_out():
            self._contextMenuEvent(e)

    def _contextMenuEvent(self, e):
        if e.pos().y() < self.ruler and self.doc.mark:
            return self.mark_menu(e.globalPos())
        item, _ = self.key_near(QPointF(e.pos()))
        if item and not self.drag:
            keyops.click(self.doc, item, False)
            self.doc.changed.emit()
            self.key_menu(e.globalPos())
