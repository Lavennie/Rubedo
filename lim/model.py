"""Project data: the image, its effect layers, and project files."""
import json
import os
import tempfile
import zipfile

import cv2
import numpy as np

from .curves import Track


class Layer:
    """One effect applied to the image. Mask arrays are replaced, never edited in place."""

    def __init__(self, effect_id, name, duration):
        self.effect_id = effect_id
        self.name = name
        self.enabled = True
        self.tracks = {}
        self.mask = None          # None = whole image, else float32 HxW in 0..1
        self.start = 0.0
        self.end = duration
        self.loop = False
        self.period = 1.0
        self.pingpong = False

    def track(self, param):
        if param.id not in self.tracks:
            self.tracks[param.id] = Track(param.default)
        return self.tracks[param.id]

    def local_time(self, t):
        """Time used to read the curves, after looping."""
        if not self.loop or self.period <= 0 or t < self.start:
            return t
        d = t - self.start
        n = int(d / self.period + 1e-6)
        r = max(0.0, d - n * self.period)
        if self.pingpong and n % 2:
            r = self.period - r
        return self.start + r

    def value(self, param, t):
        return param.clamp(self.track(param).eval(self.local_time(t)))

    def to_dict(self):
        d = {k: getattr(self, k) for k in
             ("effect_id", "name", "enabled", "start", "end", "loop", "period", "pingpong")}
        d["tracks"] = {k: v.to_dict() for k, v in self.tracks.items()}
        return d

    @classmethod
    def from_dict(cls, d, mask=None):
        layer = cls(d["effect_id"], d["name"], d["end"])
        for k in ("enabled", "start", "end", "loop", "period", "pingpong"):
            setattr(layer, k, d[k])
        layer.tracks = {k: Track.from_dict(v) for k, v in d["tracks"].items()}
        layer.mask = mask
        return layer


class Project:
    def __init__(self):
        self.image = None         # uint8 RGB
        self.duration = 5.0
        self.fps = 30
        self.layers = []

    def snapshot(self):
        layers = [(json.dumps(l.to_dict()), l.mask) for l in self.layers]
        return (self.duration, self.fps, layers)

    def restore(self, snap):
        self.duration, self.fps, layers = snap
        self.layers = [Layer.from_dict(json.loads(s), m) for s, m in layers]

    def save(self, path):
        data = {"version": 1, "duration": self.duration, "fps": self.fps, "layers": []}
        fd, tmp = tempfile.mkstemp(dir=os.path.dirname(os.path.abspath(path)), suffix=".tmp")
        os.close(fd)
        try:
            with zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED) as z:
                z.writestr("image.png", _png(cv2.cvtColor(self.image, cv2.COLOR_RGB2BGR)))
                for i, layer in enumerate(self.layers):
                    d = layer.to_dict()
                    if layer.mask is not None:
                        d["mask"] = f"mask{i}.png"
                        z.writestr(d["mask"], _png((layer.mask * 65535).round().astype(np.uint16)))
                    data["layers"].append(d)
                z.writestr("project.json", json.dumps(data, indent=1))
            os.replace(tmp, path)  # a failed save never damages the old file
        finally:
            if os.path.exists(tmp):
                os.remove(tmp)

    @classmethod
    def load(cls, path):
        p = cls()
        with zipfile.ZipFile(path) as z:
            data = json.loads(z.read("project.json"))
            def img(name, flags):
                return cv2.imdecode(np.frombuffer(z.read(name), np.uint8), flags)
            p.image = cv2.cvtColor(img("image.png", cv2.IMREAD_COLOR), cv2.COLOR_BGR2RGB)
            p.duration, p.fps = data["duration"], data["fps"]
            for d in data["layers"]:
                mask = None
                if "mask" in d:
                    mask = img(d["mask"], cv2.IMREAD_UNCHANGED).astype(np.float32) / 65535
                p.layers.append(Layer.from_dict(d, mask))
        return p


def _png(array):
    ok, buf = cv2.imencode(".png", array)
    if not ok:
        raise IOError("Could not encode image")
    return buf.tobytes()


def stamp_stroke(stroke, p0, p1, radius, softness):
    """Draw a round soft brush along p0->p1 into `stroke` (keeps the maximum)."""
    h, w = stroke.shape
    (x0, y0), (x1, y1) = p0, p1
    xa, xb = max(0, int(min(x0, x1) - radius - 1)), min(w, int(max(x0, x1) + radius + 2))
    ya, yb = max(0, int(min(y0, y1) - radius - 1)), min(h, int(max(y0, y1) + radius + 2))
    if xa >= xb or ya >= yb:
        return
    ys, xs = np.mgrid[ya:yb, xa:xb].astype(np.float32)
    dx, dy = x1 - x0, y1 - y0
    length2 = dx * dx + dy * dy
    u = np.clip(((xs - x0) * dx + (ys - y0) * dy) / length2, 0, 1) if length2 else 0
    dist = np.hypot(xs - x0 - u * dx, ys - y0 - u * dy)
    soft = max(softness * radius, 1.0)
    a = np.clip((radius - dist) / soft, 0, 1)
    a = a * a * (3 - 2 * a)
    np.maximum(stroke[ya:yb, xa:xb], a, out=stroke[ya:yb, xa:xb])
