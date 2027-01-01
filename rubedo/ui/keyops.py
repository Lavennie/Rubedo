"""Operations on the selected keyframes (shared by timeline, curve editor and menus)."""
import random

from ..curves import PaintKey, Range, add_range, MIN_LEN
from .document import MASK


def keys_of(layer, pid):
    if pid == MASK:
        return layer.mask_keys
    track = layer.tracks.get(pid)
    return track.keys if track else []


def is_selected(doc, key):
    return any(k is key for _, _, k in doc.keys)


def click(doc, item, toggle):
    """Selection rules: ctrl toggles; clicking an already selected key keeps the group."""
    if toggle:
        if is_selected(doc, item[2]):
            doc.keys = [s for s in doc.keys if s[2] is not item[2]]
        else:
            doc.keys = doc.keys + [item]
    elif not is_selected(doc, item[2]):
        doc.keys = [item]


class Move:
    """Drags the selected keys together; keys never pass or merge with unselected ones."""

    def __init__(self, doc):
        self.doc = doc
        self.items = [(layer, pid, k, k.t, getattr(k, "v", 0.0)) for layer, pid, k in doc.keys
                      if any(x is k for x in keys_of(layer, pid))]

    def to(self, dt, value_change=None):
        """value_change(layer, pid, original_value) -> new value."""
        doc = self.doc
        chosen = {id(item[2]) for item in self.items}
        lo, hi = -float("inf"), float("inf")
        for layer, pid, key, t0, _ in self.items:
            lo = max(lo, min(0.0, -t0))
            hi = min(hi, max(t0, doc.project.duration) - t0)
            keys = keys_of(layer, pid)
            i = next(n for n, k in enumerate(keys) if k is key)
            gap = 1 / doc.project.fps
            before = next((k for k in reversed(keys[:i]) if id(k) not in chosen), None)
            after = next((k for k in keys[i + 1:] if id(k) not in chosen), None)
            if before:
                lo = max(lo, min(0.0, before.t + gap - t0))
            if after:
                hi = min(hi, max(0.0, after.t - gap - t0))
        dt = max(lo, min(hi, dt))
        for layer, pid, key, t0, v0 in self.items:
            key.t = t0 + dt
            if value_change and pid != MASK and not isinstance(key, PaintKey):
                key.v = value_change(layer, pid, v0)


def delete(doc):
    if not doc.keys:
        return
    for layer, pid, key in doc.keys:
        if pid == MASK:
            if any(k is key for k in layer.mask_keys):
                layer.remove_mask_key(key)
        elif pid in layer.tracks and any(k is key for k in layer.tracks[pid].keys):
            layer.tracks[pid].remove(key)
    doc.keys = []
    doc.changed.emit()
    doc.commit()


def set_mode(doc, mode, sides=("left", "right")):
    for layer, pid, key in doc.keys:
        if pid == MASK or isinstance(key, PaintKey):
            continue
        effect = doc.effects.get(layer.effect_id)
        param = effect.param(pid) if effect else None
        if param and param.type in ("bool", "choice") and mode != "hold":
            continue
        track = layer.tracks[pid]
        i = next((n for n, k in enumerate(track.keys) if k is key), None)
        if i is None:
            continue
        for side in sides:
            if mode == "free":   # start the handle where the curve already is
                setattr(key, side + "_slope", track.slope(i, side))
            setattr(key, side, mode)
    doc.changed.emit()
    doc.commit()


MASK_OPTIONS = (
    ("transition", "Change", (("shift", "Shift into next shape"),
                              ("teleport", "Teleport to next shape"))),
    ("easing", "Speed", (("flow", "Flow (no stopping at keyframes)"), ("linear", "Linear"),
                         ("ease_in", "Ease in"), ("ease_out", "Ease out"),
                         ("ease_in_out", "Ease in and out"), ("overshoot", "Overshoot"),
                         ("bounce", "Bounce"))),
    ("path", "Path", (("smooth", "Smooth curve through keyframes"), ("straight", "Straight lines"),
                      ("arc_left", "Arc to the left"), ("arc_right", "Arc to the right"))),
)


def paint_keys(doc):
    """The selected liquify keyframes."""
    return [k for _, _, k in doc.keys if isinstance(k, PaintKey)]


def set_mask_option(doc, attr, value, keys=None):
    """Change, speed or path of mask keyframes (or of liquify ones, which have the same)."""
    for key in keys if keys is not None else [k for _, pid, k in doc.keys if pid == MASK]:
        setattr(key, attr, value)
    doc.changed.emit()
    doc.commit()


def loop_mark(doc, what):
    """Makes the marked section repeat, for the selected properties or the whole effect."""
    if not doc.mark or not doc.layer:
        return
    a, b = doc.mark
    total, period = doc.project.duration, b - a
    if what == "effect" or not doc.params():
        for layer in doc.layers:
            r = layer.active_range(a)
            if r and a - r.start >= MIN_LEN:      # repeat starts exactly at the mark
                new = Range(a, r.end, False, r.period, r.pingpong)
                r.end = a
                layer.ranges.insert(layer.ranges.index(r) + 1, new)
                r = new
            r = r or add_range(layer.ranges, a, total)
            if r:
                r.loop, r.period = True, period
    else:
        for layer, param in doc.pairs():
            track = layer.track(param)
            later = [r.start for r in track.loops if r.start >= b]
            end = min(later, default=total)
            kept = []
            for r in track.loops:
                if r.start < a < r.end:
                    r.end = a
                if r.end <= a or r.start >= end:
                    kept.append(r)
            track.loops = sorted(kept + [Range(a, end, True, period)], key=lambda r: r.start)
    doc.mark = None
    doc.changed.emit()
    doc.commit()


SHAPES = ("Sine", "Triangle", "Square", "Sawtooth", "Random", "Steps", "Pulse")


def generate(doc, shape, start, end, cycles, low, high, seed=1):
    """Writes a wave into the selected properties. low and high are 0..1 of each range."""
    if end - start <= 0 or not doc.params():
        return
    rng = random.Random(seed)
    cycles = max(1, int(cycles))
    step = (end - start) / cycles
    points = []                       # (time, 0..1, curve type)
    for i in range(cycles):
        t = start + i * step
        if shape == "Sine":
            points += [(t, 0, "smooth"), (t + step / 2, 1, "smooth")]
        elif shape == "Triangle":
            points += [(t, 0, "linear"), (t + step / 2, 1, "linear")]
        elif shape == "Square":
            points += [(t, 0, "hold"), (t + step / 2, 1, "hold")]
        elif shape == "Sawtooth":
            points += [(t, 0, "linear"), (t + step * 0.98, 1, ("linear", "hold"))]
        elif shape == "Random":
            points.append((t, rng.random(), "smooth"))
        elif shape == "Steps":
            points.append((t, i / max(1, cycles - 1), "hold"))
        else:                         # Pulse
            points += [(t, 1, "linear"), (t + step * 0.3, 0, "linear")]
    points.append((end, {"Steps": 1, "Sawtooth": 0, "Pulse": 1, "Random": rng.random()}.get(shape, 0),
                   "smooth" if shape in ("Sine", "Random") else "linear"))
    doc.keys = []
    for layer, param in doc.pairs():
        if param.type == "color":           # a wave of numbers makes no sense for a colour
            continue
        track = layer.track(param)
        track.keys = [k for k in track.keys if not start - 1e-6 <= k.t <= end + 1e-6]
        for t, level, mode in points:
            left, right = mode if isinstance(mode, tuple) else (mode, mode)
            if param.type in ("bool", "choice"):
                left = right = "hold"
            value = param.clamp(param.min + (low + (high - low) * level) * (param.max - param.min))
            key = track.set_key(doc.snap(t), value, tol=doc.tol)
            key.left, key.right = left, right
            doc.keys.append((layer, param.id, key))
    doc.changed.emit()
    doc.commit()


def add_at_playhead(doc):
    """A keyframe on every selected property of every selected layer."""
    new = []
    for layer, param in doc.pairs():
        value = layer.value(param, doc.time)
        mode = "hold" if param.type in ("bool", "choice") else None
        key = layer.track(param).set_key(doc.key_time(layer, param.id), value, mode, tol=doc.tol)
        new.append((layer, param.id, key))
    if new:
        doc.keys = new
        doc.changed.emit()
        doc.commit()


def all_keys(doc):
    out = [(l, p.id, k) for l, p in doc.pairs(doc.common_params()) for k in keys_of(l, p.id)]
    return out + [(l, MASK, k) for l in doc.layers for k in l.mask_keys]


def jump(doc, direction):
    """Move the playhead to the previous/next keyframe of the selection."""
    times = sorted({doc.snap(k.t) for _, _, k in all_keys(doc)})
    if direction < 0:
        times = [t for t in times if t < doc.time - doc.tol]
    else:
        times = [t for t in times if t > doc.time + doc.tol]
    if times:
        doc.set_time(times[-1] if direction < 0 else times[0])
