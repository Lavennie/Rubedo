"""The video editing timeline: canvas, tracks and clips."""
import json
import uuid
from dataclasses import dataclass, field

import numpy as np

from ..curves import Track, Range, MIN_LEN
from ..plugins import Param

AUDIO_EXT = (".mp3", ".wav", ".ogg", ".m4a", ".flac", ".aac", ".opus", ".wma")

TEMPLATES = (
    {"name": "YouTube HD video", "width": 1920, "height": 1080, "fps": 30},
    {"name": "YouTube HD video 60 fps", "width": 1920, "height": 1080, "fps": 60},
    {"name": "YouTube 4K video", "width": 3840, "height": 2160, "fps": 30},
    {"name": "YouTube HD shorts", "width": 1080, "height": 1920, "fps": 30},
    {"name": "TikTok / Reels", "width": 1080, "height": 1920, "fps": 30},
    {"name": "Square post", "width": 1080, "height": 1080, "fps": 30},
    {"name": "Portrait post 4:5", "width": 1080, "height": 1350, "fps": 30},
    {"name": "Cinema 21:9", "width": 2560, "height": 1080, "fps": 24},
    {"name": "HD 720p", "width": 1280, "height": 720, "fps": 30},
)


def _p(pid, label, default, lo, hi, step=1.0):
    return Param(pid, label, "float", default, lo, hi, step)


PROPS = {p.id: p for p in (
    _p("x", "Position X (%)", 0, -150, 150, 0.5),
    _p("y", "Position Y (%)", 0, -150, 150, 0.5),
    _p("scale", "Size (%)", 100, 0, 500),
    _p("rotation", "Rotation (°)", 0, -360, 360),
    _p("opacity", "Opacity (%)", 100, 0, 100),
    _p("volume", "Volume (%)", 100, 0, 200),
    _p("speed", "Speed (%)", 100, 10, 400),
)}
KIND_PROPS = {
    "video": ("x", "y", "scale", "rotation", "opacity", "volume", "speed"),
    "image": ("x", "y", "scale", "rotation", "opacity"),
    "text": ("x", "y", "scale", "rotation", "opacity"),
    "audio": ("volume", "speed"),
}
TEXT_STYLE = {"font": "", "size": 8.0, "color": "#ffffff", "outline_color": "#000000",
              "outline": 8.0, "bold": True, "italic": False, "box": False, "box_color": "#99000000"}
FITS = ("fit", "fill", "stretch", "original")
SINGER_COLORS = ("#ffffff", "#ffd84a", "#7fe8ff", "#ff9ad5", "#a6ff7a", "#c9a8ff")
SINGER_HEIGHTS = (38.0, 27.0, 16.0, -38.0, -27.0, 5.0)     # % below the middle of the picture


def new_id():
    return uuid.uuid4().hex[:12]


@dataclass(eq=False)
class Clip:
    kind: str                          # video, image, audio, text
    start: float = 0.0
    duration: float = 4.0
    path: str = ""
    name: str = ""
    src_in: float = 0.0                # seconds into the media where the clip begins
    media_duration: float = 0.0        # 0 = endless (images, text)
    lane: int = 0                      # singer, on a lyrics track
    text: str = ""
    style: dict = field(default_factory=dict)
    fit: str = "fit"
    fade_in: float = 0.0
    fade_out: float = 0.0
    transition: str = ""               # how this clip comes in
    transition_len: float = 0.8
    transition_params: dict = field(default_factory=dict)
    tracks: dict = field(default_factory=dict)
    uid: str = field(default_factory=new_id)
    image: np.ndarray = None           # embedded picture (RGB or RGBA), never edited in place

    @property
    def end(self):
        return self.start + self.duration

    def track(self, param):
        if param.id not in self.tracks:
            self.tracks[param.id] = Track(param.default)
        return self.tracks[param.id]

    def value(self, pid, local):
        param, track = PROPS[pid], self.tracks.get(pid)
        if track is None:
            return param.default
        return param.clamp(track.eval(track.local(local)))

    def source_time(self, local):
        """Where in the media the clip is, `local` seconds after its start (speed included)."""
        track = self.tracks.get("speed")
        if track is None or not track.animated:
            return self.src_in + local * (track.value if track else 100.0) / 100
        inside = min(local, self.duration)
        steps = max(1, int(inside * 60) + 1)
        dx = inside / steps
        total = sum(self.value("speed", (i + 0.5) * dx) for i in range(steps)) * dx
        total += max(0.0, local - inside) * self.value("speed", self.duration)
        return self.src_in + total / 100

    def fade(self, local):
        f = 1.0
        if self.fade_in > 0:
            f *= min(1.0, max(0.0, local / self.fade_in))
        if self.fade_out > 0:
            f *= min(1.0, max(0.0, (self.duration - local) / self.fade_out))
        return f

    def to_dict(self):
        d = {k: v for k, v in self.__dict__.items() if k not in ("image", "tracks")}
        d["tracks"] = {k: v.to_dict() for k, v in self.tracks.items()}
        return json.loads(json.dumps(d))

    @classmethod
    def from_dict(cls, d, image=None):
        known = {k: v for k, v in d.items() if k in cls.__dataclass_fields__ and k not in ("tracks", "image")}
        clip = cls(**known)
        clip.tracks = {k: Track.from_dict(v) for k, v in d.get("tracks", {}).items()}
        clip.image = image
        return clip

    def copy(self):
        c = Clip.from_dict(self.to_dict(), self.image)
        c.uid = new_id()
        return c


@dataclass(eq=False)
class TimelineTrack:
    kind: str                          # video, audio, lyrics
    name: str = ""
    muted: bool = False
    hidden: bool = False
    clips: list = field(default_factory=list)
    singers: list = field(default_factory=list)     # lyrics: [{name, color, y}]
    style: dict = field(default_factory=dict)       # lyrics: shared text style

    def accepts(self, kind):
        return kind in {"video": ("video", "image", "text"), "audio": ("audio",),
                        "lyrics": ("text",)}[self.kind]

    def lanes(self):
        return max(1, len(self.singers)) if self.kind == "lyrics" else 1

    def in_lane(self, lane):
        return sorted((c for c in self.clips if c.lane == lane), key=lambda c: c.start)

    def add_singer(self, name=""):
        i = len(self.singers)
        self.singers.append({"name": name or f"Singer {i + 1}",
                             "color": SINGER_COLORS[i % len(SINGER_COLORS)],
                             "y": SINGER_HEIGHTS[i % len(SINGER_HEIGHTS)]})
        return i

    def remove_singer(self, lane):
        if len(self.singers) <= 1:
            return
        del self.singers[lane]
        self.clips = [c for c in self.clips if c.lane != lane]
        for c in self.clips:
            if c.lane > lane:
                c.lane -= 1

    def sort(self):
        self.clips.sort(key=lambda c: (c.start, c.lane))

    def previous(self, clip, gap):
        """The clip that ends where `clip` starts (same lane), for transitions."""
        for c in self.clips:
            if c is not clip and c.lane == clip.lane and abs(c.end - clip.start) <= gap:
                return c
        return None

    def free_start(self, clip, lane, wanted, ignore=()):
        """The place closest to `wanted` where the clip does not overlap anything."""
        others = [c for c in self.clips if c.lane == lane and c is not clip and c not in ignore]
        spots = [max(0.0, wanted), 0.0]
        for c in others:
            spots += [c.end, c.start - clip.duration]

        def free(s):
            return s >= -1e-9 and all(s + clip.duration <= c.start + 1e-6 or s >= c.end - 1e-6
                                      for c in others)
        return max(0.0, min((s for s in spots if free(s)), key=lambda s: abs(s - wanted)))


class Timeline:
    def __init__(self, width=1920, height=1080, background="#000000"):
        self.width, self.height, self.background = width, height, background
        self.tracks = [TimelineTrack("video", "Video 1"), TimelineTrack("audio", "Audio 1")]

    @property
    def size(self):
        return (self.width, self.height)

    @property
    def end(self):
        return max((c.end for t in self.tracks for c in t.clips), default=0.0)

    def clips(self):
        return [c for t in self.tracks for c in t.clips]

    def find(self, uid):
        return next(((t, c) for t in self.tracks for c in t.clips if c.uid == uid), (None, None))

    def add_track(self, kind):
        count = sum(t.kind == kind for t in self.tracks) + 1
        track = TimelineTrack(kind, f"{kind.title()} {count}")
        if kind == "lyrics":
            track.add_singer()
            track.style = {"size": 6.0}
        if kind == "audio":
            self.tracks.append(track)          # sound goes at the bottom
        else:
            self.tracks.insert(0, track)       # pictures and lyrics on top
        return track

    def place(self, clip, track=None, start=None):
        """Puts a clip on a track that takes its kind (making one if needed), without overlap."""
        if track is None or not track.accepts(clip.kind):
            fitting = [t for t in self.tracks if t.accepts(clip.kind) and t.kind != "lyrics"]
            if start is None:
                track = fitting[-1] if fitting else None
            else:
                track = next((t for t in reversed(fitting) if abs(t.free_start(clip, 0, start) - start) < 1e-6),
                             None)
            if track is None:
                track = self.add_track("audio" if clip.kind == "audio" else "video")
        if start is None:
            start = max((c.end for c in track.in_lane(clip.lane)), default=0.0)
        clip.start = track.free_start(clip, clip.lane, start)
        track.clips.append(clip)
        track.sort()
        return track

    def remove(self, clips):
        for t in self.tracks:
            t.clips = [c for c in t.clips if c not in clips]

    # -- editing ---------------------------------------------------------------
    def split(self, clip, t):
        """Cuts the clip at timeline time t. Returns the right part, or None."""
        track, _ = self.find(clip.uid)
        offset = t - clip.start
        if track is None or offset < MIN_LEN or clip.duration - offset < MIN_LEN:
            return None
        right = clip.copy()
        right.start, right.duration = t, clip.duration - offset
        right.src_in = clip.source_time(offset) if clip.media_duration else 0.0
        right.fade_in, right.transition = 0.0, ""
        clip.fade_out = 0.0
        for pid, tr in clip.tracks.items():
            if tr.animated:
                tr.set_key(offset, tr.eval(offset))
                right_track = right.tracks[pid]
                right_track.set_key(offset, right_track.eval(offset))
                right_track.keys = [k for k in right_track.keys if k.t >= offset - 1e-4]
                for k in right_track.keys:
                    k.t = max(0.0, k.t - offset)
                tr.keys = [k for k in tr.keys if k.t <= offset + 1e-4]
            right.tracks[pid].loops = [
                Range(max(0.0, r.start - offset), r.end - offset, r.loop, r.period, r.pingpong)
                for r in right.tracks[pid].loops if r.end - offset > MIN_LEN]
        clip.duration = offset
        track.clips.append(right)
        track.sort()
        return right

    def join(self, clips, fps):
        """Merges pieces that continue each other; otherwise closes the gaps between them."""
        if len(clips) < 2:
            return clips
        track, _ = self.find(clips[0].uid)
        clips = sorted((c for c in clips if c in track.clips and c.lane == clips[0].lane),
                       key=lambda c: c.start)
        result = [clips[0]]
        for c in clips[1:]:
            a = result[-1]
            touching = abs(c.start - a.end) <= 1.5 / fps
            same = (a.kind, a.path, a.text) == (c.kind, c.path, c.text) and a.image is c.image
            continuous = not a.media_duration or abs(a.source_time(a.duration) - c.src_in) <= 1.5 / fps
            if touching and same and continuous:
                for pid, tr in c.tracks.items():
                    mine = a.track(PROPS[pid])
                    for k in tr.keys:
                        mine.set_key(k.t + a.duration, k.v, tol=1 / fps).__dict__.update(
                            left=k.left, right=k.right, left_slope=k.left_slope,
                            right_slope=k.right_slope)
                a.duration = c.end - a.start
                a.fade_out = c.fade_out
                track.clips.remove(c)
            else:
                # pull this clip up to the previous one, unless something is in between
                c.start = track.free_start(c, c.lane, a.end)
                result.append(c)
        track.sort()
        return result

    # -- saving ----------------------------------------------------------------
    def to_dict(self):
        return {"width": self.width, "height": self.height, "background": self.background,
                "tracks": [{"kind": t.kind, "name": t.name, "muted": t.muted, "hidden": t.hidden,
                            "singers": [dict(s) for s in t.singers], "style": dict(t.style),
                            "clips": [c.to_dict() for c in t.clips]} for t in self.tracks]}

    def images(self):
        return tuple(c.image for c in self.clips() if c.image is not None)

    def snapshot(self):
        d = self.to_dict()
        for track, out in zip(self.tracks, d["tracks"]):
            for clip, cd in zip(track.clips, out["clips"]):
                cd["embedded"] = clip.image is not None
        return json.dumps(d), self.images()

    @classmethod
    def from_dict(cls, d, images=()):
        images = list(images)
        tl = cls(d["width"], d["height"], d.get("background", "#000000"))
        tl.tracks = []
        for t in d["tracks"]:
            track = TimelineTrack(t["kind"], t["name"], t["muted"], t["hidden"],
                                  singers=[dict(s) for s in t.get("singers", [])],
                                  style=dict(t.get("style", {})))
            track.clips = [Clip.from_dict(c, images.pop(0) if c.get("embedded") else None)
                           for c in t["clips"]]
            tl.tracks.append(track)
        return tl

    @classmethod
    def from_snapshot(cls, snap):
        return cls.from_dict(json.loads(snap[0]), snap[1])
