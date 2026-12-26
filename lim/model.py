"""Project data: the source picture, effect layers, masks and project files."""
import json
import os
import tempfile
import zipfile
from dataclasses import dataclass, asdict

import cv2
import numpy as np

from .curves import Track, Range, find_range
from .media import ImageSource, VideoSource
from . import easing
from .morph import morph, travel, trajectories

TRANSITIONS = ("shift", "teleport")


@dataclass(eq=False)
class MaskKey:
    t: float
    mask: np.ndarray            # uint8 HxW, never edited in place
    transition: str = "shift"   # how it gets to the next key: shift or teleport
    easing: str = "flow"
    path: str = "smooth"


class Layer:
    """One effect applied to the picture."""

    def __init__(self, effect_id, name, duration):
        self.effect_id = effect_id
        self.name = name
        self.enabled = True
        self.ranges = [Range(0.0, duration)]   # when the effect is on
        self.tracks = {}
        self.mask = None                       # uint8, None = everywhere
        self.mask_keys = []                    # animated mask, overrides self.mask
        self.mask_loops = []

    def track(self, param):
        if param.id not in self.tracks:
            self.tracks[param.id] = Track(param.default)
        return self.tracks[param.id]

    def active_range(self, t):
        return find_range(self.ranges, t)

    def local_time(self, t):
        r = self.active_range(t)
        return r.local(t) if r else t

    def value(self, param, t):
        track = self.track(param)
        return param.clamp(track.eval(track.local(self.local_time(t))))

    def mask_time(self, t):
        t = self.local_time(t)
        r = find_range(self.mask_loops, t)
        return r.local(t) if r else t

    def mask_at(self, t):
        keys = self.mask_keys
        if not keys:
            return self.mask
        t = self.mask_time(t)
        if t <= keys[0].t:
            return keys[0].mask
        for i, (a, b) in enumerate(zip(keys, keys[1:])):
            if t < b.t - 1e-6:
                if a.transition == "teleport":
                    return a.mask
                u = easing.ease(a.easing, (t - a.t) / (b.t - a.t), *self._end_speeds(i))
                return morph(a.mask, b.mask, u, a.path, *self._neighbours(i))
        return keys[-1].mask

    def _neighbours(self, i):
        """The shapes before and after segment i, which bend a smooth path."""
        keys = self.mask_keys
        before = keys[i - 1].mask if i > 0 and keys[i - 1].transition == "shift" else None
        after = keys[i + 2].mask if i + 2 < len(keys) and keys[i + 1].transition == "shift" else None
        return before, after

    def _end_speeds(self, i):
        """For "flow": slopes that keep the travel speed continuous across keyframes."""
        keys = self.mask_keys

        def speed(n):
            if not 0 <= n < len(keys) - 1 or keys[n].transition != "shift":
                return None
            return travel(keys[n].mask, keys[n + 1].mask) / (keys[n + 1].t - keys[n].t)

        own = speed(i)
        if not own or own < 1e-6:
            return 1.0, 1.0

        def slope(other):
            if other is None:
                return 1.0
            return 2 * other / (own + other)      # harmonic mean of the two speeds / own

        return slope(speed(i - 1)), slope(speed(i + 1))

    def mask_paths(self):
        """Lines (in 0..1 picture coordinates) the mask blobs travel along."""
        out = []
        for i, (a, b) in enumerate(zip(self.mask_keys, self.mask_keys[1:])):
            if a.transition == "shift":
                out += trajectories(a.mask, b.mask, a.path, *self._neighbours(i))
        return out

    def mask_key_at(self, t, tol):
        return next((k for k in self.mask_keys if abs(k.t - t) <= tol), None)

    def set_mask_key(self, t, mask, tol=1e-4):
        k = self.mask_key_at(t, tol)
        if k:
            k.mask = mask
        else:
            k = MaskKey(t, mask)
            self.mask_keys = sorted(self.mask_keys + [k], key=lambda x: x.t)
        return k

    def remove_mask_key(self, key):
        self.mask_keys = [k for k in self.mask_keys if k is not key]
        if not self.mask_keys:
            self.mask = key.mask

    # -- serialising: settings as a dict, masks as a list in a fixed order --
    def to_dict(self):
        return {"effect_id": self.effect_id, "name": self.name, "enabled": self.enabled,
                "ranges": [asdict(r) for r in self.ranges],
                "tracks": {k: v.to_dict() for k, v in self.tracks.items()},
                "static_mask": self.mask is not None,
                "mask_keys": [{"t": k.t, "transition": k.transition, "easing": k.easing,
                               "path": k.path} for k in self.mask_keys],
                "mask_loops": [asdict(r) for r in self.mask_loops]}

    def masks(self):
        return ([] if self.mask is None else [self.mask]) + [k.mask for k in self.mask_keys]

    @classmethod
    def from_dict(cls, d, masks=()):
        layer = cls(d["effect_id"], d["name"], 1.0)
        layer.enabled = d["enabled"]
        layer.ranges = [Range(**r) for r in d["ranges"]]
        layer.tracks = {k: Track.from_dict(v) for k, v in d["tracks"].items()}
        masks = list(masks)
        if d["static_mask"]:
            layer.mask = masks.pop(0)
        layer.mask_keys = [MaskKey(mask=m, **k) for k, m in zip(d["mask_keys"], masks)]
        layer.mask_loops = [Range(**r) for r in d["mask_loops"]]
        return layer

    def copy(self):
        return Layer.from_dict(json.loads(json.dumps(self.to_dict())), self.masks())


class Project:
    def __init__(self):
        self.source = None
        self.duration = 5.0
        self.fps = 30
        self.layers = []

    @property
    def size(self):
        return self.source.size

    def set_duration(self, value):
        old = self.duration
        for layer in self.layers:
            last = layer.ranges[-1] if layer.ranges else None
            if last and abs(last.end - old) < 1e-6 and value > last.start:
                last.end = value          # ran to the end: keep doing so
        self.duration = value

    def snapshot(self):
        return (self.duration, self.fps,
                [(json.dumps(l.to_dict()), l.masks()) for l in self.layers])

    def restore(self, snap):
        self.duration, self.fps, layers = snap
        self.layers = [Layer.from_dict(json.loads(s), m) for s, m in layers]

    def clone(self):
        """An independent copy (its own video decoder) for background export."""
        p = Project()
        p.source = self.source.clone()
        p.restore(self.snapshot())
        return p

    def save(self, path):
        folder = os.path.dirname(os.path.abspath(path))
        data = {"version": 2, "duration": self.duration, "fps": self.fps, "layers": []}
        fd, tmp = tempfile.mkstemp(dir=folder, suffix=".tmp")
        os.close(fd)
        try:
            with zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED) as z:
                if self.source.path:       # videos are linked, not copied
                    try:
                        data["video"] = os.path.relpath(self.source.path, folder)
                    except ValueError:     # another drive
                        data["video"] = os.path.abspath(self.source.path)
                else:
                    z.writestr("image.png", _png(cv2.cvtColor(self.source.image, cv2.COLOR_RGB2BGR)))
                for i, layer in enumerate(self.layers):
                    d = layer.to_dict()
                    d["files"] = [f"mask{i}_{n}.png" for n in range(len(layer.masks()))]
                    for name, mask in zip(d["files"], layer.masks()):
                        z.writestr(name, _png(mask))
                    data["layers"].append(d)
                z.writestr("project.json", json.dumps(data, indent=1))
            os.replace(tmp, path)          # a failed save never damages the old file
        finally:
            if os.path.exists(tmp):
                os.remove(tmp)

    @classmethod
    def load(cls, path, locate_video=None):
        p = cls()
        with zipfile.ZipFile(path) as z:
            data = json.loads(z.read("project.json"))

            def img(name, flags):
                return cv2.imdecode(np.frombuffer(z.read(name), np.uint8), flags)

            if "video" in data:
                video = os.path.join(os.path.dirname(os.path.abspath(path)), data["video"])
                if not os.path.isfile(video) and locate_video:
                    video = locate_video(video)
                if not video or not os.path.isfile(video):
                    raise FileNotFoundError(f"Video not found: {data['video']}")
                p.source = VideoSource(os.path.normpath(video))
            else:
                p.source = ImageSource(cv2.cvtColor(img("image.png", cv2.IMREAD_COLOR),
                                                    cv2.COLOR_BGR2RGB))
            p.duration, p.fps = data["duration"], data["fps"]
            for d in data["layers"]:
                if data["version"] == 1:
                    p.layers.append(_from_version1(d, img))
                else:
                    masks = [_fit(img(n, cv2.IMREAD_GRAYSCALE), p.source.size) for n in d["files"]]
                    p.layers.append(Layer.from_dict(d, masks))
        return p


def _fit(mask, size):
    """A relocated video may have another resolution."""
    if (mask.shape[1], mask.shape[0]) == size:
        return mask
    return cv2.resize(mask, size, interpolation=cv2.INTER_LINEAR)


def _from_version1(d, img):
    layer = Layer(d["effect_id"], d["name"], d["end"])
    layer.enabled = d["enabled"]
    layer.ranges = [Range(d["start"], d["end"], d["loop"], d["period"], d["pingpong"])]
    layer.tracks = {k: Track.from_dict(v) for k, v in d["tracks"].items()}
    if "mask" in d:
        layer.mask = (img(d["mask"], cv2.IMREAD_UNCHANGED) // 257).astype(np.uint8)
    return layer


def _png(array):
    ok, buf = cv2.imencode(".png", array)
    if not ok:
        raise IOError("Could not encode image")
    return buf.tobytes()


def stamp_stroke(stroke, p0, p1, radius, softness):
    """Draw a round soft brush along p0->p1 into `stroke` (float, keeps the maximum)."""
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
