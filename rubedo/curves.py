"""Animatable values: keyframes with separate left/right curve types, and loop ranges."""
import bisect
from dataclasses import dataclass, asdict

EPS = 1e-4
MIN_LEN = 0.01


@dataclass
class Range:
    start: float
    end: float
    loop: bool = False
    period: float = 1.0
    pingpong: bool = False

    def contains(self, t):
        return self.start - 1e-6 <= t <= self.end + 1e-6

    def local(self, t):
        """Folds t back into the first period when looping."""
        if not self.loop or self.period <= 0 or not self.contains(t):
            return t
        d = max(0.0, t - self.start)
        n = int(d / self.period + 1e-6)
        r = max(0.0, d - n * self.period)
        if self.pingpong and n % 2:
            r = self.period - r
        return self.start + r


def find_range(ranges, t):
    """The range holding t; where two touch, the later one wins."""
    return next((r for r in reversed(ranges) if r.contains(t)), None)


def add_range(ranges, t, duration, length=None, **options):
    """Splits the range around t, else adds one in free space. Returns it, or None."""
    inside = find_range(ranges, t)
    if inside and t - inside.start >= MIN_LEN and inside.end - t >= MIN_LEN:
        new = Range(t, inside.end, inside.loop, inside.period, inside.pingpong)
        inside.end = t
        bisect.insort(ranges, new, key=lambda r: r.start)
        return new
    gaps, x = [], 0.0
    for r in ranges:
        if r.start - x >= MIN_LEN * 2:
            gaps.append((x, r.start))
        x = max(x, r.end)
    if duration - x >= MIN_LEN * 2:
        gaps.append((x, duration))
    if not gaps:
        return None
    lo, hi = next((g for g in gaps if g[1] > t), gaps[-1])
    start = max(lo, min(t, hi - MIN_LEN * 2))
    end = hi if length is None else min(hi, start + length)
    new = Range(start, end, **options)
    bisect.insort(ranges, new, key=lambda r: r.start)
    return new


def set_range(ranges, r, start=None, end=None):
    """Moves the edges of r without overlapping its neighbours."""
    i = next(n for n, other in enumerate(ranges) if other is r)
    lo = ranges[i - 1].end if i else 0.0
    hi = ranges[i + 1].start if i + 1 < len(ranges) else float("inf")
    if start is not None:
        r.start = max(lo, min(start, r.end - MIN_LEN))
    if end is not None:
        r.end = min(hi, max(end, r.start + MIN_LEN))


@dataclass
class Key:
    t: float
    v: float
    left: str = "smooth"
    right: str = "smooth"
    left_slope: float = 0.0     # value per second, used by "free"
    right_slope: float = 0.0


@dataclass(eq=False)
class PaintKey:
    """A keyframe of painted liquify: strokes, on top of a base field where one is needed."""
    t: float
    v: list                     # never edited in place
    base: object = None         # float16 (h, w, 2), made when a key is added between two others
    transition: str = "shift"   # how it gets to the next key: shift or teleport
    easing: str = "flow"
    path: str = "smooth"

    def to_dict(self):          # the base is stored as a file, like a mask
        return {"t": self.t, "v": self.v, "base": self.base is not None,
                "transition": self.transition, "easing": self.easing, "path": self.path}


def key_from_dict(d):
    if "transition" in d:
        return PaintKey(d["t"], d["v"], None, d["transition"], d["easing"], d["path"])
    if "mode" in d:   # projects saved by the first version
        return Key(d["t"], d["v"], d["mode"], d["mode"], d["slope"], d["slope"])
    return Key(**d)


class Track:
    def __init__(self, value=0.0, keys=None, loops=None):
        self.value = value
        self.keys = sorted(keys or [], key=lambda k: k.t)
        self.loops = loops or []
        self.base = None          # painted liquify only: the field under the strokes

    @property
    def animated(self):
        return bool(self.keys)

    def local(self, t):
        r = find_range(self.loops, t)
        return r.local(t) if r else t

    def key_at(self, t, tol=EPS):
        best = min(self.keys, key=lambda k: abs(k.t - t), default=None)
        return best if best and abs(best.t - t) <= tol else None

    def set_key(self, t, v, mode=None, tol=EPS):
        k = self.key_at(t, tol)
        if k:
            k.v = v
            if mode:
                k.left = k.right = mode
            return k
        k = Key(t, v, mode or "smooth", mode or "smooth")
        bisect.insort(self.keys, k, key=lambda x: x.t)
        return k

    def remove(self, key):
        self.keys = [k for k in self.keys if k is not key]
        if not self.keys:
            self.value = key.v  # keep what the user was seeing
            self.base = getattr(key, "base", None)

    def slope(self, i, side):
        keys = self.keys
        k = keys[i]
        mode = getattr(k, side)
        if mode == "free":
            return getattr(k, side + "_slope")
        j = i - 1 if side == "left" else i + 1
        if mode == "linear" and 0 <= j < len(keys):
            return (keys[j].v - k.v) / (keys[j].t - k.t)
        if mode != "smooth" or i == 0 or i == len(keys) - 1:
            return 0.0
        a, b = keys[i - 1], keys[i + 1]
        if (k.v - a.v) * (b.v - k.v) <= 0:   # peak or plateau: no overshoot
            return 0.0
        return (b.v - a.v) / (b.t - a.t)

    def eval(self, t):
        """Value of the curve at curve time t (loops are applied by local())."""
        keys = self.keys
        if not keys:
            return self.value
        if t <= keys[0].t:
            return keys[0].v
        if t >= keys[-1].t:
            return keys[-1].v
        i = bisect.bisect_right(keys, t, key=lambda k: k.t) - 1
        a, b = keys[i], keys[i + 1]
        if a.right == "hold" or b.left == "hold":
            return a.v
        h = b.t - a.t
        u = (t - a.t) / h
        m0, m1 = self.slope(i, "right"), self.slope(i + 1, "left")
        u2, u3 = u * u, u * u * u
        return ((2 * u3 - 3 * u2 + 1) * a.v + (u3 - 2 * u2 + u) * h * m0
                + (-2 * u3 + 3 * u2) * b.v + (u3 - u2) * h * m1)

    def eval_color(self, t):
        """Like eval, for 0xRRGGBB values: each channel is blended on its own."""
        keys = self.keys
        if not keys:
            return int(self.value)
        if t <= keys[0].t:
            return int(keys[0].v)
        if t >= keys[-1].t:
            return int(keys[-1].v)
        i = bisect.bisect_right(keys, t, key=lambda k: k.t) - 1
        a, b = keys[i], keys[i + 1]
        if a.right == "hold" or b.left == "hold":
            return int(a.v)
        u = (t - a.t) / (b.t - a.t)
        if a.right != "linear" or b.left != "linear":
            u = u * u * (3 - 2 * u)
        x, y = int(a.v), int(b.v)
        return sum(int(round(((x >> s) & 255) * (1 - u) + ((y >> s) & 255) * u)) << s
                   for s in (16, 8, 0))

    def to_dict(self):
        d = {"value": self.value,
             "keys": [k.to_dict() if isinstance(k, PaintKey) else asdict(k) for k in self.keys],
             "loops": [asdict(r) for r in self.loops]}
        if self.base is not None:
            d["base"] = True
        return d

    @classmethod
    def from_dict(cls, d):
        return cls(d["value"], [key_from_dict(k) for k in d["keys"]],
                   [Range(**r) for r in d.get("loops", [])])
