"""Liquify strokes as a displacement field, and the way it changes between keyframes.

The output at uv shows the input at uv + field. Strokes lists and base fields are never changed
in place (a new one is made), so they can be told apart by identity and cached."""
from collections import OrderedDict

import cv2
import numpy as np

from . import easing
from .morph import position

HEIGHT = 360            # fields are this many pixels high
MAX_BLOBS = 10
CACHE = 16
_fields = OrderedDict()     # (aspect, id(strokes), id(base)) -> (strokes, base, field)
_blobs = OrderedDict()      # id(field) -> (field, blobs)


def size_of(aspect):
    return max(8, int(HEIGHT * aspect)), HEIGHT


def build_warp(strokes, aspect, height=HEIGHT, base=None):
    """Adds the strokes to `base` (changed in place), or to an empty field."""
    width = max(8, int(height * aspect))
    disp = np.zeros((height, width, 4), np.float32) if base is None else base
    for s in strokes:
        r = max(s["r"], 0.005)
        x0, x1 = max(0, int((s["x"] - r / aspect) * width)), min(width, int((s["x"] + r / aspect) * width) + 2)
        y0, y1 = max(0, int((s["y"] - r) * height)), min(height, int((s["y"] + r) * height) + 2)
        if x0 >= x1 or y0 >= y1:
            continue
        ys, xs = np.mgrid[y0:y1, x0:x1].astype(np.float32)
        px = ((xs + 0.5) / width - s["x"]) * aspect
        py = (ys + 0.5) / height - s["y"]
        w = np.clip(1 - (px * px + py * py) / (r * r), 0, 1) ** 2 * s.get("s", 1.0)
        box = disp[y0:y1, x0:x1]
        tool = s["tool"]
        if tool == "push":
            box[..., 0] -= s["dx"] * w
            box[..., 1] -= s["dy"] * w
        elif tool in ("twirl_left", "twirl_right"):
            a = w * (1.2 if tool == "twirl_left" else -1.2) * 0.35
            box[..., 0] += (np.cos(a) * px - np.sin(a) * py - px) / aspect
            box[..., 1] += np.sin(a) * px + np.cos(a) * py - py
        elif tool in ("bloat", "pinch"):
            k = w * (-0.18 if tool == "bloat" else 0.18)
            box[..., 0] += px * k / aspect
            box[..., 1] += py * k
        elif tool == "restore":
            box[..., :2] *= 1 - np.clip(w * 0.8, 0, 1)[..., None]
    return disp


def _start(base, aspect):
    """A stored base field (h, w, 2) as a working field of the wanted shape."""
    w, h = size_of(aspect)
    out = np.zeros((h, w, 4), np.float32)
    if base is not None:
        small = base.astype(np.float32)
        if small.shape[:2] != (h, w):
            small = cv2.resize(small, (w, h), interpolation=cv2.INTER_LINEAR)
        out[..., :2] = small
    return out


def field(strokes, base, aspect):
    """The field of a base with strokes on it (cached; do not change the result)."""
    a = round(aspect, 3)
    key = (a, id(strokes), id(base))
    hit = _fields.get(key)
    if hit and hit[0] is strokes and hit[1] is base:
        _fields.move_to_end(key)
        return hit[2]
    before = None
    for (other, _, _), (done, under, made) in reversed(_fields.items()):
        # Painting only adds strokes: carry on from a field that already has most of them.
        if (other == a and under is base and done and len(done) <= len(strokes)
                and (before is None or len(done) > len(before[0])) and strokes[:len(done)] == done):
            before = (done, made)
    if before:
        out = build_warp(strokes[len(before[0]):], aspect, base=before[1].copy())
    else:
        out = build_warp(strokes, aspect, base=_start(base, aspect))
    _fields[key] = (strokes, base, out)
    while len(_fields) > CACHE:
        _fields.popitem(last=False)
    return out


def bake(values):
    """A field in the small form a keyframe keeps."""
    return values[..., :2].astype(np.float16)


# -- between keyframes ------------------------------------------------------------
def related(a, b):
    """One key is the other with more strokes on it: the change happens in place."""
    if a.base is not b.base and (a.base is None or b.base is None or not np.array_equal(a.base, b.base)):
        return False
    n = min(len(a.v), len(b.v))
    return a.v[:n] == b.v[:n]


def blobs(values, aspect):
    """[(pixels, centre)] of the separate distorted areas."""
    hit = _blobs.get(id(values))
    if hit and hit[0] is values:
        return hit[1]
    strength = np.hypot(values[..., 0] * aspect, values[..., 1])
    inside = (strength > 1e-7).astype(np.uint8)
    count, labels = cv2.connectedComponents(inside)
    areas = [labels == i for i in range(1, count)]
    if len(areas) > MAX_BLOBS:
        areas = [inside > 0]
    out = []
    for area in areas:
        ys, xs = np.nonzero(area)
        weight = strength[ys, xs]
        out.append((area, np.array([np.average(xs, weights=weight), np.average(ys, weights=weight)])))
    _blobs[id(values)] = (values, out)
    while len(_blobs) > CACHE:
        _blobs.popitem(last=False)
    return out


def match(a, b):
    """Nearest areas become partners, one to one. The rest fade where they are."""
    order = sorted((np.linalg.norm(s[1] - t[1]), i, j) for i, s in enumerate(a) for j, t in enumerate(b))
    pairs, left, right = [], set(range(len(a))), set(range(len(b)))
    for _, i, j in order:
        if i in left and j in right:
            pairs.append((a[i], b[j]))
            left.remove(i)
            right.remove(j)
    return pairs + [(a[i], None) for i in sorted(left)] + [(None, b[j]) for j in sorted(right)]


def _nearest(areas, point):
    return min((c for _, c in areas), key=lambda c: np.linalg.norm(c - point), default=None)


def _ends(keys, i, aspect):
    a, b = keys[i], keys[i + 1]
    return field(a.v, a.base, aspect), field(b.v, b.base, aspect)


def _paths(keys, i, aspect):
    """(pairs of areas, the areas before and after, which bend a smooth path)."""
    fa, fb = _ends(keys, i, aspect)
    before = after = []
    if i > 0 and keys[i - 1].transition == "shift":
        before = blobs(field(keys[i - 1].v, keys[i - 1].base, aspect), aspect)
    if i + 2 < len(keys) and keys[i + 1].transition == "shift":
        after = blobs(field(keys[i + 2].v, keys[i + 2].base, aspect), aspect)
    return match(blobs(fa, aspect), blobs(fb, aspect)), before, after


def _speed(keys, n, aspect):
    """How fast the areas travel in segment n, or None if nothing travels there."""
    if not 0 <= n < len(keys) - 1 or keys[n].transition != "shift" or related(keys[n], keys[n + 1]):
        return None
    fa, fb = _ends(keys, n, aspect)
    moves = [np.linalg.norm(t[1] - s[1]) for s, t in match(blobs(fa, aspect), blobs(fb, aspect)) if s and t]
    return float(np.mean(moves)) / (keys[n + 1].t - keys[n].t) if moves else None


def progress(keys, i, fraction, aspect):
    kind = keys[i].easing
    if kind != "flow":
        return easing.ease(kind, fraction)
    own = _speed(keys, i, aspect)
    if not own or own < 1e-6:
        return easing.ease(kind, fraction)

    def slope(other):                   # keeps the travel speed continuous across keyframes
        return 1.0 if other is None else 2 * other / (own + other)

    return easing.ease(kind, fraction, slope(_speed(keys, i - 1, aspect)), slope(_speed(keys, i + 1, aspect)))


def _moved(values, area, offset):
    part = np.where(area[..., None], values, 0).astype(np.float32)
    if np.abs(offset).max() < 1e-3:
        return part
    h, w = area.shape
    return cv2.warpAffine(part, np.float32([[1, 0, offset[0]], [0, 1, offset[1]]]), (w, h),
                          flags=cv2.INTER_LINEAR)


def between(keys, i, fraction, aspect):
    """The field `fraction` of the way from keys[i] to keys[i + 1]."""
    a, b = keys[i], keys[i + 1]
    fa, fb = _ends(keys, i, aspect)
    u = progress(keys, i, fraction, aspect)
    if related(a, b):
        return (fa + (fb - fa) * u).astype(np.float32)
    pairs, before, after = _paths(keys, i, aspect)
    out = np.zeros_like(fa)
    for s, t in pairs:
        if s is None:
            out += _moved(fb, t[0], (0, 0)) * u
        elif t is None:
            out += _moved(fa, s[0], (0, 0)) * (1 - u)
        else:
            centre = position(_nearest(before, s[1]), s[1], t[1], _nearest(after, t[1]), u, a.path)
            out += _moved(fa, s[0], centre - s[1]) * (1 - u)
            out += _moved(fb, t[0], centre - t[1]) * u
    return out


def travel_lines(keys, aspect):
    """Lines (in 0..1 picture coordinates) the distorted areas travel along."""
    out = []
    size = np.array(size_of(aspect), float)
    for i, (a, b) in enumerate(zip(keys, keys[1:])):
        if a.transition != "shift" or related(a, b):
            continue
        pairs, before, after = _paths(keys, i, aspect)
        for s, t in pairs:
            if s and t and np.linalg.norm(t[1] - s[1]) > 2:
                p0, p3 = _nearest(before, s[1]), _nearest(after, t[1])
                out.append([tuple((position(p0, s[1], t[1], p3, u, a.path) + 0.5) / size)
                            for u in np.linspace(0, 1, 25)])
    return out


# -- what a property is worth at one moment -----------------------------------------
class Still:
    """Strokes on a base field."""

    def __init__(self, strokes, base):
        self.strokes, self.base = strokes, base

    def __bool__(self):
        return bool(self.strokes) or self.base is not None

    def field(self, aspect):
        return field(self.strokes, self.base, aspect)

    def token(self):
        return ("still", id(self.strokes), id(self.base)), (self.strokes, self.base)


class Between:
    """Part of the way from one keyframe to the next."""

    def __init__(self, keys, i, fraction):
        self.keys, self.i, self.fraction = keys, i, fraction

    def field(self, aspect):
        return between(self.keys, self.i, self.fraction, aspect)

    def token(self):
        """(cache key, objects that must stay alive for the key to mean the same)."""
        near = self.keys[max(0, self.i - 1):self.i + 3]
        held = [(k.v, k.base) for k in near]
        return (("between", round(self.fraction, 5), self.i - max(0, self.i - 1))
                + tuple((id(k.v), id(k.base), k.t, k.transition, k.easing, k.path) for k in near)), held
