"""Timeline rows: active ranges, mask keys, and keys and loop ranges per property."""
import math

from PySide6.QtCore import Qt, QPointF, QRectF, QEvent
from PySide6.QtGui import QPainter, QPen, QColor, QPolygonF
from PySide6.QtWidgets import QWidget, QMenu

from .. import themes
from ..curves import add_range, set_range, find_range
from . import keyops
from ..curves import PaintKey
from .document import MASK

RIGHT = 16
MARK_STRIP = 9      # drag here to mark a section for looping
ACTIVE = "active"


def layer_color(doc, layer):
    return themes.curve_color(doc.layers.index(layer))


def diamond(p, pos, color, r=5, hovered=False):
    if hovered:
        p.setBrush(Qt.NoBrush)
        p.setPen(QPen(themes.c("key_selected"), 2))
        p.drawEllipse(pos, r + 5, r + 5)
        r += 2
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
        self.hover = None
        self._pan = None
        self.menu_actions = {}
        self._left = None
        self.setMouseTracking(True)
        for s in (doc.changed, doc.structure, doc.time_changed):
            s.connect(self.on_change)

    def on_change(self):
        self.update()

    # -- geometry (follows the text size) --------------------------------------
    @property
    def left(self):
        if self._left is None:           # asked for at every pixel of a curve
            self._left = max(130, int(self.fontMetrics().height() * 8.2))
        return self._left

    def changeEvent(self, e):
        if e.type() in (QEvent.FontChange, QEvent.StyleChange, QEvent.ApplicationFontChange):
            self._left = None
        super().changeEvent(e)

    @property
    def ruler(self):
        return self.fontMetrics().height() + 4 + MARK_STRIP

    @property
    def row_h(self):
        return self.fontMetrics().height() + 5

    def x_of(self, t):
        start, length = self.doc.view()
        return self.left + (t - start) / length * self.span()

    def span(self):
        return max(1, self.width() - self.left - RIGHT - self.extra_right)

    def raw_t(self, x):
        start, length = self.doc.view()
        return start + (x - self.left) / self.span() * length

    def t_of(self, x):
        return self.doc.snap(max(0.0, min(self.doc.project.duration, self.raw_t(x))))

    def visible(self, t, margin=6):
        return self.left - margin <= self.x_of(t) <= self.left + self.span() + margin

    def draw_mark(self, p):
        if self.doc.mark:
            x0, x1 = (self.x_of(t) for t in self.doc.mark)
            p.fillRect(QRectF(x0, 0, x1 - x0, self.height()), themes.c("mark"))
            solid = QColor(themes.c("mark"))
            solid.setAlpha(230)
            p.fillRect(QRectF(x0, self.ruler - MARK_STRIP, x1 - x0, MARK_STRIP - 1), solid)

    def draw_playhead(self, p):
        if self.visible(self.doc.time, 0):
            x = self.x_of(self.doc.time)
            p.setPen(QPen(themes.c("playhead"), 1))
            p.drawLine(QPointF(x, 0), QPointF(x, self.height()))

    def draw_range(self, p, r, top, height, fill, label=True):
        d = self.doc.project.duration
        x0, x1 = self.x_of(min(r.start, d)), self.x_of(min(r.end, d))
        rect = QRectF(x0, top, max(2.0, x1 - x0), height)
        p.fillRect(rect, fill)
        if r.loop:
            p.setPen(QPen(themes.c("accent"), 1, Qt.DashLine))
            x = r.start + r.period
            while x < min(r.end, d) - 1e-6 and r.period * (self.x_of(1) - self.x_of(0)) > 3:
                p.drawLine(QPointF(self.x_of(x), top), QPointF(self.x_of(x), top + height))
                x += r.period
            if label and rect.width() > 20:
                p.setPen(themes.c("text"))
                p.drawText(rect.adjusted(6, -2, 0, 2), Qt.AlignVCenter, "⇄" if r.pingpong else "↻")

    # -- menus -----------------------------------------------------------------
    def add_menu_actions(self, menu, ids):
        for i in ids:
            if i in self.menu_actions:
                menu.addAction(self.menu_actions[i])

    def key_menu(self, pos):
        """Context menu for the selected keyframes."""
        menu = QMenu(self)
        if any(pid != MASK and not isinstance(k, PaintKey) for _, pid, k in self.doc.keys):
            for title, prefix in (("Both sides", "both"), ("Left side (incoming)", "left"),
                                  ("Right side (outgoing)", "right")):
                self.add_menu_actions(menu.addMenu(title),
                                      [f"{prefix}_{m}" for m in ("smooth", "linear", "hold", "free")])
        if any(pid == MASK for _, pid, _ in self.doc.keys):
            for attr, title, choices in keyops.MASK_OPTIONS:
                sub = menu.addMenu(f"Mask: {title.lower()}")
                for value, name in choices:
                    sub.addAction(name, lambda a=attr, v=value: keyops.set_mask_option(self.doc, a, v))
        painted = keyops.paint_keys(self.doc)
        if painted:
            for attr, title, choices in keyops.MASK_OPTIONS:
                sub = menu.addMenu(f"Liquify: {title.lower()}")
                for value, name in choices:
                    sub.addAction(name, lambda a=attr, v=value: keyops.set_mask_option(self.doc, a, v, painted))
        menu.addSeparator()
        self.add_menu_actions(menu, ["delete"])
        menu.exec(pos)

    def mark_menu(self, pos):
        menu = QMenu(self)
        a = menu.addAction("Loop this part: selected properties",
                           lambda: keyops.loop_mark(self.doc, "properties"))
        a.setEnabled(bool(self.doc.params()))
        if self.doc.fixed_rows:
            menu.addAction("Loop this part: whole effect", lambda: keyops.loop_mark(self.doc, "effect"))
        menu.addSeparator()
        self.add_menu_actions(menu, ["clear_mark"])
        menu.exec(pos)

    # -- zoom, pan, scrub, mark --------------------------------------------------
    def wheelEvent(self, e):
        delta = e.angleDelta().y() or e.angleDelta().x()
        if e.modifiers() & Qt.ControlModifier:
            self.doc.zoom(1.0015 ** delta, self.raw_t(e.position().x()))
        elif e.modifiers() & Qt.ShiftModifier:
            self.doc.pan(-delta / 1200 * self.doc.view()[1])
        else:
            return e.ignore()      # normal scrolling
        e.accept()

    def common_press(self, e):
        """Panning, and marking a section on the strip under the time labels."""
        pos = e.position()
        if e.button() == Qt.MiddleButton:
            self._pan = (pos.x(), self.doc.view()[0])
            return True
        if e.button() != Qt.LeftButton or pos.x() < self.left - 6:
            return False
        in_ruler = pos.y() < self.ruler
        if in_ruler and (pos.y() >= self.ruler - MARK_STRIP or e.modifiers() & Qt.ShiftModifier):
            t = self.t_of(pos.x())
            self.drag = ("mark", t)
            self.doc.mark = None
            main = getattr(self.doc, "main", None)      # only one part is looped at a time
            if main is not None and main.mark:
                main.mark = None
            self.doc.changed.emit()
            return True
        return False

    def common_move(self, e):
        if self._pan:
            x, start = self._pan
            self.doc.view_start = start
            self.doc.pan((x - e.position().x()) / self.span() * self.doc.view()[1])
            return True
        if self.drag and self.drag[0] == "mark":
            a, b = sorted((self.drag[1], self.t_of(e.position().x())))
            self.doc.mark = (a, b) if b - a >= 1 / self.doc.project.fps else None
            self.doc.changed.emit()
            return True
        return False

    def common_release(self, e):
        if e.button() == Qt.MiddleButton:
            self._pan = None
            return True
        if self.drag and self.drag[0] == "mark":
            self.drag = None          # the part now loops in the preview; right-click for more
            return True
        return False

    def set_hover(self, item, cursor=Qt.ArrowCursor):
        self.setCursor(cursor)
        new = item[2] if item else None
        if new is not self.hover:
            self.hover = new
            self.update()

    def leaveEvent(self, _):
        self.set_hover(None)

    def start_scrub(self, x):
        self.drag = ("scrub",)
        self.doc.scrubbing = True
        self.doc.set_time(self.t_of(x))

    def mouseReleaseEvent(self, e):
        if self.common_release(e):
            return
        if e.button() == Qt.LeftButton and self.drag:
            self.drag = None
            self.doc.scrubbing = False
            self.doc.end_interaction()
            self.update()


class DopeSheet(TimeView):
    def rows(self):
        if not self.doc.effect:
            return []
        params = sorted(self.doc.common_params(), key=lambda p: p.type != "warp")    # next to the mask
        return list(self.doc.fixed_rows) + [p.id for p in params]

    def painted_rows(self):
        """Rows of painted properties: their keyframes hold strokes, not a number."""
        return {p.id for p in self.doc.common_params() if p.painted}

    def on_change(self):
        self.setMinimumHeight(self.ruler + self.row_h * max(1, len(self.rows())) + 4)
        self.update()

    def row_at(self, y):
        rows = self.rows()
        i = int((y - self.ruler) // self.row_h)
        return rows[i] if y >= self.ruler and 0 <= i < len(rows) else None

    def row_y(self, rid):
        return self.ruler + self.row_h * self.rows().index(rid) + self.row_h / 2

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
        if not rid or pos.x() < self.left - 6:
            return None
        found = [s for s in self.row_keys(rid) if abs(self.x_of(s[2].t) - pos.x()) < 7]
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
        p.fillRect(self.rect(), themes.c("timeline"))
        themes.paint_background(p, self.rect(), "timeline")
        left, ruler, row_h = self.left, self.ruler, self.row_h
        dur = doc.project.duration
        start, length = doc.view()
        text_y = self.fontMetrics().ascent() + 2
        step = next((s for s in (0.05, 0.1, 0.25, 0.5, 1, 2, 5, 10, 30, 60, 300, 600)
                     if s / length * self.span() >= 55), 600)
        for i in range(math.ceil(start / step - 1e-9), int((start + length) / step + 1e-9) + 1):
            x = self.x_of(i * step)
            p.setPen(themes.c("grid"))
            p.drawLine(QPointF(x, ruler - 6), QPointF(x, self.height()))
            p.setPen(themes.c("text"))
            p.drawText(QPointF(x + 3, text_y), f"{round(i * step, 2):g}s")
        strip = QColor(themes.c("mark"))
        strip.setAlpha(35)
        p.fillRect(QRectF(left, ruler - MARK_STRIP, self.span(), MARK_STRIP - 1), strip)
        p.setPen(themes.c("text"))
        p.drawText(8, int(text_y), f"{doc.time:.2f} / {dur:g} s")
        chosen = [q.id for q in doc.params()]
        labels = {ACTIVE: "Active (on)", MASK: "Mask"}
        labels.update({q.id: q.label for q in doc.common_params()})
        icon = themes.icon_pixmap("property_icon", row_h - 7)
        for i, rid in enumerate(self.rows()):
            top = ruler + row_h * i
            if rid in chosen:
                p.fillRect(QRectF(0, top, self.width(), row_h), themes.c("row"))
            animated = any(keyops.keys_of(l, rid) for l in doc.layers) if rid != ACTIVE else True
            p.setClipping(False)
            x = 8
            if not icon.isNull() and rid != ACTIVE:
                p.drawPixmap(4, int(top + 3), icon)
                x = 8 + icon.width()
            p.setPen(themes.c("animated" if animated else "muted"))
            p.drawText(x, int(top + text_y), p.fontMetrics().elidedText(
                labels[rid], Qt.ElideRight, left - x - 4))
            p.setClipRect(QRectF(left - 7, ruler, self.span() + 14, self.height()))
            lists = self.range_lists(rid)
            primary = doc.layers.index(doc.layer)
            for n, ranges in enumerate(lists):
                for r in ranges:
                    if rid == ACTIVE:
                        fill = themes.c("active_range")
                        if n != primary:
                            fill.setAlpha(45)
                        self.draw_range(p, r, top + 3, row_h - 6, fill, n == primary)
                        if n == primary:
                            for edge in (r.start, r.end):
                                p.fillRect(QRectF(self.x_of(min(edge, dur)) - 2, top + 2, 4,
                                                  row_h - 4), themes.c("text"))
                    else:
                        self.draw_range(p, r, top + 2, row_h - 4, themes.c("loop_range"), n == primary)
            for layer, pid, k in self.row_keys(rid):
                if not self.visible(k.t):
                    continue
                pos = QPointF(self.x_of(k.t), top + row_h / 2)
                color = themes.c("keyframe") if len(doc.selected) == 1 else layer_color(doc, layer)
                if keyops.is_selected(doc, k):
                    color = themes.c("key_selected")
                if getattr(k, "transition", None) == "teleport":
                    half = 6 if k is self.hover else 4
                    p.setBrush(color)
                    p.setPen(QPen(themes.c("key_selected") if k is self.hover else QColor(0, 0, 0),
                                  2 if k is self.hover else 1))
                    p.drawRect(QRectF(pos.x() - half, pos.y() - half, half * 2, half * 2))
                else:
                    diamond(p, pos, color, 5, k is self.hover)
            p.setClipping(False)
        p.setClipRect(QRectF(left, 0, self.span() + 2, self.height()))
        self.draw_mark(p)
        if self.drag and self.drag[0] == "box":
            p.setPen(QPen(themes.c("accent"), 1))
            fill = themes.c("accent")
            fill.setAlpha(40)
            p.setBrush(fill)
            p.drawRect(QRectF(self.drag[1], self.drag[2]).normalized())
        self.draw_playhead(p)

    def mousePressEvent(self, e):
        doc, pos = self.doc, e.position()
        if self.common_press(e):
            return
        if e.button() != Qt.LeftButton:
            return
        if not doc.effect:                      # nothing selected: the timeline still moves
            if e.position().x() >= self.left - 6:
                self.start_scrub(e.position().x())
            return
        toggle = bool(e.modifiers() & Qt.ControlModifier)
        shift = bool(e.modifiers() & Qt.ShiftModifier)
        rid = self.row_at(pos.y())
        if rid is None:
            if pos.y() < self.ruler and pos.x() >= self.left - 6:
                self.start_scrub(pos.x())
            else:                       # empty space below the rows
                doc.clear_params()
            return
        if pos.x() < self.left - 6:     # property names
            if rid not in (ACTIVE, MASK) and rid not in self.painted_rows():
                doc.select_param(rid, shift, toggle)
            else:
                doc.clear_params()
            return
        item = self.key_near(pos)
        if item:
            keyops.click(doc, item, toggle or shift)
            if rid != MASK and rid not in self.painted_rows() and not toggle and not shift:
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
        if self.common_move(e):
            return
        doc, pos = self.doc, e.position()
        if not self.drag:
            item = self.key_near(pos)
            cursor = Qt.ArrowCursor
            rid = self.row_at(pos.y())
            if item:
                cursor = Qt.PointingHandCursor
            elif rid and pos.x() >= self.left - 6 and self.range_near(pos, rid)[1] in ("start", "end"):
                cursor = Qt.SizeHorCursor
            elif self.ruler - MARK_STRIP <= pos.y() < self.ruler and pos.x() >= self.left:
                cursor = Qt.IBeamCursor
            self.set_hover(item, cursor)
            return
        kind = self.drag[0]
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
        if e.button() == Qt.LeftButton and self.drag and self.drag[0] == "box":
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
        if e.button() != Qt.LeftButton or not rid or pos.x() < self.left or self.key_near(pos):
            return
        if rid == ACTIVE:
            if not self.range_near(pos, rid)[0]:
                self.add_ranges(rid, self.t_of(pos.x()))
        elif rid != MASK and rid not in self.painted_rows():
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
        if pos.y() < self.ruler and doc.mark:
            return self.mark_menu(e.globalPos())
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
        self.add_menu_actions(menu, ["add_keyframe", "mask_keyframe", "select_all_keyframes",
                                     "generate_curve", "zoom_fit"])
        menu.exec(e.globalPos())
