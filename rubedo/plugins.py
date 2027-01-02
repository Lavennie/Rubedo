"""Finds effects: every sub-folder of effects/ with effect.json and effect.py."""
import importlib.util
import json
import sys
from dataclasses import dataclass, field
from pathlib import Path

from . import shaders


@dataclass
class Param:
    id: str
    label: str
    type: str = "float"      # float, int, bool, choice, color, field, warp
    default: float = 0.0
    min: float = 0.0
    max: float = 1.0
    step: float = 0.01
    options: list = field(default_factory=list)
    integrate: bool = False  # shaders also get the running total (for speeds)
    sets: list = field(default_factory=list)   # choice: per option, other properties to set with it
    sorted: bool = False     # choice: listed by name (the stored number stays the position in options)
    needs: dict = field(default_factory=dict)  # color: what to set so that a picked color shows:
                             # {choice id: [options it shows with]} or {id: {"instead_of": x, "set": y}}
    limit: list = field(default_factory=list)  # numbers: [lowest, highest] that may be typed;
                                               # min and max are only what the slider covers

    @property
    def bounds(self):
        return safe_bounds(self)

    @property
    def painted(self):
        """Edited on the picture instead of with a number."""
        return self.type in ("field", "warp")

    def display_order(self):
        """The option numbers in the order they are offered."""
        order = range(len(self.options))
        return sorted(order, key=lambda i: self.options[i].lower()) if self.sorted else list(order)

    def clamp(self, v):
        if self.painted:
            return v
        low, high = self.bounds
        v = max(low, min(high, v))
        return v if self.type == "float" else int(round(v))


# 0..1 properties that are an amount (more is still meaningful), not a share of something
AMOUNTS = ("glow", "amount", "intensity", "sparks", "light", "shine", "outline", "size", "width",
           "height", "length", "thickness", "spread", "wobble", "sway", "jitter", "speed",
           "glow_amount", "brightness", "push", "jag", "wave", "sparkle", "bloom")
PLACES = ("center_x", "center_y", "x", "y", "x1", "y1", "x2", "y2", "pos_x", "pos_y", "from_x",
          "from_y", "to_x", "to_y")
MOMENTS = ("start", "every", "begin", "first", "build", "hit", "end", "lead", "at", "delay")


def safe_bounds(p):
    """How far a number may go beyond its slider without breaking the effect."""
    if p.type not in ("float", "int"):
        return p.min, p.max
    if p.limit:
        return p.limit[0], p.limit[1]
    low, high = p.min, p.max
    if p.id in ("strength", "shape_only"):
        return low, high
    if p.id in PLACES and low == 0 and high == 1:
        return -1.0, 2.0
    if "angle" in p.id and high - low >= 180:
        return -3600, 3600
    if low == 0 and high == 1:
        return 0, 2 if p.id in AMOUNTS else 1
    if p.id in MOMENTS and low >= 0:
        return low, 3600
    if p.type == "int":
        top = high * (3 if high <= 30 else 2)
        return (low * 2 if low < 0 else max(1, low // 4) if low >= 1 else low), top
    if low < 0:
        return low * 4, high * 4 if high > 0 else high
    return low / 4, high + (high - low) * 3


STRENGTH = Param("strength", "Strength", default=1.0)
# on every effect: its strength can follow the music
REACT = Param("react", "Follows sound", "choice", default=0, max=5, step=1,
              options=["No", "Loudness", "Bass", "Middle tones", "High tones", "Beat"])

# on every effect, shown once others are applied to it: fades it away while they keep its shape
SHAPE_ONLY = Param("shape_only", "Hide it, use only its shape", default=0.0)
# the properties the program handles itself: shaders do not see them

# effects that move can be held still, and those that build up first can skip that part
ANIMATION = ["Animated", "Still picture"]
SKIP = "Animated, without the wind-up"


def playback_param(has_intro):
    options = ANIMATION + [SKIP] if has_intro else ANIMATION
    return Param("playback", "Animation", "choice", default=0, max=len(options) - 1, step=1, options=options)


@dataclass
class Effect:
    id: str
    name: str
    apply: object
    params: list
    category: str = "Effects"
    description: str = ""
    icon: str = ""
    toolbar: bool = True
    order: int = 100
    shader: str = ""             # complete fragment shader (effect.glsl)
    passes: int = 1
    handles: list = field(default_factory=list)
    audio: bool = False          # listens to the sound of the project
    together: list = field(default_factory=list)   # these properties of every copy go to one shader
    intro: list = field(default_factory=list)      # seconds of build-up: numbers, ids or [id, factor]

    def param(self, pid):
        return next((p for p in self.params if p.id == pid), None)


def parse_color(value):
    if isinstance(value, str):
        return int(value.lstrip("#")[-6:], 16)
    return int(value) & 0xFFFFFF


def _make_param(d):
    p = Param(**d)
    if p.type not in ("float", "int", "bool", "choice", "color", "field", "warp"):
        raise ValueError(f"unknown parameter type '{p.type}'")
    if p.type == "bool":
        p.min, p.max, p.step = 0, 1, 1
    if p.type == "choice":
        if not p.options:
            raise ValueError(f"'{p.id}' needs options")
        p.min, p.max, p.step = 0, len(p.options) - 1, 1
    if p.type == "color":
        p.min, p.max, p.step = 0, 0xFFFFFF, 1
        p.default = parse_color(p.default or "#ffffff")
    if p.painted:
        p.default = []
    if p.id in ("strength", "shape_only") or p.min > p.max:
        raise ValueError(f"bad parameter '{p.id}'")
    if not p.painted:
        p.default = p.clamp(p.default)
    return p


HANDLE_KEYS = {          # handle type -> {key: how many parameter ids it names}
    "point": {"x": 1, "y": 1},
    "radius": {"center": 2, "param": 1},
    "angle": {"center": 2, "param": 1},
    "line": {"start": 2, "end": 2},
    "distance": {"center": 2, "param": 1},
    "field": {"param": 1},
    "warp": {"param": 1},
    "level": {"param": 1},
}


def _check_handles(handles, params):
    ids = {p.id for p in params}
    for h in handles:
        keys = HANDLE_KEYS.get(h.get("type"))
        if keys is None:
            raise ValueError(f"unknown handle type '{h.get('type')}'")
        for key, count in keys.items():
            value = h.get(key)
            if value is None:
                if key == "center":
                    continue                      # middle of the picture
                raise ValueError(f"handle '{h['type']}' needs '{key}'")
            names = value if isinstance(value, list) else [value]
            for name in names:
                if isinstance(name, str) and name not in ids:
                    raise ValueError(f"handle refers to unknown parameter '{name}'")
    return handles


def load_effect(folder: Path):
    meta = json.loads((folder / "effect.json").read_text(encoding="utf-8-sig"))
    params = [STRENGTH, SHAPE_ONLY] + [_make_param(p) for p in meta.get("params", [])] + [REACT]
    intro = meta.get("intro", [])
    body = folder / "effect.glsl"
    moves = intro or any(p.integrate for p in params) or (
        body.is_file() and "u_time" in body.read_text(encoding="utf-8-sig"))
    if moves and all(p.id != "playback" for p in params):
        params.insert(2, playback_param(bool(intro)))
    by_id = {p.id: p for p in params}
    for item in intro:
        if not isinstance(item, (int, float)) and (item if isinstance(item, str) else item[0]) not in by_id:
            raise ValueError("'intro' refers to an unknown parameter")
    if len(by_id) != len(params):
        raise ValueError("two parameters share the same id")
    for p in params:
        for pid, rule in p.needs.items():
            if pid not in by_id or not (isinstance(rule, list) or set(rule) == {"instead_of", "set"}):
                raise ValueError(f"'{p.id}' needs something that does not exist: '{pid}'")
        for values in p.sets:
            for pid, value in values.items():
                target = by_id.get(pid)
                if target is None or target.painted:
                    raise ValueError(f"'{p.id}' sets unknown parameter '{pid}'")
                values[pid] = parse_color(value) if target.type == "color" else value
    apply, shader = None, ""
    if (folder / "effect.glsl").is_file():
        together = meta.get("together", [])
        if any(pid not in by_id for pid in together):
            raise ValueError("'together' refers to an unknown parameter")
        shader = shaders.effect_source(params, (folder / "effect.glsl").read_text(encoding="utf-8-sig"),
                                       together)
    else:
        name = f"rubedo_effect_{folder.name}"
        spec = importlib.util.spec_from_file_location(name, folder / "effect.py")
        module = importlib.util.module_from_spec(spec)
        sys.modules[name] = module
        spec.loader.exec_module(module)
        apply = getattr(module, "apply", None)
        if not callable(apply):
            raise ValueError("effect.py has no apply() function")
    icon = meta.get("icon", "")
    if icon and (folder / icon).is_file():
        icon = str(folder / icon)
    return Effect(folder.name, meta.get("name", folder.name), apply, params,
                  meta.get("category", "Effects"), meta.get("description", ""), icon,
                  meta.get("toolbar", True), meta.get("order", 100), shader,
                  max(1, int(meta.get("passes", 1))), _check_handles(meta.get("handles", []), params),
                  bool(meta.get("audio", False)), meta.get("together", []), intro)


def discover(roots, progress=None):
    """Returns ({id: Effect}, [error messages]). A broken effect never stops the app.

    roots: a folder or several; a later one replaces effects of the same id from an earlier one.
    progress(done, total, name) is called for every effect folder."""
    if isinstance(roots, (str, Path)):
        roots = [roots]
    folders, errors = {}, []
    for root in map(Path, roots):
        try:
            if not root.is_dir():
                errors.append(f"effects folder not found: {root}")
                continue
            folders.update({f.name: f for f in root.iterdir() if (f / "effect.json").is_file()})
        except OSError as e:
            errors.append(f"effects folder {root}: {e}")
    effects = {}
    for i, (name, folder) in enumerate(sorted(folders.items())):
        if progress:
            progress(i, len(folders), name)
        try:
            effects[name] = load_effect(folder)
        except Exception as e:
            errors.append(f"{name}: {e}")
    ordered = sorted(effects.values(), key=lambda e: (e.order, e.name))
    return {e.id: e for e in ordered}, errors
