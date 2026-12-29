"""Turns a project and a time into a frame."""
import json

import cv2
import numpy as np

from . import analysis
from . import gpu as gpus

STEP = 1 / 60


class Context:
    """What an effect gets besides the image and parameter values."""

    def __init__(self, layer, effect, t, scale, listen=None):
        self.when = t                                   # time in the whole video (the sound goes by it)
        self.listen = listen                            # returns the measured sound when needed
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


def field_texture(gpu, nodes, size):
    """The painted energy field: red/green = direction, blue = strength."""
    aspect = size[0] / size[1]
    key = ("field", json.dumps(nodes), round(aspect, 3))
    hit = gpu.uploads.get(key)
    if hit:
        gpu.uploads.move_to_end(key)
        return hit[1]
    return gpu.upload(build_field(nodes, aspect), key, keep=key)


def build_field(nodes, aspect, height=144):
    width = max(8, int(height * aspect))
    ys, xs = np.mgrid[0:height, 0:width].astype(np.float32)
    xs, ys = (xs + 0.5) / width, (ys + 0.5) / height
    out = np.zeros((height, width, 4), np.float32)
    weight = np.zeros((height, width), np.float32)
    for n in nodes:
        d = np.hypot((xs - n["x"]) * aspect, ys - n["y"]) / max(n["r"], 0.01)
        w = np.clip(1 - d * d, 0, 1) ** 2 * n.get("s", 1.0)
        out[..., 2] = 1 - (1 - out[..., 2]) * (1 - np.clip(w * 1.3, 0, 1))
        out[..., 0] += w * n.get("dx", 0.0)
        out[..., 1] += w * n.get("dy", 0.0)
        weight += w
    out[..., :2] /= np.maximum(weight, 1e-4)[..., None]
    return out


def warp_texture(gpu, strokes, size):
    aspect = size[0] / size[1]
    key = ("warp", json.dumps(strokes), round(aspect, 3))
    hit = gpu.uploads.get(key)
    if hit:
        gpu.uploads.move_to_end(key)
        return hit[1]
    return gpu.upload(_warp_growing(strokes, aspect), key, keep=key)


_last_warp = {}              # aspect -> (strokes, displacement): painting only adds strokes


def _warp_growing(strokes, aspect):
    before = _last_warp.get(round(aspect, 3))
    if before and len(before[0]) <= len(strokes) and strokes[:len(before[0])] == before[0]:
        disp = build_warp(strokes[len(before[0]):], aspect, base=before[1].copy())
    else:
        disp = build_warp(strokes, aspect)
    _last_warp[round(aspect, 3)] = (list(strokes), disp)
    return disp


def build_warp(strokes, aspect, height=360, base=None):
    """Liquify strokes as a displacement: the output at uv shows the input at uv + this."""
    width = max(8, int(height * aspect))
    disp = np.zeros((height, width, 4), np.float32) if base is None else base
    for s in strokes:
        r = max(s["r"], 0.005)
        x0, x1 = max(0, int((s["x"] - r / aspect) * width)), min(width, int((s["x"] + r / aspect) * width) + 2)
        y0, y1 = max(0, int((s["y"] - r) * height)), min(height, int((s["y"] + r) * height) + 2)
        if x0 >= x1 or y0 >= y1:
            continue
        ys, xs = np.mgrid[y0:y1, x0:x1].astype(np.float32)
        px = ((xs + 0.5) / width - s["x"]) * aspect
        py = (ys + 0.5) / height - s["y"]
        w = np.clip(1 - (px * px + py * py) / (r * r), 0, 1) ** 2 * s.get("s", 1.0)
        box = disp[y0:y1, x0:x1]
        tool = s["tool"]
        if tool == "push":
            box[..., 0] -= s["dx"] * w
            box[..., 1] -= s["dy"] * w
        elif tool in ("twirl_left", "twirl_right"):
            a = w * (1.2 if tool == "twirl_left" else -1.2) * 0.35
            box[..., 0] += (np.cos(a) * px - np.sin(a) * py - px) / aspect
            box[..., 1] += np.sin(a) * px + np.cos(a) * py - py
        elif tool in ("bloat", "pinch"):
            k = w * (-0.18 if tool == "bloat" else 0.18)
            box[..., 0] += px * k / aspect
            box[..., 1] += py * k
        elif tool == "restore":
            box[..., :2] *= 1 - np.clip(w * 0.8, 0, 1)[..., None]
    return disp


def apply_shader(gpu, effect, image, values, ctx, target=None):
    """Runs a shader effect on a texture and returns a new pooled texture."""
    uniforms = {"u_res": (float(image.size[0]), float(image.size[1])), "u_time": float(ctx.time),
                "u_scale": float(ctx.scale)}
    textures = {"u_original": image}
    has_field = 0
    for p in effect.params:
        if p.id in ("strength", "react"):
            continue
        value = values[p.id]
        if p.type == "field":
            if value:
                textures["u_field"], has_field = field_texture(gpu, value, image.size), 1
        elif p.type == "warp":
            textures["u_warp"] = warp_texture(gpu, value, image.size)
        elif p.type == "color":
            uniforms[f"p_{p.id}"] = tuple(((value >> s) & 255) / 255 for s in (16, 8, 0))
        else:
            uniforms[f"p_{p.id}"] = float(value) if p.type == "float" else int(value)
        if p.integrate:
            uniforms[f"t_{p.id}"] = float(ctx.integrate(p.id))
    uniforms["u_has_field"] = has_field
    if effect.audio and ctx.listen:
        heard = ctx.listen()
        for name, value in heard.at(ctx.when).items():
            uniforms[f"u_{name}"] = value
        textures["u_audio"] = gpu.upload(heard.picture(ctx.when), "audio")
    current = image
    for i in range(effect.passes):
        output = gpu.acquire(image.size)
        gpu.draw(effect.shader, output, {**uniforms, "u_pass": i}, {**textures, "u_image": current})
        if current is not image:
            gpu.free(current)
        current = output
    return current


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
        """An RGB array. size=(w, h) renders a smaller preview. live={layer: mask} while painting."""
        size = size or project.size
        gpu = gpus.get()
        try:
            return gpu.read(self.render_texture(gpu, project, t, size, live))
        finally:
            gpu.end_frame()

    def render_texture(self, gpu, project, t, size, live=None):
        heard = []

        def listen():
            if not heard:
                heard.append(analysis.for_project(project))
            return heard[0]

        composed = getattr(project.source, "render_texture", None)
        if composed:
            out = composed(gpu, t, size)
        else:
            out = gpu.temporary(project.source.frame(t, size))
        scale = size[0] / project.size[0]
        self.errors = dict(getattr(project.source, "errors", {}))   # missing files and such
        modifiers = {}                     # effect -> the effects applied onto it
        for layer in project.layers:
            for uid in layer.targets:
                modifiers.setdefault(uid, []).append(layer)

        def stage(layer, image, seen, free):
            """The picture after this effect and everything that is applied onto it."""
            if not layer.enabled or not layer.active_range(t):
                return image
            effect = self.effects.get(layer.effect_id)
            if effect is None:
                self.errors[layer.name] = "effect folder is missing"
                return image
            mine = [m for m in modifiers.get(layer.uid, [])
                    if m not in seen and m.enabled and m.active_range(t)]
            try:
                made = self.apply_layer(gpu, layer, effect, image, t, scale, size, live, listen,
                                        free=free and not mine)
            except Exception as e:
                self.errors[layer.name] = str(e)
                return image
            for other in mine:
                if made is image:          # nothing was added, so there is nothing to change
                    break
                changed = stage(other, made, seen | {other}, False)
                if changed is made:
                    continue
                uniforms = {"u_how": int(other.how), "u_res": (float(size[0]), float(size[1]))}
                textures = {"u_before": image, "u_made": made, "u_changed": changed}
                if other.how == 0:          # before + (change of picture with it - change without it)
                    textures["u_plain"] = stage(other, image, seen | {other}, False)
                made = gpu.draw(gpus.ONTO, gpu.acquire(size), uniforms, textures)
            return made

        for layer in project.layers:
            if not layer.targets:
                out = stage(layer, out, {layer}, True)
        return out

    def apply_layer(self, gpu, layer, effect, image, t, scale, size, live, listen=None,
                    free=True):
        values = {p.id: layer.value(p, t) for p in effect.params}
        strength = values.pop("strength")
        react = values.pop("react", 0)
        if react and listen and strength > 0:
            name = ("level", "bass", "mid", "treble", "beat")[react - 1]
            strength *= 0.1 + 0.9 * listen().at(t)[name]
        if strength <= 0:
            return image
        mask = live[layer] if live and layer in live else layer.mask_at(t)
        ctx = Context(layer, effect, t, scale, listen)
        if effect.shader:
            result = apply_shader(gpu, effect, image, values, ctx)
        else:                       # a Python effect works on the pixels in main memory
            pixels = gpu.read(image)
            output = effect.apply(pixels.copy(), values, ctx)
            if output.shape != pixels.shape or output.dtype != np.uint8:
                raise ValueError("apply() must return an image of the same size and type")
            result = gpu.temporary(output)
        if mask is None and strength >= 1:
            if free:
                gpu.free(image)
            return result
        uniforms = {"u_strength": float(strength), "u_masked": 0}
        textures = {"u_base": image, "u_effect": result}
        if mask is not None:
            uniforms["u_masked"] = 1
            textures["u_mask"] = gpu.upload(self.scaled_mask(mask, size), ("mask", id(mask), size), keep=mask)
        mixed = gpu.draw(gpus.MIX, gpu.acquire(size), uniforms, textures)
        gpu.free(result)
        if free:
            gpu.free(image)
        return mixed
