"""Shared editor state: project, selection, playhead and undo history."""
from PySide6.QtCore import QObject, Signal, QElapsedTimer

from ..model import Project

MASK = "mask"      # property id used for mask keyframes in selections


class Document(QObject):
    changed = Signal()        # values or property/key selection changed: repaint
    structure = Signal()      # layers or layer selection changed: rebuild panels
    time_changed = Signal()
    history_changed = Signal()
    fixed_rows = ("active", MASK)     # timeline rows besides the properties

    def __init__(self, effects):
        super().__init__()
        self.effects = effects
        self.project = Project()
        self.path = None
        self.time = 0.0
        self.layer_index = -1          # primary layer
        self.selected = []             # indices of all selected layers
        self.param_ids = ["strength"]  # selected properties, last one is primary
        self.keys = []                 # selected keyframes: (layer, property id, key)
        self.interacting = False       # True while dragging: undo is recorded on release
        self.scrubbing = False         # True while the playhead is held
        self.view_start, self.view_length = 0.0, None   # visible part of the timeline
        self.mark = None               # (start, end) section marked for looping
        self.clip_sel = []             # ids of the clips selected in the video editor
        self._clock = QElapsedTimer()
        self._clock.start()
        self.reset_history()

    # -- selection ---------------------------------------------------------
    @property
    def layer(self):
        ls = self.project.layers
        return ls[self.layer_index] if 0 <= self.layer_index < len(ls) else None

    @property
    def layers(self):
        return [self.project.layers[i] for i in self.selected]

    @property
    def effect(self):
        return self.effects.get(self.layer.effect_id) if self.layer else None

    def common_params(self):
        """Properties every selected layer has, described by the primary layer's effect."""
        if not self.effect:
            return []
        others = [self.effects.get(l.effect_id) for l in self.layers]
        if None in others:
            return []
        key = (id(self.effect), *map(id, others))     # asked for constantly while drawing
        cached = self.__dict__.get("_common")
        if cached and cached[0] == key:
            return self._offered(cached[1])

        def same(p, q):
            return q is not None and (p.type, p.options) == (q.type, q.options)

        found = [p for p in self.effect.params if all(same(p, e.param(p.id)) for e in others)]
        self._common = (key, found)
        return self._offered(found)

    def _offered(self, params):
        """"Hide it, use only its shape" means something only when others are applied to it."""
        layers = self.project.layers
        for layer in self.layers:
            track = layer.tracks.get("shape_only")
            if track and (track.value or track.keys) or any(getattr(layer, "uid", None) in o.targets for o in layers if getattr(o, "targets", None)):
                return params
        return [p for p in params if p.id != "shape_only"]

    def params(self):
        """Selected properties (may be none)."""
        return [p for p in self.common_params() if p.id in self.param_ids and not p.painted]

    @property
    def param(self):
        chosen = self.params()
        last = self.param_ids[-1] if self.param_ids else None
        return next((p for p in chosen if p.id == last), chosen[0] if chosen else None)

    def pairs(self, params=None):
        """(layer, that layer's own Param) for every selected layer and property."""
        out = []
        for p in (self.params() if params is None else params):
            for layer in self.layers:
                e = self.effects.get(layer.effect_id)
                if e and e.param(p.id):
                    out.append((layer, e.param(p.id)))
        return out

    def select(self, index, selected=None):
        n = len(self.project.layers)
        index = max(-1, min(index, n - 1))
        chosen = sorted({i for i in (selected or []) if 0 <= i < n} | ({index} if index >= 0 else set()))
        self.layer_index, self.selected = index, chosen
        self.keys = [s for s in self.keys if s[0] in self.layers]
        if not self.params():
            self.param_ids = ["strength"]
        self.structure.emit()

    def select_param(self, pid, extend=False, toggle=False):
        common = [p.id for p in self.common_params()]
        current = [p.id for p in self.params()]
        if extend and current:           # shift: everything in between
            a, b = common.index(current[-1]), common.index(pid)
            span = common[min(a, b):max(a, b) + 1]
            self.param_ids = [i for i in current if i not in span] + [i for i in span if i != pid] + [pid]
        elif toggle:
            if pid in current and len(current) > 1:
                current.remove(pid)
                self.param_ids = current
            else:
                self.param_ids = [i for i in current if i != pid] + [pid]
        else:
            self.param_ids = [pid]
        self.changed.emit()

    def focus_param(self, pid):
        """Makes pid the main property, keeping a multi-selection that contains it."""
        current = [p.id for p in self.params()]
        self.param_ids = [i for i in current if i != pid] + [pid] if pid in current else [pid]
        self.changed.emit()

    def clear_params(self):
        self.param_ids, self.keys = [], []
        self.changed.emit()

    # -- visible part of the timeline ----------------------------------------
    def view(self):
        total = self.project.duration
        length = min(total, self.view_length or total)
        return max(0.0, min(self.view_start, total - length)), length

    def zoom(self, factor, at=None):
        """factor > 1 zooms in, keeping time `at` where it is."""
        start, length = self.view()
        at = self.time if at is None else at
        new = min(self.project.duration, max(10 / self.project.fps, length / factor))
        self.view_length = None if new >= self.project.duration - 1e-9 else new
        self.view_start = at - (at - start) * new / length
        self.view_start = self.view()[0]
        self.changed.emit()

    def pan(self, dt):
        self.view_start = self.view()[0] + dt
        self.view_start = self.view()[0]
        self.changed.emit()

    def zoom_fit(self):
        self.view_start, self.view_length = 0.0, None
        self.changed.emit()

    # -- time and values ---------------------------------------------------
    @property
    def tol(self):
        return 0.5 / self.project.fps

    def snap(self, t):
        return round(t * self.project.fps) / self.project.fps

    def set_time(self, t):
        t = self.snap(max(0.0, min(self.project.duration, t)))
        if t != self.time:
            self.time = t
            self.time_changed.emit()

    def key_time(self, layer, pid):
        """Where an edit at the playhead lands (inside the loop section when looping)."""
        if pid == MASK:
            return self.snap(layer.mask_time(self.time))
        t = layer.local_time(self.time)
        track = layer.tracks.get(pid)
        return self.snap(track.local(t) if track else t)

    @property
    def aspect(self):
        w, h = self.project.size
        return w / h

    def set_value(self, layer, param, value):
        """Sets a keyframe if the property is animated, else the fixed value."""
        track = layer.track(param)
        value = param.clamp(value)
        if track.animated:
            mode = "hold" if param.type in ("bool", "choice") else None
            track.set_key(self.key_time(layer, param.id), value, mode, tol=self.tol)
        else:
            track.value = value

    # -- history ---------------------------------------------------------
    def reset_history(self):
        self._undo = [self.project.snapshot()]
        self._pos = 0
        self._saved = self._undo[0]
        self._merge = (None, 0)
        self.keys = []
        self.interacting = False

    def commit(self, merge_key=None):
        """Record an undo step. Quick repeats with the same key become one step."""
        if self.interacting:
            return
        snap = self.project.snapshot()
        if _same(snap, self._undo[self._pos]):
            return
        now = self._clock.elapsed()
        merge = (merge_key and self._merge[0] == merge_key and now - self._merge[1] < 700
                 and self._pos == len(self._undo) - 1 and self._pos > 0
                 and self._undo[self._pos] is not self._saved)
        del self._undo[self._pos + 1:]
        if merge:
            self._undo[self._pos] = snap
        else:
            self._undo.append(snap)
            self._pos = len(self._undo) - 1
        self._trim_history()
        self._merge = (merge_key, now)
        self.history_changed.emit()

    def end_interaction(self):
        if self.interacting:
            self.interacting = False
            self.commit()

    def _trim_history(self, max_steps=80, max_mask_bytes=600_000_000):
        """Drop the oldest steps when masks of large images would eat the memory."""
        seen, total, keep = set(), 0, 0
        for snap in reversed(self._undo):
            for _, masks in snap[2]:
                for mask in masks:
                    if id(mask) not in seen:
                        seen.add(id(mask))
                        total += mask.nbytes
            if keep >= 2 and (keep >= max_steps or total > max_mask_bytes):
                break
            keep += 1
        self._undo = self._undo[-keep:]
        self._pos = len(self._undo) - 1

    def step_history(self, d):
        pos = self._pos + d
        if 0 <= pos < len(self._undo) and not self.interacting:
            self._pos = pos
            self.project.restore(self._undo[pos])
            self._merge = (None, 0)
            self.keys = []
            self.time = min(self.time, self.project.duration)
            known = {c.uid for c in self.project.timeline.clips()} if self.project.timeline else set()
            self.clip_sel = [u for u in self.clip_sel if u in known]
            self.select(self.layer_index, self.selected)
            self.time_changed.emit()
            self.history_changed.emit()

    @property
    def can_undo(self):
        return self._pos > 0

    @property
    def can_redo(self):
        return self._pos < len(self._undo) - 1

    @property
    def dirty(self):
        return self.project.source is not None and not _same(self._saved, self._undo[self._pos])

    def mark_saved(self):
        self._saved = self._undo[self._pos]
        self.history_changed.emit()


def _same(a, b):
    return _same_timeline(a[3], b[3]) and (a[0], a[1], len(a[2])) == (b[0], b[1], len(b[2])) and all(
        x[0] == y[0] and len(x[1]) == len(y[1]) and all(m is n for m, n in zip(x[1], y[1]))
        for x, y in zip(a[2], b[2]))


def _same_timeline(a, b):
    if a is None or b is None:
        return a is b
    return a[0] == b[0] and len(a[1]) == len(b[1]) and all(x is y for x, y in zip(a[1], b[1]))
