"""Turns a project and a time into a frame."""
import cv2
import numpy as np

STEP = 1 / 60


class Context:
    """What an effect gets besides the image and parameter values."""

    def __init__(self, layer, effect, t, scale):
        self._layer, self._effect = layer, effect
        r = layer.active_range(t)
        self._start = r.start if r else 0.0
        self.time = max(0.0, layer.local_time(t) - self._start)  # seconds since range start
        self.scale = scale   # preview size / full size; multiply pixel values by this

    def integrate(self, param_id):
        """Running total of an animated parameter (use for speeds, so motion never jumps)."""
        param = self._effect.param(param_id)
        track = self._layer.track(param)
        if not track.animated:
            return param.clamp(track.value) * self.time
        total, x = 0.0, 0.0
        while x < self.time - 1e-9:
            dx = min(STEP, self.time - x)
            total += param.clamp(track.eval(track.local(self._start + x + dx / 2))) * dx
            x += dx
        return total


class Renderer:
    def __init__(self, effects):
        self.effects = effects
        self.errors = {}
        self._cache = {}

    def scaled_mask(self, mask, size):
        if (mask.shape[1], mask.shape[0]) == size:
            return mask
        key = (id(mask), size)
        hit = self._cache.get(key)
        if hit is None or hit[0] is not mask:
            if len(self._cache) > 32:
                self._cache.clear()
            hit = self._cache[key] = (mask, cv2.resize(mask, size, interpolation=cv2.INTER_AREA))
        return hit[1]

    def render(self, project, t, size=None, live=None):
        """size=(w, h) renders a smaller preview. live={layer: mask} while painting."""
        size = size or project.size
        out = project.source.frame(t, size)
        scale = size[0] / project.size[0]
        self.errors = dict(getattr(project.source, "errors", {}))   # missing files and such
        for layer in project.layers:
            if not layer.enabled or not layer.active_range(t):
                continue
            effect = self.effects.get(layer.effect_id)
            if effect is None:
                self.errors[layer.name] = "effect folder is missing"
                continue
            try:
                values = {p.id: layer.value(p, t) for p in effect.params}
                strength = values.pop("strength")
                if strength <= 0:
                    continue
                mask = live[layer] if live and layer in live else layer.mask_at(t)
                result = effect.apply(out.copy(), values, Context(layer, effect, t, scale))
                if result.shape != out.shape or result.dtype != np.uint8:
                    raise ValueError("apply() must return an image of the same size and type")
                if mask is None:
                    out = result if strength >= 1 else \
                        cv2.addWeighted(result, strength, out, 1 - strength, 0)
                else:
                    m = self.scaled_mask(mask, size).astype(np.float32) * (strength / 255)
                    out = cv2.blendLinear(result, out, m, 1 - m)
            except Exception as e:
                self.errors[layer.name] = str(e)
        return out
