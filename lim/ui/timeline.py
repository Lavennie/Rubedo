"""Timeline rows: active ranges, mask keys, and keys and loop ranges per property."""
from PySide6.QtCore import Qt, QPointF, QRectF
from PySide6.QtGui import QPainter, QPen, QColor, QPolygonF
from PySide6.QtWidgets import QWidget, QMenu

from ..curves import add_range, set_range, find_range
from . import keyops
from .document import MASK

LEFT, RIGHT, RULER, ROW = 130, 16, 24, 20
BG, PANEL, TEXT = QColor(30, 31, 35), QColor(40, 42, 48), QColor(205, 207, 214)
ACCENT, KEY, HEAD = QColor(76, 141, 255), QColor(255, 196, 61), QColor(255, 82, 82)
ACTIVE = "active"
COLORS = [ACCENT, QColor(250, 140, 70), QColor(76, 200, 160), QColor(232, 110, 190),
          QColor(170, 130, 255), QColor(200, 210, 80), QColor(255, 100, 100), QColor(90, 210, 235)]


def layer_color(doc, layer):
    return COLORS[doc.layers.index(layer) % len(COLORS)]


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
        self.menu_actions = {}
        for s in (doc.changed, doc.structure, doc.time_changed):
            s.connect(self.on_change)

    def on_change(self):
        self.update()

    def x_of(self, t):
        return LEFT + t / self.doc.project.duration * self.span()

    def span(self):
        return max(1, self.width() - LEFT - RIGHT - self.extra_right)

    def raw_t(self, x):
        return (x - LEFT) / self.span() * self.doc.project.duration

    def t_of(self, x):
        return self.doc.snap(max(0.0, min(self.doc.project.duration, self.raw_t(x))))

    def draw_playhead(self, p):
        x = self.x_of(self.doc.time)
        p.setPen(QPen(HEAD, 1))
        p.drawLine(QPointF(x, 0), QPointF(x, self.height()))

    def draw_range(self, p, r, top, height, fill, label=True):
        d = self.doc.project.duration
        x0, x1 = self.x_of(min(r.start, d)), self.x_of(min(r.end, d))
        rect = QRectF(x0, top, max(2.0, x1 - x0), height)
        p.fillRect(rect, fill)
        if r.loop:
            p.setPen(QPen(ACCENT, 1, Qt.DashLine))
            x = r.start + r.period
            while x < min(r.end, d) - 1e-6 and r.period * self.span() / d > 3:
                p.drawLine(QPointF(self.x_of(x), top), QPointF(self.x_of(x), top + height))
                x += r.period
            if label and rect.width() > 20:
                p.setPen(TEXT)
                p.drawText(rect.adjusted(6, -2, 0, 2), Qt.AlignVCenter, "⇄" if r.pingpong else "↻")

    def add_menu_actions(self, menu, ids):
        for i in ids:
            if i in self.menu_actions:
                menu.addAction(self.menu_actions[i])

    def key_menu(self, pos):
        """Context menu for the selected keyframes."""
        menu = QMenu(self)
        if any(pid != MASK for _, pid, _ in self.doc.keys):
            for title, prefix in (("Both sides", "both"), ("Left side (incoming)", "left"),
                                  ("Right side (outgoing)", "right")):
                self.add_menu_actions(menu.addMenu(title),
                                      [f"{prefix}_{m}" for m in ("smooth", "linear", "hold", "free")])
        if any(pid == MASK for _, pid, _ in self.doc.keys):
            for attr, title, choices in keyops.MASK_OPTIONS:
                sub = menu.addMenu(f"Mask: {title.lower()}")
                for value, name in choices:
                    sub.addAction(name, lambda a=attr, v=value: keyops.set_mask_option(self.doc, a, v))
        menu.addSeparator()
        self.add_menu_actions(menu, ["delete"])
        menu.exec(pos)

    def start_scrub(self, x):
        self.drag = ("scrub",)
        self.doc.scrubbing = True
        self.doc.set_time(self.t_of(x))

    def mouseReleaseEvent(self, e):
        if e.button() == Qt.LeftButton and self.drag:
            self.drag = None
            self.doc.scrubbing = False
            self.doc.end_interaction()
            self.update()


class DopeSheet(TimeView):
    def rows(self):
        if not self.doc.effect:
            return []
        return [ACTIVE, MASK] + [p.id for p in self.doc.common_params()]

    def on_change(self):
        self.setMinimumHeight(RULER + ROW * max(1, len(self.rows())) + 4)
        self.update()

    def row_at(self, y):
        rows = self.rows()
        i = int((y - RULER) // ROW)
        return rows[i] if y >= RULER and 0 <= i < len(rows) else None

    def row_y(self, rid):
        return RULER + ROW * self.rows().index(rid) + ROW / 2

    def range_lists(self, rid):
        """The list of ranges shown in a row, for every selected layer."""
        if rid == ACTIVE:
            return [l.ranges for l in self.doc.layers]
        if rid == MASK:
            return [l.mask_loops for l in self.doc.layers]
        param = next(p for p in self.doc.common_params() if p.id == rid)
        return [l.track(q).loops for l, q in self.doc.pairs([param])]

    def row_keys(self, rid):
        if rid == ACTIVE:
            return []
        return [(l, rid, k) for l in self.doc.layers for k in keyops.keys_of(l, rid)
                if k.t <= self.doc.project.duration + 1e-6]

    def key_near(self, pos):
        rid = self.row_at(pos.y())
        found = [s for s in self.row_keys(rid) if abs(self.x_of(s[2].t) - pos.x()) < 7] if rid else []
        found.sort(key=lambda s: s[0] is not self.doc.layer)
        return found[0] if found else None

    def range_near(self, pos, rid):
        """(range, edge) under the mouse in the primary layer's row."""
        lists = self.range_lists(rid)
        primary = lists[self.doc.layers.index(self.doc.layer)] if lists else []
        for r in primary:
            for edge in ("start", "end"):
                if abs(self.x_of(getattr(r, edge)) - pos.x()) < 6:
                    return r, edge
        r = find_range(primary, self.raw_t(pos.x()))
        return (r, "body") if r else (None, None)

    def paintEvent(self, _):
        doc = self.doc
        p = QPainter(self)
        p.setRenderHint(QPainter.Antialiasing)
        p.fillRect(self.rect(), BG)
        if not doc.effect:
            p.setPen(QColor(130, 132, 142))
            p.drawText(self.rect(), Qt.AlignCenter, "Select an effect to see its timeline")
            return
        dur = doc.project.duration
        step = next(s for s in (0.1, 0.25, 0.5, 1, 2, 5, 10, 30, 60, 300, 600)
                    if self.x_of(s) - self.x_of(0) >= 55 or s == 600)
        for i in range(int(dur / step) + 1):
            x = self.x_of(i * step)
            p.setPen(QColor(70, 72, 80))
            p.drawLine(QPointF(x, RULER - 6), QPointF(x, self.height()))
            p.setPen(TEXT)
            p.drawText(QPointF(x + 3, 14), f"{i * step:g}s")
        p.setPen(TEXT)
        p.drawText(8, 15, f"{doc.time:.2f} / {dur:g} s")
        chosen = [q.id for q in doc.params()]
        labels = {ACTIVE: "Active (on)", MASK: "Mask"}
        labels.update({q.id: q.label for q in doc.common_params()})
        for i, rid in enumerate(self.rows()):
            top = RULER + ROW * i
            if rid in chosen:
                p.fillRect(QRectF(0, top, self.width(), ROW), QColor(255, 255, 255, 24))
            p.setPen(TEXT)
            p.drawText(8, top + 14, p.fontMetrics().elidedText(labels[rid], Qt.ElideRight, LEFT - 12))
            lists = self.range_lists(rid)
            primary = doc.layers.index(doc.layer)
            for n, ranges in enumerate(lists):
                for r in ranges:
                    if rid == ACTIVE:
                        fill = QColor(76, 141, 255, 150 if n == primary else 45)
                        self.draw_range(p, r, top + 3, ROW - 6, fill, n == primary)
                        if n == primary:
                            for edge in (r.start, r.end):
                                p.fillRect(QRectF(self.x_of(min(edge, dur)) - 2, top + 2, 4, ROW - 4), TEXT)
                    else:
                        self.draw_range(p, r, top + 2, ROW - 4, QColor(76, 200, 160, 60), n == primary)
            for layer, pid, k in self.row_keys(rid):
                pos = QPointF(self.x_of(k.t), top + ROW / 2)
                color = QColor(KEY) if len(doc.selected) == 1 else QColor(layer_color(doc, layer))
                if keyops.is_selected(doc, k):
                    color = QColor(255, 255, 255)
                if pid == MASK and k.transition == "teleport":
                    p.setBrush(color)
                    p.setPen(QPen(QColor(0, 0, 0), 1))
                    p.drawRect(QRectF(pos.x() - 4, pos.y() - 4, 8, 8))
                else:
                    diamond(p, pos, color)
        if self.drag and self.drag[0] == "box":
            p.setPen(QPen(ACCENT, 1))
            p.setBrush(QColor(76, 141, 255, 40))
            p.drawRect(QRectF(self.drag[1], self.drag[2]).normalized())
        self.draw_playhead(p)

    def mousePressEvent(self, e):
        doc, pos = self.doc, e.position()
        if e.button() != Qt.LeftButton or not doc.effect:
            return
        toggle = bool(e.modifiers() & Qt.ControlModifier)
        shift = bool(e.modifiers() & Qt.ShiftModifier)
        rid = self.row_at(pos.y())
        if rid is None:
            if pos.y() < RULER and pos.x() >= LEFT - 6:
                self.start_scrub(pos.x())
            else:                       # empty space below the rows
                doc.clear_params()
            return
        if pos.x() < LEFT - 6:          # property names
            if rid not in (ACTIVE, MASK):
                doc.select_param(rid, shift, toggle)
            else:
                doc.clear_params()
            return
        item = self.key_near(pos)
        if item:
            keyops.click(doc, item, toggle or shift)
            if rid != MASK and not toggle and not shift:
                doc.focus_param(rid)
            doc.set_time(item[2].t)
            if keyops.is_selected(doc, item[2]):
                doc.interacting = True
                self.drag = ("keys", keyops.Move(doc), item[2].t)
            doc.changed.emit()
            return
        r, edge = self.range_near(pos, rid)
        if r and (rid == ACTIVE or edge != "body"):
            doc.interacting = True
            self.drag = ("range", rid, r, edge, r.start, r.end, self.raw_t(pos.x()))
            return
        self.drag = ("box", pos, pos, toggle or shift)

    def mouseMoveEvent(self, e):
        if not self.drag:
            return
        doc, pos, kind = self.doc, e.position(), self.drag[0]
        if kind == "scrub":
            doc.set_time(self.t_of(pos.x()))
        elif kind == "keys":
            self.drag[1].to(self.t_of(pos.x()) - self.drag[2])
            doc.changed.emit()
        elif kind == "box":
            self.drag = ("box", self.drag[1], pos, self.drag[3])
            self.update()
        else:
            self.drag_range(pos.x())

    def drag_range(self, x):
        _, rid, r, edge, start, end, grab = self.drag
        lists = self.range_lists(rid)
        primary = lists[self.doc.layers.index(self.doc.layer)]
        if edge == "body":
            i = next(n for n, o in enumerate(primary) if o is r)
            lo = primary[i - 1].end if i else 0.0
            hi = primary[i + 1].start if i + 1 < len(primary) else max(end, self.doc.project.duration)
            r.start = max(lo, min(hi - (end - start), self.doc.snap(start + self.raw_t(x) - grab)))
            r.end = r.start + (end - start)
        else:
            set_range(primary, r, **{edge: self.t_of(x)})
        self.doc.changed.emit()

    def mouseReleaseEvent(self, e):
        if e.button() != Qt.LeftButton or not self.drag:
            return
        if self.drag[0] == "box":
            _, a, b, add = self.drag
            if (b - a).manhattanLength() < 4:      # a plain click
                if not add:
                    self.doc.keys = []
                self.doc.set_time(self.t_of(b.x()))
            else:
                rect = QRectF(a, b).normalized()
                found = [s for rid in self.rows() for s in self.row_keys(rid)
                         if rect.contains(QPointF(self.x_of(s[2].t), self.row_y(rid)))]
                old = self.doc.keys if add else []
                ids = {id(s[2]) for s in old}
                self.doc.keys = old + [s for s in found if id(s[2]) not in ids]
            self.drag = None
            self.doc.changed.emit()
        else:
            super().mouseReleaseEvent(e)

    def mouseDoubleClickEvent(self, e):
        doc, pos = self.doc, e.position()
        rid = self.row_at(pos.y())
        if e.button() != Qt.LeftButton or not rid or pos.x() < LEFT or self.key_near(pos):
            return
        if rid == ACTIVE:
            if not self.range_near(pos, rid)[0]:
                self.add_ranges(rid, self.t_of(pos.x()))
        elif rid != MASK:
            doc.focus_param(rid)
            t = self.t_of(pos.x())
            new = []
            for layer, q in doc.pairs([p for p in doc.common_params() if p.id == rid]):
                track = layer.track(q)
                mode = "hold" if q.type in ("bool", "choice") else None
                new.append((layer, rid, track.set_key(t, q.clamp(track.eval(t)), mode, tol=doc.tol)))
            doc.keys = new
            doc.changed.emit()
            doc.commit()

    def add_ranges(self, rid, t):
        options = {} if rid == ACTIVE else {"loop": True, "period": 1.0}
        length = max(1.0, self.doc.project.duration / 4)
        for ranges in self.range_lists(rid):
            add_range(ranges, t, self.doc.project.duration, length, **options)
        self.doc.changed.emit()
        self.doc.commit()

    def remove_range(self, rid, index):
        for ranges in self.range_lists(rid):
            if index < len(ranges) and (rid != ACTIVE or len(ranges) > 1):
                del ranges[index]
        self.doc.changed.emit()
        self.doc.commit()

    def change_range(self, rid, index, attr):
        lists = self.range_lists(rid)
        value = not getattr(lists[self.doc.layers.index(self.doc.layer)][index], attr)
        for ranges in lists:
            if index < len(ranges):
                setattr(ranges[index], attr, value)
        self.doc.changed.emit()
        self.doc.commit()

    def contextMenuEvent(self, e):
        doc, pos = self.doc, QPointF(e.pos())
        rid = self.row_at(pos.y())
        if not rid or self.drag:
            return
        item = self.key_near(pos)
        if item:
            keyops.click(doc, item, False)
            doc.changed.emit()
            self.key_menu(e.globalPos())
            return
        menu = QMenu(self)
        t = self.t_of(pos.x())
        what = "active range" if rid == ACTIVE else "loop range"
        r, _ = self.range_near(pos, rid)
        if r:
            lists = self.range_lists(rid)
            index = next(n for n, o in enumerate(lists[doc.layers.index(doc.layer)]) if o is r)
            for name, attr in (("Repeat (loop)", "loop"), ("Ping-pong", "pingpong")):
                a = menu.addAction(name, lambda attr=attr: self.change_range(rid, index, attr))
                a.setCheckable(True)
                a.setChecked(getattr(r, attr))
            a = menu.addAction(f"Delete {what}", lambda: self.remove_range(rid, index))
            a.setEnabled(rid != ACTIVE or len(lists[doc.layers.index(doc.layer)]) > 1)
        else:
            menu.addAction(f"Add {what} here", lambda: self.add_ranges(rid, t))
        menu.addSeparator()
        self.add_menu_actions(menu, ["add_keyframe", "mask_keyframe", "select_all_keyframes"])
        menu.exec(e.globalPos())
