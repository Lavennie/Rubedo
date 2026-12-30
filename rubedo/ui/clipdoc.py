"""Lets the keyframe timeline and curve editor of the effects also edit clip properties.

A selected clip looks like an effect layer to them, with time counted from the clip's start."""
from ..plugins import Effect
from ..edit.model import PROPS, KIND_PROPS
from .document import Document

EFFECTS = {f"clip.{kind}": Effect(f"clip.{kind}", f"{kind.title()} clip", None, [PROPS[i] for i in ids])
           for kind, ids in KIND_PROPS.items()}


class ClipLayer:
    mask = None
    mask_keys = ()
    mask_loops = []
    ranges = []

    def __init__(self, clip):
        self.clip = clip

    @property
    def effect_id(self):
        return f"clip.{self.clip.kind}"

    @property
    def name(self):
        return self.clip.name or self.clip.kind

    @property
    def tracks(self):
        return self.clip.tracks

    def track(self, param):
        return self.clip.track(param)

    def local_time(self, t):
        return t

    def value(self, param, t):
        return self.clip.value(param.id, t)

    def active_range(self, t):
        return None

    def mask_at(self, t):
        return None


class ClipProject:
    source = None

    def __init__(self):
        self.layers, self.duration, self.fps = [], 5.0, 30


class ClipDocument(Document):
    fixed_rows = ()

    def __init__(self, main, retime):
        self.main = main
        self.retime = retime          # (clip, factor): the clip's speed changed
        self._busy = False
        self._adapters = {}
        super().__init__(EFFECTS)
        self.project = ClipProject()
        self.param_ids = ["opacity"]
        self.clip = None              # the primary selected clip
        main.changed.connect(self._from_main)
        main.structure.connect(self._from_main)
        main.time_changed.connect(self._time_from_main)
        self.changed.connect(self._to_main)

    # -- following the main document --------------------------------------------
    def selected_clips(self):
        timeline = self.main.project.timeline
        if timeline is None:
            return []
        found = {c.uid: c for c in timeline.clips()}
        return [found[u] for u in self.main.clip_sel if u in found]

    def _from_main(self):
        if self._busy:
            return
        self._busy = True
        try:
            clips = self.selected_clips()
            primary = clips[-1] if clips else None
            layers = []
            for clip in clips:
                if clip not in self._adapters:
                    self._adapters[clip] = ClipLayer(clip)
                layers.append(self._adapters[clip])
            self._adapters = {layer.clip: layer for layer in layers}
            self.project.fps = self.main.project.fps
            # with no clip selected the empty timeline shows the whole video
            self.project.duration = primary.duration if primary else self.main.project.duration
            rebuild = layers != self.project.layers or primary is not self.clip
            if primary is not self.clip:
                self.view_start, self.view_length, self.mark = 0.0, None, None
            self.clip = primary
            self.project.layers = layers
            self._local_time()
            if rebuild:
                self.layer_index = len(layers) - 1
                self.selected = list(range(len(layers)))
                self.keys = [s for s in self.keys if s[0] in layers]
                if not self.params() and self.effect:
                    self.param_ids = [self.common_params()[0].id] if self.common_params() else []
                self.structure.emit()
            else:
                self.changed.emit()
        finally:
            self._busy = False

    def _to_main(self):
        if self._busy:
            return
        self._busy = True
        try:
            self.main.changed.emit()
        finally:
            self._busy = False

    def _local_time(self):
        start = self.clip.start if self.clip else 0.0
        self.time = max(0.0, min(self.project.duration, self.main.time - start))

    def _time_from_main(self):
        self._local_time()
        self.time_changed.emit()

    # -- what differs from the effects document --------------------------------
    def set_time(self, t):
        start = self.clip.start if self.clip else 0.0
        self.main.set_time(start + max(0.0, min(self.project.duration, t)))

    @property
    def scrubbing(self):
        return self.main.scrubbing

    @scrubbing.setter
    def scrubbing(self, value):
        if hasattr(self, "main"):
            self.main.scrubbing = value

    def set_value(self, layer, param, value):
        track = layer.track(param)
        if param.id == "speed" and not track.animated:     # faster plays shorter
            new = param.clamp(value)
            old, track.value = track.value, new
            if new != old:
                self.retime(layer.clip, old / new)
            return
        super().set_value(layer, param, value)

    def reset_history(self):
        self.keys, self.interacting = [], False

    def commit(self, merge_key=None):
        if not self.interacting:
            self.main.commit(merge_key)
