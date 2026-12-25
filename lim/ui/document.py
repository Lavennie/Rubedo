"""Shared editor state: project, selection, playhead and undo history."""
from PySide6.QtCore import QObject, Signal, QElapsedTimer

from ..model import Project


class Document(QObject):
    changed = Signal()        # values changed: repaint
    structure = Signal()      # layers or selection changed: rebuild panels
    time_changed = Signal()
    history_changed = Signal()

    def __init__(self, effects):
        super().__init__()
        self.effects = effects
        self.project = Project()
        self.path = None
        self.time = 0.0
        self.layer_index = -1
        self.param_id = "strength"
        self._clock = QElapsedTimer()
        self._clock.start()
        self.reset_history()

    @property
    def layer(self):
        ls = self.project.layers
        return ls[self.layer_index] if 0 <= self.layer_index < len(ls) else None

    @property
    def effect(self):
        return self.effects.get(self.layer.effect_id) if self.layer else None

    @property
    def param(self):
        e = self.effect
        return (e.param(self.param_id) or e.params[0]) if e else None

    @property
    def key_time(self):
        """Where an edit at the playhead lands (inside the loop section if looping)."""
        t = self.layer.local_time(self.time) if self.layer else self.time
        return round(t * self.project.fps) / self.project.fps

    def set_time(self, t):
        t = max(0.0, min(self.project.duration, t))
        t = round(t * self.project.fps) / self.project.fps
        if t != self.time:
            self.time = t
            self.time_changed.emit()

    def select(self, index):
        self.layer_index = max(-1, min(index, len(self.project.layers) - 1))
        if self.effect and not self.effect.param(self.param_id):
            self.param_id = "strength"
        self.structure.emit()

    def select_param(self, pid):
        if pid != self.param_id:
            self.param_id = pid
            self.changed.emit()

    def set_value(self, param, value):
        """Edit a property: sets a keyframe if animated, else the fixed value."""
        track = self.layer.track(param)
        value = param.clamp(value)
        if track.animated:
            mode = "hold" if param.type in ("bool", "choice") else None
            track.set_key(self.key_time, value, mode, tol=0.5 / self.project.fps)
        else:
            track.value = value
        self.changed.emit()

    # -- history ---------------------------------------------------------
    def reset_history(self):
        self._undo = [self.project.snapshot()]
        self._pos = 0
        self._saved = self._undo[0]
        self._merge = (None, 0)

    def commit(self, merge_key=None):
        """Record an undo step. Quick repeats with the same key become one step."""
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

    def _trim_history(self, max_steps=60, max_mask_bytes=600_000_000):
        """Drop the oldest steps when masks of large images would eat the memory."""
        seen, total, keep = set(), 0, 0
        for snap in reversed(self._undo):
            for _, mask in snap[2]:
                if mask is not None and id(mask) not in seen:
                    seen.add(id(mask))
                    total += mask.nbytes
            if keep >= 2 and (keep >= max_steps or total > max_mask_bytes):
                break
            keep += 1
        self._undo = self._undo[-keep:]
        self._pos = len(self._undo) - 1

    def step_history(self, d):
        pos = self._pos + d
        if 0 <= pos < len(self._undo):
            self._pos = pos
            self.project.restore(self._undo[pos])
            self._merge = (None, 0)
            self.time = min(self.time, self.project.duration)
            self.select(self.layer_index)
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
        return self.project.image is not None and not _same(self._saved, self._undo[self._pos])

    def mark_saved(self):
        self._saved = self._undo[self._pos]
        self.history_changed.emit()


def _same(a, b):
    return (a[0], a[1], len(a[2])) == (b[0], b[1], len(b[2])) and all(
        x[0] == y[0] and x[1] is y[1] for x, y in zip(a[2], b[2]))
