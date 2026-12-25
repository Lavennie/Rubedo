"""Animatable values: a static value, or keyframes joined by curves."""
import bisect
from dataclasses import dataclass, asdict

MODES = ("smooth", "linear", "hold", "free")
EPS = 1e-4


@dataclass
class Key:
    t: float
    v: float
    mode: str = "smooth"   # shape of the curve around this key
    slope: float = 0.0     # value per second, used by "free"


class Track:
    def __init__(self, value=0.0, keys=None):
        self.value = value
        self.keys = sorted(keys or [], key=lambda k: k.t)

    @property
    def animated(self):
        return bool(self.keys)

    def key_at(self, t, tol=EPS):
        best = min(self.keys, key=lambda k: abs(k.t - t), default=None)
        return best if best and abs(best.t - t) <= tol else None

    def set_key(self, t, v, mode=None, tol=EPS):
        k = self.key_at(t, tol)
        if k:
            k.v = v
            if mode:
                k.mode = mode
            return k
        k = Key(t, v, mode or "smooth")
        bisect.insort(self.keys, k, key=lambda x: x.t)
        return k

    def remove(self, key):
        self.keys.remove(key)
        if not self.keys:
            self.value = key.v  # keep what the user was seeing

    def move(self, key, t, v=None):
        """Move a key without letting it cross or merge with a neighbour."""
        i = self.keys.index(key)
        lo = self.keys[i - 1].t + 0.001 if i > 0 else 0.0
        hi = self.keys[i + 1].t - 0.001 if i + 1 < len(self.keys) else float("inf")
        key.t = max(lo, min(hi, t))
        if v is not None:
            key.v = v

    def slope(self, i):
        keys = self.keys
        k = keys[i]
        if k.mode == "free":
            return k.slope
        if i == 0 or i == len(keys) - 1:
            return 0.0
        a, b = keys[i - 1], keys[i + 1]
        if (k.v - a.v) * (b.v - k.v) <= 0:   # peak or plateau: no overshoot
            return 0.0
        return (b.v - a.v) / (b.t - a.t)

    def eval(self, t):
        keys = self.keys
        if not keys:
            return self.value
        if t <= keys[0].t:
            return keys[0].v
        if t >= keys[-1].t:
            return keys[-1].v
        i = bisect.bisect_right(keys, t, key=lambda k: k.t) - 1
        a, b = keys[i], keys[i + 1]
        if a.mode == "hold":
            return a.v
        h = b.t - a.t
        u = (t - a.t) / h
        line = (b.v - a.v) / h
        m0 = line if a.mode == "linear" else self.slope(i)
        m1 = line if b.mode in ("linear", "hold") else self.slope(i + 1)
        u2, u3 = u * u, u * u * u
        return ((2 * u3 - 3 * u2 + 1) * a.v + (u3 - 2 * u2 + u) * h * m0
                + (-2 * u3 + 3 * u2) * b.v + (u3 - u2) * h * m1)

    def to_dict(self):
        return {"value": self.value, "keys": [asdict(k) for k in self.keys]}

    @classmethod
    def from_dict(cls, d):
        return cls(d["value"], [Key(**k) for k in d["keys"]])
