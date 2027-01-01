"""Things you can drag directly on the picture.

Effects say in effect.json which of their properties have handles ("handles": [...]):
  point     {"x", "y"}                       a spot (values 0..1 of the picture)
  radius    {"param", "center", "unit"}      a circle
  distance  {"param", "center", "unit"}      a dashed circle: how far from the centre
  angle     {"param", "center", "zero"}      a direction or a twist, in degrees clockwise
  line      {"start": [x, y], "end": [x, y]} a line with two ends
  field     {"param"}                        a painted energy field
  warp      {"param"}                        liquify brush strokes
  level     {"param"}                        a horizontal line, such as a horizon
"unit" is "height" (of the picture height), "halfmax" or "halfaxes"."""
import math

from PySide6.QtCore import Qt, QPointF, QRectF, QTimer, QObject
from PySide6.QtGui import QPainter, QPen, QColor, QPolygonF

from .. import themes, liquify

GRAB = 10          # how close (pixels) counts as on a handle
ARM = 56           # length of a direction arrow
CLICK = 4          # moving less than this (pixels) is still a click
HELD = 4           # a liquify click held for this many dabs keeps what it built up
CLICK_STRENGTH = 4       # otherwise it counts as this many
OPACITY = 0.55           # how solid handles and the mask tint are drawn over the picture


def set_opacity(percent):
    global OPACITY
    OPACITY = min(1.0, max(0.1, percent / 100))


WARP_TOOLS = (("push", "Push"), ("twirl_left", "Twirl left"), ("twirl_right", "Twirl right"),
              ("bloat", "Bloat"), ("pinch", "Pinch"), ("restore", "Restore"))


def _outline(p, draw, color=None, width=1.5, style=Qt.SolidLine):
    for c, w in ((QColor(0, 0, 0, 170), width + 2), (color or QColor(255, 255, 255), width)):
        p.setPen(QPen(c, w, style))
        draw()


def _dot(p, pos, hot, r=6, square=False):
    p.setBrush(themes.c("accent") if hot else QColor(255, 255, 255))
    p.setPen(QPen(QColor(0, 0, 0, 200), 1.5))
    if square:
        p.drawRect(QRectF(pos.x() - r, pos.y() - r, 2 * r, 2 * r))
    else:
        p.drawEllipse(pos, r, r)
    p.setBrush(Qt.NoBrush)


def _arrow(p, a, b):
    d = b - a
    length = math.hypot(d.x(), d.y())
    if length < 2:
        return
    u = d / length
    n = QPointF(-u.y(), u.x())
    _outline(p, lambda: p.drawLine(a, b))
    p.setPen(Qt.NoPen)
    p.setBrush(QColor(255, 255, 255))
    p.drawPolygon(QPolygonF([b + u * 4, b - u * 5 + n * 4, b - u * 5 - n * 4]))
    p.setBrush(Qt.NoBrush)


def _dist(a, b):
    return math.hypot(a.x() - b.x(), a.y() - b.y())


def _segment_distance(p, a, b):
    d = b - a
    length2 = d.x() ** 2 + d.y() ** 2
    t = 0 if not length2 else max(0.0, min(1.0, ((p.x() - a.x()) * d.x() + (p.y() - a.y()) * d.y()) / length2))
    return _dist(p, a + d * t)


class EffectHandles(QObject):
    """The handles of the primary effect, drawn over the preview."""

    def __init__(self, canvas, doc):
        super().__init__(canvas)
        self.canvas, self.doc = canvas, doc
        self.visible = True
        self.node_radius, self.node_strength = 0.12, 1.0
        self.warp_tool, self.warp_radius, self.warp_strength = "push", 0.12, 1.0
        self._drag = None
        self._hot = None
        self._mouse = None
        self._hold = QTimer(self, interval=90)
        self._hold.timeout.connect(self._keep_brushing)

    # -- what there is -----------------------------------------------------------
    @property
    def specs(self):
        effect = self.doc.effect
        if not self.visible or self.canvas.painting or effect is None or not self.doc.layer:
            return []
        return effect.handles

    def val(self, pid):
        return self.doc.layer.value(self.doc.effect.param(pid), self.doc.time)

    def put(self, pid, value):
        """Changes a property on every selected effect that has it."""
        for layer in self.doc.layers:
            effect = self.doc.effects.get(layer.effect_id)
            param = effect.param(pid) if effect else None
            if param and effect.id == self.doc.effect.id:
                if param.painted:
                    layer.track(param).value = value
                else:
                    self.doc.set_value(layer, param, value)

    # -- geometry ------------------------------------------------------------------
    def screen(self, x, y):
        r = self.canvas.target_rect()
        return QPointF(r.left() + x * r.width(), r.top() + y * r.height())

    def norm(self, pos):
        r = self.canvas.target_rect()
        return (pos.x() - r.left()) / r.width(), (pos.y() - r.top()) / r.height()

    def center(self, spec):
        names = spec.get("center")
        if not names:
            return self.screen(0.5, 0.5)
        return self.screen(*(self.val(n) if isinstance(n, str) else n for n in names))

    def radii(self, spec):
        """(rx, ry) on screen."""
        r = self.canvas.target_rect()
        v, unit = self.val(spec["param"]), spec.get("unit", "height")
        if unit == "halfmax":
            px = v * max(r.width(), r.height()) / 2
            return px, px
        if unit == "halfaxes":
            return v * r.width() / 2, v * r.height() / 2
        return v * r.height(), v * r.height()

    def radius_grip(self, spec):
        c, (rx, ry) = self.center(spec), self.radii(spec)
        a = math.radians(135 if spec["type"] == "distance" else -45)
        return c + QPointF(rx * math.cos(a), ry * math.sin(a))

    def angle_grip(self, spec):
        a = math.radians(self.val(spec["param"]) + spec.get("zero", 0))
        return self.center(spec) + QPointF(math.cos(a), math.sin(a)) * ARM

    def line_ends(self, spec):
        return [self.screen(self.val(spec[k][0]), self.val(spec[k][1])) for k in ("start", "end")]

    def nodes(self, spec):
        return self.val(spec["param"]) or []

    def node_screen(self, node):
        r = self.canvas.target_rect()
        return self.screen(node["x"], node["y"]), node["r"] * r.height()

    # -- finding what is under the mouse --------------------------------------------
    def hit(self, pos):
        """(spec index, part, extra) or None. Small grips win over rings and lines."""
        specs = self.specs
        found = []
        for i, h in enumerate(specs):
            kind = h["type"]
            if kind == "point":
                d = _dist(pos, self.screen(self.val(h["x"]), self.val(h["y"])))
                if d <= GRAB:
                    found.append((0, d, (i, "point", None)))
            elif kind in ("radius", "distance"):
                d = _dist(pos, self.radius_grip(h))
                if d <= GRAB:
                    found.append((1, d, (i, "radius", None)))
                else:
                    c, (rx, ry) = self.center(h), self.radii(h)
                    if rx > 2 and ry > 2:
                        k = math.hypot((pos.x() - c.x()) / rx, (pos.y() - c.y()) / ry)
                        off = abs(k - 1) * min(rx, ry)
                        if off <= 5:
                            found.append((4, off, (i, "radius", None)))
            elif kind == "angle":
                d = _dist(pos, self.angle_grip(h))
                if d <= GRAB:
                    found.append((0, d, (i, "angle", None)))
            elif kind == "level":
                off = abs(pos.y() - self.screen(0, self.val(h["param"])).y())
                r = self.canvas.target_rect()
                if off <= 6 and r.left() - GRAB <= pos.x() <= r.right() + GRAB:
                    found.append((3, off, (i, "level", None)))
            elif kind == "line":
                a, b = self.line_ends(h)
                for name, end in (("start", a), ("end", b)):
                    if _dist(pos, end) <= GRAB:
                        found.append((0, _dist(pos, end), (i, name, None)))
                if _segment_distance(pos, a, b) <= 6:
                    found.append((3, 0, (i, "both", None)))
            elif kind == "field":
                for n, node in enumerate(self.nodes(h)):
                    c, r = self.node_screen(node)
                    d = _dist(pos, c)
                    if d <= max(GRAB, min(r * 0.35, 22)):
                        found.append((2, d, (i, "node", n)))
        return min(found, key=lambda f: f[:2])[2] if found else None

    def paint_spec(self):
        return next(((i, h) for i, h in enumerate(self.specs) if h["type"] in ("field", "warp")), None)

    # -- mouse ---------------------------------------------------------------------
    def press(self, e):
        if not self.specs or e.button() not in (Qt.LeftButton, Qt.RightButton):
            return False
        pos = e.position()
        found = self.hit(pos)
        erase = e.button() == Qt.RightButton
        x, y = self.norm(pos)
        inside = -0.1 <= x <= 1.1 and -0.1 <= y <= 1.1
        if erase:                                  # the right button rubs out what was painted
            painted = self.paint_spec()
            if painted is None or not inside or (found and found[1] != "node"):
                return False
            spec = painted[1]
            self.doc.interacting = True
            if spec["type"] == "field":
                self._drag = {"spec": spec, "part": "rub", "start": QPointF(pos)}
                if found:                          # a click on a dot takes just that one
                    nodes = [dict(n) for n in self.nodes(spec)]
                    del nodes[found[2]]
                    self.put(spec["param"], nodes)
                else:
                    self._rub(pos)
            else:
                self._start_brush(spec, pos, "restore")
        elif found:
            i, part, extra = found
            spec = self.specs[i]
            self._drag = {"spec": spec, "part": part, "extra": extra, "start": QPointF(pos)}
            if part == "angle":
                c = self.center(spec)
                self._drag["angle"] = self.val(spec["param"])
                self._drag["last"] = math.degrees(math.atan2(pos.y() - c.y(), pos.x() - c.x()))
            elif part == "both":
                self._drag["ends"] = [self.val(n) for n in spec["start"] + spec["end"]]
            elif part == "node":
                self._drag["nodes"] = [dict(n) for n in self.nodes(spec)]
                self._drag["direct"] = bool(e.modifiers() & Qt.ShiftModifier)
        else:
            painted = self.paint_spec()
            if painted is None or not inside:
                return False
            spec = painted[1]
            self.doc.interacting = True
            if spec["type"] == "field":
                self._drag = {"spec": spec, "part": "field", "last": (x, y), "start": QPointF(pos)}
                node = {"x": x, "y": y, "r": self.node_radius, "s": self.node_strength, "dx": 0.0, "dy": 0.0}
                self._drag["count"] = 1
                self.put(spec["param"], [*self.nodes(spec), node])
            else:
                self._start_brush(spec, pos, self.warp_tool)
        self.doc.interacting = True
        self.doc.changed.emit()
        return True

    def move(self, e):
        pos = e.position()
        self._mouse = QPointF(pos)
        if self._drag is None:
            hot = self.hit(pos) if self.specs else None
            if hot != self._hot:
                self._hot = hot
                self.canvas.setCursor(Qt.SizeAllCursor if hot else Qt.ArrowCursor)
            self.canvas.update()
            return False
        d = self._drag
        spec, part = d["spec"], d["part"]
        x, y = self.norm(pos)
        if part == "point":
            self.put(spec["x"], x)
            self.put(spec["y"], y)
        elif part == "radius":
            c, r = self.center(spec), self.canvas.target_rect()
            unit = spec.get("unit", "height")
            if unit == "halfaxes":
                value = math.hypot((pos.x() - c.x()) / (r.width() / 2), (pos.y() - c.y()) / (r.height() / 2))
            else:
                value = _dist(pos, c) / (max(r.width(), r.height()) / 2 if unit == "halfmax" else r.height())
            self.put(spec["param"], value)
        elif part == "level":
            self.put(spec["param"], y)
        elif part == "angle":
            c = self.center(spec)
            now = math.degrees(math.atan2(pos.y() - c.y(), pos.x() - c.x()))
            turn = (now - d["last"] + 180) % 360 - 180
            d["last"] = now
            param = self.doc.effect.param(spec["param"])
            value = d["angle"] + turn
            if param.max - param.min <= 360.5:         # a plain direction goes round and round
                value = param.min + (value - param.min) % 360 if param.max - param.min >= 359 else value
            if e.modifiers() & Qt.ShiftModifier:
                self.put(spec["param"], round(value / 15) * 15)
            else:
                self.put(spec["param"], value)
            d["angle"] = max(param.min, min(param.max, value))
        elif part in ("start", "end"):
            if e.modifiers() & Qt.ShiftModifier:       # snap the line to 45 degree steps
                other = self.line_ends(spec)[1 if part == "start" else 0]
                delta = pos - other
                a = round(math.atan2(delta.y(), delta.x()) / (math.pi / 4)) * (math.pi / 4)
                length = math.hypot(delta.x(), delta.y())
                x, y = self.norm(other + QPointF(math.cos(a), math.sin(a)) * length)
            self.put(spec[part][0], x)
            self.put(spec[part][1], y)
        elif part == "both":
            x0, y0 = self.norm(d["start"])
            dx, dy = x - x0, y - y0
            ends = d["ends"]
            dx = max(-min(ends[0], ends[2]), min(1 - max(ends[0], ends[2]), dx))
            dy = max(-min(ends[1], ends[3]), min(1 - max(ends[1], ends[3]), dy))
            for name, value, shift in zip(spec["start"] + spec["end"], ends, (dx, dy, dx, dy)):
                self.put(name, value + shift)
        elif part == "node":
            nodes = [dict(n) for n in d["nodes"]]
            node = nodes[d["extra"]]
            if d["direct"]:
                c, r = self.node_screen(node)
                v = pos - c
                length = math.hypot(v.x(), v.y()) or 1
                node["dx"], node["dy"] = v.x() / length, v.y() / length
            else:
                node["x"], node["y"] = x, y
            self.put(spec["param"], nodes)
        elif part == "field":
            self._chain(spec, x, y)
        elif part == "warp":
            if _dist(pos, d["start"]) > CLICK:
                d["moved"] = True
            self._brush(x, y)
        elif part == "rub":
            if _dist(pos, d["start"]) > CLICK:
                self._rub(pos)
        self.doc.changed.emit()
        return True

    def _chain(self, spec, x, y):
        """Dragging paints a row of nodes pointing the way you moved."""
        d = self._drag
        lx, ly = d["last"]
        w, h = self.doc.project.size
        vx, vy = (x - lx) * w / h, y - ly
        step = math.hypot(vx, vy)
        if step < self.node_radius * 0.55:
            return
        ux, uy = vx / step, vy / step
        nodes = [dict(n) for n in self.nodes(spec)]
        nodes[-1]["dx"], nodes[-1]["dy"] = ux, uy
        nodes.append({"x": x, "y": y, "r": self.node_radius, "s": self.node_strength, "dx": ux, "dy": uy})
        d["last"] = (x, y)
        self.put(spec["param"], nodes)

    def _start_brush(self, spec, pos, tool):
        x, y = self.norm(pos)
        self._drag = {"spec": spec, "part": "warp", "start": QPointF(pos), "last": (x, y), "mouse": (x, y),
                      "first": (x, y), "tool": tool, "moved": False, "made": {}}
        self.canvas.renderer.full_liquify = set(self.doc.layers)
        self._stamp(x, y, 0.0, 0.0)
        if tool != "push":
            self._hold.start()

    def _stamp(self, x, y, dx, dy, tool=None, strength=None, instead=False):
        """Adds one dab to every selected liquify. instead: it replaces what this drag made so far."""
        d, doc = self._drag, self.doc
        tool = tool or d["tool"]
        if tool == "push" and not dx and not dy:
            return
        stroke = {"tool": tool, "x": round(x, 4), "y": round(y, 4), "dx": round(dx, 4),
                  "dy": round(dy, 4), "r": self.warp_radius, "s": strength or self.warp_strength}
        for layer in doc.layers:
            effect = doc.effects.get(layer.effect_id)
            if not effect or effect.id != doc.effect.id:
                continue
            param = effect.param(d["spec"]["param"])
            if tool == "restore" and not layer.value(param, doc.time):
                continue                       # nothing there to rub out
            made = d["made"].get(layer, 0)
            layer.add_stroke(param, stroke, doc.key_time(layer, param.id), doc.time, doc.tol, doc.aspect,
                             made if instead else 0)
            d["made"][layer] = 1 if instead else made + 1

    def _click(self):
        """A click without dragging still has a clear effect: a bulge, or the chosen tool at once."""
        d = self._drag
        if not d["moved"] and max(d["made"].values(), default=0) < HELD:
            tool = "bloat" if d["tool"] == "push" else d["tool"]
            self._stamp(*d["first"], 0.0, 0.0, tool, self.warp_strength * CLICK_STRENGTH, instead=True)

    def _rub(self, pos):
        """Removes the energy dots under the brush."""
        spec = self._drag["spec"]
        reach = max(GRAB, self.node_radius * self.canvas.target_rect().height())
        nodes = self.nodes(spec)
        kept = [n for n in nodes if _dist(pos, self.node_screen(n)[0]) > reach]
        if len(kept) < len(nodes):
            self.put(spec["param"], [dict(n) for n in kept])

    def _brush(self, x, y):
        d = self._drag
        d["mouse"] = (x, y)
        lx, ly = d["last"]
        w, h = self.doc.project.size
        if math.hypot((x - lx) * w / h, y - ly) >= self.warp_radius * 0.15:
            self._stamp(x, y, x - lx, y - ly)
            d["last"] = (x, y)

    def _keep_brushing(self):
        if self._drag and self._drag["part"] == "warp":
            self._stamp(*self._drag["mouse"], 0.0, 0.0)
            self.doc.changed.emit()

    def release(self, _=None):
        if self._drag is None:
            return False
        if self._drag["part"] == "warp":
            self._click()
            self.canvas.renderer.full_liquify = set()
        self._drag = None
        self._hold.stop()
        self.doc.end_interaction()
        self.doc.changed.emit()
        return True

    def wheel(self, e):
        """Over a field node: its size. With Ctrl anywhere on a painted effect: the brush size."""
        if not self.specs:
            return False
        factor = 1.0015 ** -e.angleDelta().y()          # the same way round as the mask brush
        found = self.hit(e.position())
        if found and found[1] == "node":
            spec = self.specs[found[0]]
            nodes = [dict(n) for n in self.nodes(spec)]
            node = nodes[found[2]]
            node["r"] = max(0.02, min(1.5, node["r"] * factor))
            self.put(spec["param"], nodes)
            self.doc.changed.emit()
            self.doc.commit(("node", found[2]))
            return True
        painted = self.paint_spec()
        if painted and e.modifiers() & Qt.ControlModifier:
            if painted[1]["type"] == "field":
                self.node_radius = max(0.02, min(1.0, self.node_radius * factor))
            else:
                self.warp_radius = max(0.02, min(0.6, self.warp_radius * factor))
            self.doc.changed.emit()
            self.canvas.update()
            return True
        return False

    def double_click(self, e):
        """Puts the handle back where it started."""
        found = self.hit(e.position()) if self.specs else None
        if not found or found[1] == "node":
            return False
        spec, part = self.specs[found[0]], found[1]
        names = {"point": lambda: [spec["x"], spec["y"]], "radius": lambda: [spec["param"]],
                 "angle": lambda: [spec["param"]], "level": lambda: [spec["param"]], "start": lambda: spec["start"],
                 "end": lambda: spec["end"], "both": lambda: spec["start"] + spec["end"]}[part]()
        for name in names:
            self.put(name, self.doc.effect.param(name).default)
        self.doc.changed.emit()
        self.doc.commit()
        return True

    def leave(self):
        self._mouse = None

    # -- drawing -------------------------------------------------------------------
    def paint(self, p):
        specs = self.specs
        if not specs:
            return
        p.save()
        p.setOpacity(OPACITY)
        p.setRenderHint(QPainter.Antialiasing)
        hot = self._hot
        for i, h in enumerate(specs):
            kind = h["type"]
            is_hot = hot is not None and hot[0] == i
            label, at = h.get("label", ""), None
            if kind == "point":
                at = self.screen(self.val(h["x"]), self.val(h["y"]))
                _outline(p, lambda: (p.drawLine(at - QPointF(12, 0), at + QPointF(12, 0)),
                                     p.drawLine(at - QPointF(0, 12), at + QPointF(0, 12))))
                _dot(p, at, is_hot)
            elif kind in ("radius", "distance"):
                c, (rx, ry) = self.center(h), self.radii(h)
                _outline(p, lambda: p.drawEllipse(c, rx, ry),
                         style=Qt.DashLine if kind == "distance" else Qt.SolidLine)
                at = self.radius_grip(h)
                _dot(p, at, is_hot, 5, True)
            elif kind == "angle":
                c, at = self.center(h), self.angle_grip(h)
                _arrow(p, c, at)
                _dot(p, at, is_hot, 5)
                label = f"{label} {self.val(h['param']):.0f}°"
            elif kind == "level":
                y = self.screen(0, self.val(h["param"])).y()
                r = self.canvas.target_rect()
                a, b = QPointF(r.left(), y), QPointF(r.right(), y)
                _outline(p, lambda: p.drawLine(a, b), width=1.5, style=Qt.DashLine)
                at = QPointF(r.left() + r.width() * 0.08, y)
                _dot(p, at, is_hot, 5, True)
            elif kind == "line":
                a, b = self.line_ends(h)
                _outline(p, lambda: p.drawLine(a, b), width=2)
                for part, end in (("start", a), ("end", b)):
                    _dot(p, end, is_hot and hot[1] == part)
                at = (a + b) / 2
            elif kind == "field":
                for n, node in enumerate(self.nodes(h)):
                    c, r = self.node_screen(node)
                    lit = is_hot and hot[2] == n
                    _outline(p, lambda: p.drawEllipse(c, r, r), themes.c("accent") if lit else QColor(255, 255, 255, 120),
                             1, Qt.DotLine)
                    if node.get("dx") or node.get("dy"):
                        v = QPointF(node["dx"], node["dy"])
                        _arrow(p, c, c + v * min(34.0, max(14.0, r * 0.7)))
                    _dot(p, c, lit, 4)
            if at is not None and is_hot and label:
                self._text(p, at + QPointF(10, -10), label)
        painted = self.paint_spec()
        if painted and painted[1]["type"] == "warp":
            self._travel(p, painted[1]["param"])
        if painted and self._mouse is not None and (hot is None or self._drag):
            r = (self.node_radius if painted[1]["type"] == "field" else self.warp_radius) \
                * self.canvas.target_rect().height()
            _outline(p, lambda: p.drawEllipse(self._mouse, r, r), width=1)
        if painted:
            text = ("Click or drag to add energy • drag a dot to move it, Shift+drag to aim • right button erases"
                    if painted[1]["type"] == "field" else
                    "Click or drag to liquify • right button erases • Ctrl+wheel: brush size")
            self._text(p, QPointF(10, self.canvas.height() - 10), text)
        p.restore()

    def _travel(self, p, pid):
        """The way distorted areas travel between liquify keyframes."""
        keys = self.doc.layer.track(self.doc.effect.param(pid)).keys
        if len(keys) < 2 or self._drag:
            return
        for line in liquify.travel_lines(keys, self.doc.aspect):
            points = [self.screen(x, y) for x, y in line]
            for color, width, style in ((QColor(0, 0, 0, 160), 3, Qt.SolidLine),
                                        (QColor(255, 255, 255), 1, Qt.DashLine)):
                p.setPen(QPen(color, width, style))
                p.drawPolyline(QPolygonF(points))
            _dot(p, points[0], False, 3)
            _dot(p, points[-1], False, 3)

    def _text(self, p, pos, text):
        box = QRectF(p.fontMetrics().boundingRect(text)).adjusted(-5, -3, 5, 3)
        box.moveBottomLeft(pos)
        p.setPen(Qt.NoPen)
        p.setBrush(QColor(0, 0, 0, 165))
        p.drawRoundedRect(box, 4, 4)
        p.setBrush(Qt.NoBrush)
        p.setPen(QColor(255, 255, 255))
        p.drawText(box, Qt.AlignCenter, text)


class ClipHandles(QObject):
    """Move, resize and turn the selected clip on the editor's preview."""

    def __init__(self, canvas, page):
        super().__init__(canvas)
        self.canvas, self.page = canvas, page
        self.doc = page.doc
        self.visible = True
        self._drag = None

    def geometry(self):
        """(clip, local time, centre, half width, half height, angle) on screen, or None."""
        clip = self.page.clip_doc.clip
        timeline = self.doc.project.timeline
        if not self.visible or clip is None or timeline is None or clip.kind == "audio":
            return None
        track = timeline.find(clip.uid)[0]
        local = self.doc.time - clip.start
        if track is None or track.hidden or not 0 <= local <= clip.duration:
            return None
        try:
            found = self.page.composer().bounds(track, clip, local)
        except (OSError, ValueError, AttributeError):
            return None
        if found is None:
            return None
        (x, y), (w, h), angle = found
        r = self.canvas.target_rect()
        return (clip, local, QPointF(r.left() + x * r.width(), r.top() + y * r.height()),
                w * r.width() / 2, h * r.height() / 2, angle)

    @staticmethod
    def _turn(x, y, angle):
        a = math.radians(angle)
        return QPointF(x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a))

    def points(self, g):
        _, _, c, hw, hh, angle = g
        corners = [c + self._turn(sx * hw, sy * hh, angle) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        return corners, c + self._turn(0, -hh - 22, angle)

    def press(self, e):
        g = self.geometry()
        if g is None or e.button() != Qt.LeftButton:
            return False
        clip, local, c, hw, hh, angle = g
        corners, knob = self.points(g)
        pos = e.position()
        if _dist(pos, knob) <= GRAB:
            part = "rotation"
        elif any(_dist(pos, q) <= GRAB for q in corners):
            part = "scale"
        else:
            d = self._turn(pos.x() - c.x(), pos.y() - c.y(), -angle)
            if abs(d.x()) > hw or abs(d.y()) > hh:
                return False
            part = "move"
        self._drag = {"part": part, "start": QPointF(pos), "center": c, "moved": False,
                      "x": clip.value("x", local), "y": clip.value("y", local),
                      "scale": clip.value("scale", local), "rotation": clip.value("rotation", local),
                      "distance": max(1.0, _dist(pos, c)),
                      "bearing": math.degrees(math.atan2(pos.y() - c.y(), pos.x() - c.x()))}
        return True

    def _set(self, pid, value):
        doc = self.page.clip_doc
        layer = next((l for l in doc.layers if l.clip is doc.clip), None)
        if layer:
            doc.set_value(layer, doc.effects[layer.effect_id].param(pid), value)

    def move(self, e):
        d = self._drag
        if d is None:
            return False
        pos = e.position()
        if not d["moved"]:
            if _dist(pos, d["start"]) < 3:
                return True
            d["moved"] = True
            self.doc.interacting = True
        r, c = self.canvas.target_rect(), d["center"]
        if d["part"] == "move":
            x = d["x"] + (pos.x() - d["start"].x()) / r.width() * 100
            y = d["y"] + (pos.y() - d["start"].y()) / r.height() * 100
            if not e.modifiers() & Qt.AltModifier:          # snap to the middle
                x = 0 if abs(x) * r.width() / 100 < 6 else x
                y = 0 if abs(y) * r.height() / 100 < 6 else y
            self._set("x", x)
            self._set("y", y)
        elif d["part"] == "scale":
            self._set("scale", d["scale"] * _dist(pos, c) / d["distance"])
        else:
            value = d["rotation"] + (math.degrees(math.atan2(pos.y() - c.y(), pos.x() - c.x()))
                                     - d["bearing"] + 180) % 360 - 180
            if e.modifiers() & Qt.ShiftModifier:
                value = round(value / 15) * 15
            self._set("rotation", value)
        self.page.clip_doc.changed.emit()
        return True

    def release(self, _=None):
        if self._drag is None:
            return False
        moved, self._drag = self._drag["moved"], None
        if moved:
            self.doc.end_interaction()
            self.doc.changed.emit()
        return True

    def wheel(self, _):
        return False

    def double_click(self, _):
        return False

    def leave(self):
        pass

    def paint(self, p):
        g = self.geometry()
        if g is None:
            return
        corners, knob = self.points(g)
        p.save()
        p.setOpacity(OPACITY)
        p.setRenderHint(QPainter.Antialiasing)
        _outline(p, lambda: p.drawPolygon(QPolygonF(corners)), themes.c("accent"))
        top = (corners[0] + corners[1]) / 2
        _outline(p, lambda: p.drawLine(top, knob), themes.c("accent"))
        _dot(p, knob, False, 5)
        for q in corners:
            _dot(p, q, False, 5, True)
        p.restore()
