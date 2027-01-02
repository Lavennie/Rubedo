"""Project data: the source picture, effect layers, masks and project files."""
import io
import json
import uuid
import os
import tempfile
import zipfile
from dataclasses import dataclass, asdict

import cv2
import numpy as np

from .curves import Track, PaintKey, Range, find_range
from .media import VideoSource, VIDEO_EXT
from .edit import sound
from .edit.compose import Composer, read_picture
from .edit.model import Timeline, Clip, AUDIO_EXT, walk, walk_dicts
from . import easing, formats, liquify, VERSION
from .morph import morph, travel, trajectories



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
        self.uid = uuid.uuid4().hex[:12]
        self.targets = []                      # uids of effects it is applied to; empty: the picture
        self.how = 0                           # with targets: see APPLY_HOW
        self.react_to = ""                     # "Follows sound" drives this property ("": strength)
        self.react_range = None                # [quiet, loud] of what it drives; None: the usual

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
        if param.type == "warp":
            return self.paint_at(param, t)
        if param.painted:
            return track.value
        if param.type == "color":
            return track.eval_color(track.local(self.local_time(t)))
        return param.clamp(track.eval(track.local(self.local_time(t))))

    # -- painted liquify: like the mask, it can have keyframes -------------------------
    def paint_at(self, param, t):
        """A plain list of strokes where possible, else liquify.Still or liquify.Between."""
        track = self.track(param)
        keys = track.keys
        if not keys:
            return _still(track.value, track.base)
        t = track.local(self.local_time(t))
        if t <= keys[0].t:
            return _still(keys[0].v, keys[0].base)
        for i, (a, b) in enumerate(zip(keys, keys[1:])):
            if t < b.t - 1e-6:
                if a.transition == "teleport" or t <= a.t + 1e-6:
                    return _still(a.v, a.base)
                return liquify.Between(keys, i, (t - a.t) / (b.t - a.t))
        return _still(keys[-1].v, keys[-1].base)

    def set_paint_key(self, param, key_time, now, tol, aspect):
        """The keyframe at key_time. A new one holds what is visible at `now`."""
        track = self.track(param)
        key = track.key_at(key_time, tol)
        if key:
            return key
        state = self.paint_at(param, now)
        if isinstance(state, liquify.Between):     # between two keys: keep the picture as it is
            strokes, base = [], liquify.bake(state.field(aspect))
        elif isinstance(state, liquify.Still):
            strokes, base = state.strokes, state.base
        else:
            strokes, base = state, None
        key = PaintKey(key_time, list(strokes), base)
        track.keys = sorted(track.keys + [key], key=lambda k: k.t)
        return key

    def add_stroke(self, param, stroke, key_time, now, tol, aspect, replace=0):
        """Paints: on the fixed strokes, or (animated) on the keyframe at the playhead.
        replace: how many of the last strokes this one takes the place of."""
        track = self.track(param)
        if track.keys:
            key = self.set_paint_key(param, key_time, now, tol, aspect)
            key.v = [*key.v[:len(key.v) - replace], stroke]
        else:
            track.value = [*track.value[:len(track.value) - replace], stroke]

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
                "uid": self.uid, "targets": list(self.targets), "how": self.how,
                "ranges": [asdict(r) for r in self.ranges],
                "tracks": {k: v.to_dict() for k, v in self.tracks.items()},
                "static_mask": self.mask is not None,
                "mask_keys": [{"t": k.t, "transition": k.transition, "easing": k.easing,
                               "path": k.path} for k in self.mask_keys],
                "mask_loops": [asdict(r) for r in self.mask_loops],
                **({"react_to": self.react_to} if self.react_to else {}),
                **({"react_range": list(self.react_range)} if self.react_range else {})}

    def masks(self):
        """Every image stored beside the settings: masks, then the base fields of liquify."""
        out = ([] if self.mask is None else [self.mask]) + [k.mask for k in self.mask_keys]
        for track in self.tracks.values():
            out += [x.base for x in (track, *track.keys) if getattr(x, "base", None) is not None]
        return out

    @classmethod
    def from_dict(cls, d, masks=()):
        layer = cls(d["effect_id"], d["name"], 1.0)
        layer.enabled = d["enabled"]
        layer.uid = d["uid"]
        layer.targets = list(d["targets"])
        layer.how = d["how"]
        layer.react_to = d.get("react_to", "")
        layer.react_range = list(d["react_range"]) if d.get("react_range") else None
        layer.ranges = [Range(**r) for r in d["ranges"]]
        layer.tracks = {k: Track.from_dict(v) for k, v in d["tracks"].items()}
        masks = list(masks)
        if d["static_mask"]:
            layer.mask = masks.pop(0)
        layer.mask_keys = [MaskKey(mask=masks.pop(0), **k) for k in d["mask_keys"]]
        for name, td in d["tracks"].items():
            track = layer.tracks[name]
            if td.get("base"):
                track.base = masks.pop(0)
            for key, kd in zip(track.keys, td["keys"]):
                if isinstance(key, PaintKey) and kd["base"]:
                    key.base = masks.pop(0)
        layer.mask_loops = [Range(**r) for r in d["mask_loops"]]
        return layer

    def copy(self):
        made = Layer.from_dict(json.loads(json.dumps(self.to_dict())), self.masks())
        made.uid = uuid.uuid4().hex[:12]
        return made


def _still(strokes, base):
    return strokes if base is None else liquify.Still(strokes, base)


APPLY_HOW = ["Change what it added", "Only inside its shape", "Everywhere except it"]


def reaches(layers, start, goal):
    """True when start is applied to goal, directly or through other effects."""
    by_uid = {l.uid: l for l in layers}
    todo, seen = list(start.targets), set()
    while todo:
        uid = todo.pop()
        if uid == goal.uid:
            return True
        if uid not in seen and uid in by_uid:
            seen.add(uid)
            todo += by_uid[uid].targets
    return False


def with_nested(layers, chosen):
    """The chosen layers and every layer that is applied only to one of them (their children)."""
    found = list(chosen)
    grew = True
    while grew:
        grew = False
        for layer in layers:
            if layer not in found and len(layer.targets) == 1 and any(f.uid == layer.targets[0] for f in found):
                found.append(layer)
                grew = True
    return [l for l in layers if l in found]


class Project:
    def __init__(self):
        self.source = None
        self.duration = 5.0
        self.fps = 30
        self.layers = []
        self.timeline = None       # set for every project made in the app

    # -- the editor timeline -----------------------------------------------------
    def set_timeline(self, timeline, transitions=None):
        self.timeline = timeline
        self.source = Composer(self, transitions)

    def sync_duration(self):
        """The video is as long as the timeline."""
        end = self.timeline.end
        self.set_duration(end if end > 0 else 5.0)

    @classmethod
    def new(cls, width, height, fps, background="#000000", transitions=None):
        p = cls()
        p.fps = fps
        p.set_timeline(Timeline(width, height, background), transitions)
        return p

    @classmethod
    def from_media(cls, path, transitions=None):
        """A project whose canvas is exactly the size of one picture or video."""
        clip, size = make_clip(path)
        if size is None:
            p = cls.new(1920, 1080, 30, transitions=transitions)
        else:
            fps = max(1, min(120, round(clip_fps(path)))) if clip.kind == "video" else 30
            p = cls.new(size[0], size[1], fps, transitions=transitions)
        p.timeline.place(clip, start=0.0)
        p.duration = clip.duration
        return p

    def sound(self, only=None):
        """The mixed audio of the timeline (int16 stereo), or None."""
        return sound.mix(self.timeline, self.duration, only) if self.timeline else None

    def song(self):
        """What lyrics are timed against: the music on audio tracks, else the videos' sound."""
        music = self.sound("audio")
        return music if music is not None else self.sound()

    def resize_canvas(self, width, height):
        self.timeline.width, self.timeline.height = width, height
        done = {}

        def fit(mask):
            if id(mask) not in done:
                done[id(mask)] = _fit(mask, (width, height))
            return done[id(mask)]

        for layer in self.layers:
            if layer.mask is not None:
                layer.mask = fit(layer.mask)
            layer.mask_keys = [MaskKey(k.t, fit(k.mask), k.transition, k.easing, k.path)
                               for k in layer.mask_keys]

    @property
    def size(self):
        return self.source.size

    def set_duration(self, value):
        old = self.duration
        for layer in self.layers:
            last = layer.ranges[-1] if layer.ranges else None
            if last and last.end >= old - 1e-6 and value > last.start:
                last.end = value          # ran to the end: keep doing so
        self.duration = value

    def snapshot(self):
        return (self.duration, self.fps,
                [(json.dumps(l.to_dict()), l.masks()) for l in self.layers],
                self.timeline.snapshot() if self.timeline else None)

    def restore(self, snap):
        self.duration, self.fps, layers, timeline = snap
        self.layers = [Layer.from_dict(json.loads(s), m) for s, m in layers]
        self.timeline = Timeline.from_snapshot(timeline) if timeline else None

    def clone(self):
        """An independent copy (its own video decoder) for background export."""
        p = Project()
        p.restore(self.snapshot())
        p.source = self.source.clone(p)
        return p

    def save(self, path):
        folder = os.path.dirname(os.path.abspath(path))
        # Only animated liquify needs the newer layout; without it older versions can open the file.
        animated = any(isinstance(k, PaintKey) or track.base is not None
                       for layer in self.layers for track in layer.tracks.values()
                       for k in (track.keys or [None]))
        data = {"format": formats.PROJECT if animated else 1, "app_version": VERSION,
                "duration": self.duration, "fps": self.fps, "layers": []}
        fd, tmp = tempfile.mkstemp(dir=folder, suffix=".tmp")
        os.close(fd)
        try:
            with zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED) as z:
                data["timeline"] = self._timeline_dict(z, folder)
                for i, layer in enumerate(self.layers):
                    d = layer.to_dict()
                    d["files"] = []
                    for n, mask in enumerate(layer.masks()):
                        image = mask.dtype == np.uint8
                        d["files"].append(f"mask{i}_{n}.png" if image else f"liquify{i}_{n}.npy")
                        z.writestr(d["files"][-1], _png(mask) if image else _npy(mask))
                    data["layers"].append(d)
                z.writestr("project.json", json.dumps(data, indent=1))
            os.replace(tmp, path)          # a failed save never damages the old file
        finally:
            if os.path.exists(tmp):
                os.remove(tmp)

    def _timeline_dict(self, z, folder):
        """Pictures are stored inside the project file; video and sound are linked."""
        d = self.timeline.to_dict()
        stored = {}
        for track, out in zip(self.timeline.tracks, d["tracks"]):
            for clip, cd in zip(walk(track.clips), walk_dicts(out["clips"])):
                if clip.image is not None:
                    name = stored.get(id(clip.image))
                    if name is None:
                        name = stored[id(clip.image)] = f"media/{len(stored)}.png"
                        code = cv2.COLOR_RGBA2BGRA if clip.image.shape[2] == 4 else cv2.COLOR_RGB2BGR
                        z.writestr(name, _png(cv2.cvtColor(clip.image, code)))
                    cd["embedded"] = name
                elif clip.path:
                    cd["path"] = _relative(clip.path, folder)
        return d

    @classmethod
    def load(cls, path, locate_video=None, transitions=None):
        p = cls()
        with zipfile.ZipFile(path) as z:
            data, newer = formats.upgrade("project", json.loads(z.read("project.json")))
            if newer:
                raise ValueError(f"This project was saved by a newer Rubedo (v{data.get('app_version', '?')}).\n"
                                 "Update Rubedo to open it.")

            def img(name, flags):
                return cv2.imdecode(np.frombuffer(z.read(name), np.uint8), flags)

            folder = os.path.dirname(os.path.abspath(path))
            found = {}

            def locate(stored, what):
                if stored not in found:
                    media = os.path.join(folder, stored)
                    if not os.path.isfile(media) and locate_video:
                        media = locate_video(media)
                    if not media or not os.path.isfile(media):
                        raise FileNotFoundError(f"{what} not found: {stored}")
                    found[stored] = os.path.normpath(media)
                return found[stored]

            p.duration, p.fps = data["duration"], data["fps"]
            images, pictures = [], {}
            for track in data["timeline"]["tracks"]:
                for clip in walk_dicts(track["clips"]):
                    name = clip.get("embedded")
                    if name:
                        if name not in pictures:
                            pictures[name] = _rgb(img(name, cv2.IMREAD_UNCHANGED))
                        images.append(pictures[name])
                    elif clip.get("path"):
                        clip["path"] = locate(clip["path"], "Media file")
            p.set_timeline(Timeline.from_dict(data["timeline"], images), transitions)
            for d in data["layers"]:
                masks = [np.load(io.BytesIO(z.read(n)), allow_pickle=False) if n.endswith(".npy")
                         else _fit(img(n, cv2.IMREAD_GRAYSCALE), p.source.size) for n in d["files"]]
                p.layers.append(Layer.from_dict(d, masks))
        return p


def make_clip(path):
    """(clip, (width, height) or None) for a media file."""
    path = os.path.abspath(str(path))
    name, ext = os.path.basename(path), os.path.splitext(path)[1].lower()
    if ext in AUDIO_EXT:
        samples = sound.decode(path)
        if not len(samples):
            raise ValueError("No sound could be read from this file.")
        length = len(samples) / sound.RATE
        return Clip("audio", duration=length, path=path, name=name, media_duration=length), None
    if ext in VIDEO_EXT:
        source = VideoSource(path)
        return Clip("video", duration=source.duration, path=path, name=name,
                    media_duration=source.duration), source.size
    picture = read_picture(path)
    return Clip("image", duration=5.0, name=name, image=picture), (picture.shape[1], picture.shape[0])


def clip_fps(path):
    return VideoSource(path).fps


def _relative(path, folder):
    try:
        return os.path.relpath(path, folder)
    except ValueError:                      # another drive
        return os.path.abspath(path)


def _rgb(image):
    """A stored PNG (BGR or BGRA) back to the channel order used in memory."""
    if image.ndim == 2:
        return cv2.cvtColor(image, cv2.COLOR_GRAY2RGB)
    return cv2.cvtColor(image, cv2.COLOR_BGRA2RGBA if image.shape[2] == 4 else cv2.COLOR_BGR2RGB)


def _fit(mask, size):
    """A relocated video may have another resolution."""
    if (mask.shape[1], mask.shape[0]) == size:
        return mask
    return cv2.resize(mask, size, interpolation=cv2.INTER_LINEAR)


def _png(array):
    ok, buf = cv2.imencode(".png", array)
    if not ok:
        raise IOError("Could not encode image")
    return buf.tobytes()


def _npy(array):
    out = io.BytesIO()
    np.save(out, array, allow_pickle=False)
    return out.getvalue()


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
