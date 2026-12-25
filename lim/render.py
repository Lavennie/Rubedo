"""Turns a project and a time into a frame."""
import cv2
import numpy as np

STEP = 1 / 60


class Context:
    """What an effect gets besides the image and parameter values."""

    def __init__(self, layer, effect, t, scale):
        self._layer, self._effect = layer, effect
        self.time = max(0.0, layer.local_time(t) - layer.start)  # seconds, loops
        self.scale = scale   # preview size / full size; multiply pixel values by this

    def integrate(self, param_id):
        """Running total of an animated parameter (use for speeds, so motion never jumps)."""
        param = self._effect.param(param_id)
        track = self._layer.track(param)
        if not track.animated:
            return param.clamp(track.value) * self.time
        total, x, start = 0.0, 0.0, self._layer.start
        while x < self.time - 1e-9:
            dx = min(STEP, self.time - x)
            total += param.clamp(track.eval(start + x + dx / 2)) * dx
            x += dx
        return total


class Renderer:
    def __init__(self, effects):
        self.effects = effects
        self.errors = {}
        self._cache = {}

    def _resized(self, array, size):
        if (array.shape[1], array.shape[0]) == size:
            return array
        key = (id(array), size)
        hit = self._cache.get(key)
        if hit is None or hit[0] is not array:
            if len(self._cache) > 32:
                self._cache.clear()
            hit = self._cache[key] = (array, cv2.resize(array, size, interpolation=cv2.INTER_AREA))
        return hit[1]

    def render(self, project, t, size=None, live_mask=None):
        """size=(w, h) renders a smaller preview. live_mask=(layer, mask) while painting."""
        full_w, full_h = project.image.shape[1], project.image.shape[0]
        size = size or (full_w, full_h)
        out = self._resized(project.image, size)
        scale = size[0] / full_w
        self.errors = {}
        for layer in project.layers:
            effect = self.effects.get(layer.effect_id)
            if not layer.enabled or not (layer.start - 1e-6 <= t <= layer.end + 1e-6):
                continue
            if effect is None:
                self.errors[layer.name] = "effect folder is missing"
                continue
            try:
                values = {p.id: layer.value(p, t) for p in effect.params}
                strength = values.pop("strength")
                mask = layer.mask
                if live_mask and live_mask[0] is layer:
                    mask = live_mask[1]
                if strength <= 0:
                    continue
                result = effect.apply(out.copy(), values, Context(layer, effect, t, scale))
                if result.shape != out.shape or result.dtype != np.uint8:
                    raise ValueError("apply() must return an image of the same size and type")
                if mask is None and strength >= 1:
                    out = result
                    continue
                if mask is None:
                    out = cv2.addWeighted(result, strength, out, 1 - strength, 0)
                else:
                    if live_mask and live_mask[0] is layer and size != (full_w, full_h):
                        m = cv2.resize(mask, size, interpolation=cv2.INTER_AREA)  # changing: no cache
                    else:
                        m = self._resized(mask, size)
                    m = (m * strength).astype(np.float32)
                    out = cv2.blendLinear(result, out, m, 1 - m)
            except Exception as e:
                self.errors[layer.name] = str(e)
        return out
