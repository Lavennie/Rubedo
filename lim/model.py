"""Project data: the source picture, effect layers, masks and project files."""
import json
import uuid
import os
import tempfile
import zipfile
from dataclasses import dataclass, asdict

import cv2
import numpy as np

from .curves import Track, Range, find_range
from .media import ImageSource, VideoSource, VIDEO_EXT
from .edit import sound
from .edit.compose import Composer, read_picture
from .edit.model import Timeline, Clip, AUDIO_EXT, walk, walk_dicts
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
        self.uid = uuid.uuid4().hex[:12]
        self.targets = []                      # uids of effects it is applied to; empty: the picture
        self.how = 0                           # with targets: see APPLY_HOW
        self.hidden = False                    # not drawn itself, only its shape limits those on it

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
        if param.painted:
            return track.value
        if param.type == "color":
            return track.eval_color(track.local(self.local_time(t)))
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
                "uid": self.uid, "targets": list(self.targets), "how": self.how, "hidden": self.hidden,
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
        layer.uid = d.get("uid") or layer.uid
        layer.targets = list(d.get("targets", []))
        layer.how = d.get("how", 0)
        layer.hidden = d.get("hidden", False)
        layer.ranges = [Range(**r) for r in d["ranges"]]
        layer.tracks = {k: Track.from_dict(v) for k, v in d["tracks"].items()}
        masks = list(masks)
        if d["static_mask"]:
            layer.mask = masks.pop(0)
        layer.mask_keys = [MaskKey(mask=m, **k) for k, m in zip(d["mask_keys"], masks)]
        layer.mask_loops = [Range(**r) for r in d["mask_loops"]]
        if layer.effect_id == "mirror":
            _upgrade_mirror(layer)
        return layer

    def copy(self):
        made = Layer.from_dict(json.loads(json.dumps(self.to_dict())), self.masks())
        made.uid = uuid.uuid4().hex[:12]
        return made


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


def _upgrade_mirror(layer):
    """Projects made before the mirror had its own line: Top and Bottom become a level line."""
    side = layer.tracks.get("side")
    if side is None or "x1" in layer.tracks:
        return
    values = [k.v for k in side.keys] or [side.value]
    if max(values) < 2:
        return
    for pid, value in (("x1", 0.05), ("y1", 0.5), ("x2", 0.95), ("y2", 0.5)):
        layer.tracks[pid] = Track(value)
    for key in side.keys:
        key.v = 1 if key.v == 2 else 0
    side.value = 1 if side.value == 2 else 0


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
        p.source = self.source.clone(p) if self.timeline else self.source.clone()
        return p

    def save(self, path):
        folder = os.path.dirname(os.path.abspath(path))
        data = {"version": 3 if self.timeline else 2,
                "duration": self.duration, "fps": self.fps, "layers": []}
        fd, tmp = tempfile.mkstemp(dir=folder, suffix=".tmp")
        os.close(fd)
        try:
            with zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED) as z:
                if self.timeline:
                    data["timeline"] = self._timeline_dict(z, folder)
                elif self.source.path:     # videos are linked, not copied
                    data["video"] = _relative(self.source.path, folder)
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
            data = json.loads(z.read("project.json"))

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
            if "timeline" in data:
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
            else:                           # projects from before the video editor
                if "video" in data:
                    video = locate(data["video"], "Video")
                    source = VideoSource(video)
                    size = source.size
                    clip = Clip("video", path=video, name=os.path.basename(video),
                                media_duration=source.duration)
                else:
                    picture = _rgb(img("image.png", cv2.IMREAD_UNCHANGED))
                    size = (picture.shape[1], picture.shape[0])
                    clip = Clip("image", name="Picture", image=picture)
                clip.duration = p.duration
                p.set_timeline(Timeline(*size), transitions)
                p.timeline.place(clip, start=0.0)
            for d in data["layers"]:
                if data["version"] == 1:
                    p.layers.append(_from_version1(d, img))
                else:
                    masks = [_fit(img(n, cv2.IMREAD_GRAYSCALE), p.source.size) for n in d["files"]]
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
