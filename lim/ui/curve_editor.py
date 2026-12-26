"""Curves of all selected properties and layers."""
from PySide6.QtCore import Qt, QPointF, QRectF
from PySide6.QtGui import QPainter, QPen, QColor, QPainterPath
from PySide6.QtWidgets import QStyle

from . import keyops
from .timeline import (TimeView, diamond, layer_color, COLORS, PANEL, TEXT, KEY, ACCENT,
                       LEFT, RIGHT)

HANDLE = 40
STYLES = [Qt.SolidLine, Qt.DashLine, Qt.DotLine, Qt.DashDotLine]
LINE = 16


class CurveEditor(TimeView):
    """With several properties selected, each is drawn scaled to its own range.

    One effect: a colour per property. Several effects: a colour per effect (as in the
    effect list) and a line style per property."""

    def __init__(self, doc):
        super().__init__(doc)
        self.setMinimumHeight(130)
        self.extra_right = self.style().pixelMetric(QStyle.PM_ScrollBarExtent)

    def curves(self):
        """(layer, param, color), the primary one last so it is on top."""
        out = [(l, p, self.color_of(l, p)) for l, p in self.doc.pairs()]
        out.sort(key=lambda c: (c[1].id == self.doc.param.id, c[0] is self.doc.layer))
        return out

    def color_of(self, layer, param):
        if len(self.doc.selected) > 1:
            return layer_color(self.doc, layer)
        order = [p.id for p in self.doc.params()]
        return COLORS[order.index(param.id) % len(COLORS)]

    def style_of(self, param):
        if len(self.doc.selected) == 1:
            return Qt.SolidLine
        return STYLES[[p.id for p in self.doc.params()].index(param.id) % len(STYLES)]

    def legend(self):
        """[(x, y, text, color, style)] wrapped over as many lines as needed."""
        pairs = self.doc.pairs() if self.doc.param else []
        if len(pairs) < 2:
            return []
        items, x, y = [], LEFT + 4, 12
        for layer, param in sorted(pairs, key=lambda c: self.doc.layers.index(c[0])):
            text = param.label if len(self.doc.selected) == 1 else f"{layer.name}: {param.label}"
            width = self.fontMetrics().horizontalAdvance(text) + 42
            if x + width > self.width() - RIGHT and x > LEFT + 4:
                x, y = LEFT + 4, y + LINE
            items.append((x, y, text, self.color_of(layer, param), self.style_of(param)))
            x += width
        return items

    def top(self):
        items = self.legend()
        return (items[-1][1] + 14) if items else 12

    def plot_height(self):
        return max(1, self.height() - 12 - self.top())

    def y_of(self, v, param):
        span = (param.max - param.min) or 1
        return self.height() - 12 - (v - param.min) / span * self.plot_height()

    def fraction(self, y):
        return (self.height() - 12 - y) / self.plot_height()

    def v_of(self, y, param):
        return param.clamp(param.min + self.fraction(y) * (param.max - param.min))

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
            for key in layer.track(param).keys:
                if keyops.is_selected(self.doc, key):
                    for side in ("left", "right"):
                        if getattr(key, side) == "free":
                            yield layer, param, key, side

    def paintEvent(self, _):
        doc = self.doc
        p = QPainter(self)
        p.setRenderHint(QPainter.Antialiasing)
        p.fillRect(self.rect(), PANEL)
        if not doc.param:
            if doc.effect:
                p.setPen(QColor(130, 132, 142))
                p.drawText(self.rect(), Qt.AlignCenter, "Click a property name to see its curve")
            return
        curves = self.curves()
        param, single = doc.param, len(doc.params()) == 1
        for f in (0, 0.5, 1):
            y = self.height() - 12 - f * self.plot_height()
            p.setPen(QColor(75, 77, 86))
            p.drawLine(QPointF(LEFT, y), QPointF(self.width() - RIGHT, y))
            p.setPen(TEXT)
            v = param.min + f * (param.max - param.min)
            if not single:
                label = f"{f:.0%}"
            else:
                label = param.options[int(round(v))] if param.type == "choice" else f"{v:g}"
            p.drawText(QRectF(0, y - 8, LEFT - 8, 16), Qt.AlignRight | Qt.AlignVCenter, label)
        if single:
            p.setPen(TEXT)
            p.drawText(8, int(self.height() / 2 - 16),
                       p.fontMetrics().elidedText(param.label, Qt.ElideRight, 80))
        for x, y, text, color, style in self.legend():
            p.setPen(QPen(color, 3, style))
            p.drawLine(QPointF(x, y), QPointF(x + 22, y))
            p.setPen(TEXT)
            p.drawText(QPointF(x + 28, y + 4), text)
        for layer, q, color in curves:
            track = layer.track(q)
            path = QPainterPath()
            for x in range(LEFT, LEFT + self.span() + 1, 2):
                t = layer.local_time(self.raw_t(x))
                pt = QPointF(x, self.y_of(q.clamp(track.eval(track.local(t))), q))
                path.moveTo(pt) if x == LEFT else path.lineTo(pt)
            p.setPen(QPen(color, 3 if layer is doc.layer else 2, self.style_of(q)))
            p.setBrush(Qt.NoBrush)
            p.drawPath(path)
        for layer, q, color in curves:
            for k in layer.track(q).keys:
                if k.t <= doc.project.duration + 1e-6:
                    selected = keyops.is_selected(doc, k)
                    diamond(p, self.point(q, k), QColor(255, 255, 255) if selected else
                            (KEY if single and len(doc.selected) == 1 else color), 6)
        for layer, q, key, side in self.handles():
            end = self.handle_pos(layer, q, key, side)
            p.setPen(QPen(TEXT, 1))
            p.drawLine(self.point(q, key), end)
            p.setBrush(TEXT)
            p.drawEllipse(end, 3.5, 3.5)
        if not any(layer.track(q).animated for layer, q, _ in curves):
            p.setPen(TEXT)
            p.drawText(LEFT + 8, self.height() - 20, "Not animated. Double-click to add a keyframe.")
        if self.drag and self.drag[0] == "box":
            p.setPen(QPen(ACCENT, 1))
            p.setBrush(QColor(76, 141, 255, 40))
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
        doc, pos = self.doc, e.position()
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
        doc = self.doc
        if e.button() != Qt.LeftButton or not doc.param or self.key_near(e.position())[0]:
            return
        param = doc.param
        t, value = self.t_of(e.position().x()), self.v_of(e.position().y(), param)
        mode = "hold" if param.type in ("bool", "choice") else None
        doc.keys = [(layer, q.id, layer.track(q).set_key(t, q.clamp(value), mode, tol=doc.tol))
                    for layer, q in doc.pairs([param])]
        doc.changed.emit()
        doc.commit()

    def mouseMoveEvent(self, e):
        if not self.drag:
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
                return q.clamp(v0 + change * (q.max - q.min))

            self.drag[1].to(self.t_of(pos.x()) - self.drag[2], value)
        else:
            _, layer, param, key, side, both = self.drag
            d = -1 if side == "left" else 1
            dt = max(4, (pos.x() - self.x_of(key.t)) * d) / (self.x_of(1) - self.x_of(0))
            dv = -(pos.y() - self.y_of(key.v, param)) * d / self.plot_height() \
                * (param.max - param.min)
            setattr(key, side + "_slope", dv / dt)
            if both:                       # Alt: keep the two handles in line
                other = "right" if side == "left" else "left"
                setattr(key, other, "free")
                setattr(key, other + "_slope", dv / dt)
        doc.changed.emit()

    def mouseReleaseEvent(self, e):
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
        item, _ = self.key_near(QPointF(e.pos()))
        if item and not self.drag:
            keyops.click(self.doc, item, False)
            self.doc.changed.emit()
            self.key_menu(e.globalPos())
