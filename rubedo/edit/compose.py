"""Draws the timeline at a moment in time, on the graphics card."""
import os
from collections import OrderedDict

import numpy as np
from PySide6.QtCore import Qt, QPointF
from PySide6.QtGui import (QImage, QImageReader, QPainter, QPainterPath, QPen, QColor, QFont,
                           QFontMetricsF)

from .. import gpu as gpus
from ..media import VideoSource
from . import transitions as transition_plugins
from .model import TEXT_STYLE, covering, covered, shared_transition

MAX_DECODERS = 8


def read_picture(path):
    """Loads an image as RGB, or RGBA when it has see-through parts."""
    reader = QImageReader(str(path))
    reader.setAutoTransform(True)
    image = reader.read()
    if image.isNull():
        raise ValueError(reader.errorString())
    image = image.convertToFormat(QImage.Format_RGBA8888)
    data = np.frombuffer(image.constBits(), np.uint8).reshape(image.height(), image.bytesPerLine())
    rgba = data[:, :image.width() * 4].reshape(image.height(), image.width(), 4).copy()
    return rgba[..., :3].copy() if rgba[..., 3].min() == 255 else rgba


PLACE = """#version 330
uniform sampler2D u_media;
uniform vec2 u_res, u_center, u_extent;
uniform float u_angle, u_opacity;
uniform int u_premultiplied;
in vec2 v_uv; out vec4 f_color;
void main() {
    vec2 d = v_uv * u_res - u_center;
    float c = cos(u_angle), s = sin(u_angle);
    vec2 uv = vec2(c * d.x + s * d.y, -s * d.x + c * d.y) / u_extent + 0.5;
    vec2 edge = min(uv, 1.0 - uv) * u_extent;
    float cover = clamp(edge.x + 0.5, 0.0, 1.0) * clamp(edge.y + 0.5, 0.0, 1.0);
    vec4 m = texture(u_media, clamp(uv, 0.0, 1.0));
    if (u_premultiplied == 0) m.rgb *= m.a;
    f_color = m * cover * u_opacity;
}
"""
COPY = """#version 330
uniform sampler2D u_layer;
in vec2 v_uv; out vec4 f_color;
void main() { f_color = texture(u_layer, v_uv); }
"""


class Composer:
    """The picture source of a project: renders its timeline."""
    path = None

    def __init__(self, project, transitions=None):
        self.project = project
        self.transitions = transition_plugins.discover()[0] if transitions is None else transitions
        self.errors = {}
        self._videos = OrderedDict()
        self._text = OrderedDict()

    @property
    def size(self):
        return self.project.timeline.size

    def clone(self, project):
        return Composer(project, self.transitions)

    # -- media -------------------------------------------------------------------
    def _video(self, clip):
        key = (clip.path, clip.uid)
        source = self._videos.get(key)
        if source is None:
            source = VideoSource(clip.path)
            self._videos[key] = source
            while len(self._videos) > MAX_DECODERS:
                self._videos.popitem(last=False)
        self._videos.move_to_end(key)
        return source

    def _media(self, gpu, clip, local, size):
        """(texture, width, height, premultiplied) of what the clip shows."""
        if clip.children:
            canvas = gpu.filled(size, (0, 0, 0, 0))
            self._lane(gpu, None, clip.children, clip.source_time(local), size, canvas)
            return canvas.tex, *self.size, 1
        if clip.kind == "image":
            image = clip.image
            tex = gpu.upload(image, ("image", id(image)), keep=image, mipmaps=True)
            return tex, image.shape[1], image.shape[0], 0
        if not os.path.isfile(clip.path):
            raise FileNotFoundError(f"Missing file: {clip.path}")
        frame = self._video(clip).frame(max(0.0, clip.source_time(local)))
        tex = gpu.upload(frame, ("video", clip.uid), mipmaps=True)
        return tex, frame.shape[1], frame.shape[0], 0

    def _place(self, gpu, tex, size, center, extent, angle, opacity, premultiplied):
        layer = gpu.filled(size, (0, 0, 0, 0))
        gpu.draw(PLACE, layer, {"u_res": (float(size[0]), float(size[1])), "u_center": center,
                                "u_extent": extent, "u_angle": float(np.radians(angle)),
                                "u_opacity": float(opacity), "u_premultiplied": premultiplied},
                 {"u_media": tex})
        return layer

    # -- one clip ------------------------------------------------------------------
    def layer(self, gpu, track, clip, local, size):
        """The clip as a canvas-sized premultiplied texture, or None when nothing is visible."""
        if local > clip.duration:           # held beyond its end, during a transition
            opacity = clip.value("opacity", clip.duration) / 100
        else:
            opacity = clip.value("opacity", local) / 100 * clip.fade(local)
        scale = clip.value("scale", local) / 100
        if opacity <= 0 or scale <= 0:
            return None
        cw, ch = self.project.timeline.size
        out_w, out_h = size
        sx, sy = out_w / cw, out_h / ch
        x, y = clip.value("x", local), clip.value("y", local)
        angle = clip.value("rotation", local)
        if clip.kind == "text" and not clip.children:
            if not clip.text.strip():
                return None
            style = self.text_style(track, clip)
            if track is not None and track.kind == "lyrics" and track.singers:
                y += track.singers[min(clip.lane, len(track.singers) - 1)]["y"]
            image = self.text_image(clip.text, style, sy)
            tex = gpu.upload(image, ("text", id(image)), keep=image)
            extent = (image.shape[1] * scale, image.shape[0] * scale)
            center = (out_w / 2 + x / 100 * out_w, out_h / 2 + y / 100 * out_h)
            return self._place(gpu, tex, size, center, extent, angle, opacity, 1)
        tex, mw, mh, premultiplied = self._media(gpu, clip, local, size)
        if clip.fit == "fit":
            fx = fy = min(cw / mw, ch / mh)
        elif clip.fit == "fill":
            fx = fy = max(cw / mw, ch / mh)
        elif clip.fit == "stretch":
            fx, fy = cw / mw, ch / mh
        else:
            fx = fy = 1.0
        extent = (mw * fx * scale * sx, mh * fy * scale * sy)
        center = (out_w / 2 + x / 100 * out_w, out_h / 2 + y / 100 * out_h)
        return self._place(gpu, tex, size, center, extent, angle, opacity, premultiplied)

    def bounds(self, track, clip, local):
        """Where a clip sits: (centre, size) as fractions of the canvas, and its angle."""
        cw, ch = self.project.timeline.size
        x, y = clip.value("x", local), clip.value("y", local)
        scale = clip.value("scale", local) / 100
        angle = clip.value("rotation", local)
        if clip.kind == "text" and not clip.children:
            if track is not None and track.kind == "lyrics" and track.singers:
                y += track.singers[min(clip.lane, len(track.singers) - 1)]["y"]
            if not clip.text.strip():
                return None
            image = self.text_image(clip.text, self.text_style(track, clip), 1.0)
            w, h = image.shape[1] * scale, image.shape[0] * scale
        else:
            if clip.children:
                mw, mh = cw, ch
            elif clip.kind == "image":
                mh, mw = clip.image.shape[:2]
            else:
                mw, mh = self._video(clip).size
            fx, fy = {"fit": (min(cw / mw, ch / mh),) * 2, "fill": (max(cw / mw, ch / mh),) * 2,
                      "stretch": (cw / mw, ch / mh)}.get(clip.fit, (1.0, 1.0))
            w, h = mw * fx * scale, mh * fy * scale
        return (0.5 + x / 100, 0.5 + y / 100), (w / cw, h / ch), angle

    def text_style(self, track, clip):
        style = dict(TEXT_STYLE)
        if track is not None and track.kind == "lyrics":
            style.update(track.style)
            if track.singers:
                style["color"] = track.singers[min(clip.lane, len(track.singers) - 1)]["color"]
        style.update(clip.style)
        return style

    def text_image(self, text, style, output_scale):
        canvas = self.project.timeline.size
        key = (text, tuple(sorted(style.items())), round(output_scale, 5), canvas)
        image = self._text.get(key)
        if image is None:
            image = self._text[key] = draw_text(text, style, output_scale, canvas)
            while len(self._text) > 48:
                self._text.popitem(last=False)
        self._text.move_to_end(key)
        return image

    # -- transitions -------------------------------------------------------------------
    def blend(self, gpu, name, params, old, new, progress, size, label):
        effect = self.transitions.get(name)
        if effect is None:
            self.errors[label] = f"transition '{name}' is missing"
            return new if progress >= 0.5 else old
        old = old or gpu.filled(size, (0, 0, 0, 0))
        new = new or gpu.filled(size, (0, 0, 0, 0))
        out = gpu.acquire(size)
        progress = float(min(1.0, max(0.0, progress)))
        values = effect.values(params)
        if effect.shader:
            uniforms = {"u_res": (float(size[0]), float(size[1])), "u_progress": progress}
            for p in effect.params:
                v = values[p.id]
                if p.type == "color":
                    uniforms[f"p_{p.id}"] = tuple(((v >> s) & 255) / 255 for s in (16, 8, 0))
                else:
                    uniforms[f"p_{p.id}"] = float(v) if p.type == "float" else int(v)
            gpu.draw(effect.shader, out, uniforms, {"u_from": old, "u_to": new})
        else:
            a, b = gpu.read(old, 4), gpu.read(new, 4)
            result = effect.apply(a, b, progress, values)
            if result.shape != a.shape or result.dtype != np.uint8:
                raise ValueError("apply() must return an RGBA image of the same size")
            out.tex.write(np.ascontiguousarray(result))
        gpu.free(old, new)
        return out

    # -- a row of clips and the whole picture ---------------------------------------------
    def _lane(self, gpu, track, clips, t, size, target):
        """Draws the clips of one lane that are visible at t over the target."""
        active = sorted((c for c in clips if c.start - 1e-6 <= t < c.end - 1e-6), key=lambda c: c.start)
        if not active:
            return
        fps = self.project.fps
        try:
            if len(active) >= 2:            # covering each other: blend across the covered time
                a, b = active[-2], active[-1]
                shared = max(1e-6, min(a.end, b.end) - b.start)
                old = self.layer(gpu, track, a, t - a.start, size)
                new = self.layer(gpu, track, b, t - b.start, size)
                name, values = shared_transition(a, b)
                out = self.blend(gpu, name, values, old, new, (t - b.start) / shared, size,
                                 b.name or b.kind)
            else:
                clip = active[0]
                local = max(0.0, t - clip.start)
                out = self.layer(gpu, track, clip, local, size)
                length = min(clip.transition_len, clip.duration)
                left = clip.duration - local
                leaving = min(clip.transition_out_len, clip.duration)
                # a side that another clip covers has its transition there, not here as well
                if clip.transition and length > 0 and local < length and not covered(clips, clip):
                    before = next((c for c in clips if c is not clip
                                   and abs(c.end - clip.start) <= 1.5 / fps), None)
                    old = self.layer(gpu, track, before, before.duration + local, size) if before else None
                    out = self.blend(gpu, clip.transition, clip.transition_params, old, out,
                                     local / length, size, clip.name or clip.kind)
                elif clip.transition_out and leaving > 0 and left < leaving and not covering(clips, clip):
                    out = self.blend(gpu, clip.transition_out, clip.transition_out_params, out, None,
                                     1 - left / leaving, size, clip.name or clip.kind)
        except Exception as e:
            self.errors[active[-1].name or active[-1].kind] = str(e)
            return
        if out is not None:
            gpu.draw(COPY, target, textures={"u_layer": out}, blend=True)
            gpu.free(out)

    def render_texture(self, gpu, t, size):
        tl = self.project.timeline
        t = max(0.0, min(t, self.project.duration - 1e-4))
        self.errors = {}
        color = QColor(tl.background)
        out = gpu.filled(size, (color.redF(), color.greenF(), color.blueF(), 1.0))
        for track in reversed(tl.tracks):
            if track.hidden or track.kind == "audio":
                continue
            for lane in range(track.lanes()):
                clips = [c for c in track.clips if c.lane == lane]
                self._lane(gpu, track, clips, t, size, out)
        return out

    def frame(self, t, size=None):
        gpu = gpus.get()
        try:
            return gpu.read(self.render_texture(gpu, t, size or self.size))
        finally:
            gpu.end_frame()


def wrap_lines(text, metrics, width):
    lines = []
    for paragraph in text.split("\n"):
        line = ""
        for word in paragraph.split(" "):
            candidate = f"{line} {word}" if line else word
            if line and metrics.horizontalAdvance(candidate) > width:
                lines.append(line)
                line = word
            else:
                line = candidate
        lines.append(line)
    return lines


def draw_text(text, style, output_scale, canvas):
    """Premultiplied RGBA picture of just the text (and its box), centred."""
    font = QFont(style["font"]) if style["font"] else QFont()
    pixels = max(2.0, style["size"] / 100 * canvas[1])
    font.setPixelSize(int(round(pixels)))
    font.setBold(bool(style["bold"]))
    font.setItalic(bool(style["italic"]))
    metrics = QFontMetricsF(font)
    lines = wrap_lines(text, metrics, canvas[0] * 0.92)
    height = metrics.lineSpacing() * len(lines)
    widest = max(metrics.horizontalAdvance(line) for line in lines)
    pad = pixels * 0.3
    outline = style["outline"] / 100 * pixels
    margin = pad + outline + pixels * 0.2
    size = (max(2, min(8192, int((widest + 2 * margin) * output_scale) + 1)),
            max(2, min(8192, int((height + 2 * margin) * output_scale) + 1)))
    image = QImage(size[0], size[1], QImage.Format_RGBA8888_Premultiplied)
    image.fill(Qt.transparent)
    p = QPainter(image)
    p.setRenderHint(QPainter.Antialiasing)
    p.translate(size[0] / 2, size[1] / 2)
    p.scale(output_scale, output_scale)
    if style["box"]:
        p.setPen(Qt.NoPen)
        p.setBrush(QColor(style["box_color"]))
        p.drawRoundedRect(int(-widest / 2 - pad), int(-height / 2 - pad / 2),
                          int(widest + 2 * pad), int(height + pad), pad / 2, pad / 2)
    path = QPainterPath()
    for i, line in enumerate(lines):
        baseline = -height / 2 + i * metrics.lineSpacing() + metrics.ascent()
        path.addText(QPointF(-metrics.horizontalAdvance(line) / 2, baseline), font, line)
    if outline > 0:
        p.strokePath(path, QPen(QColor(style["outline_color"]), outline * 2, Qt.SolidLine,
                                Qt.RoundCap, Qt.RoundJoin))
    p.fillPath(path, QColor(style["color"]))
    p.end()
    data = np.frombuffer(image.constBits(), np.uint8).reshape(size[1], image.bytesPerLine())
    return data[:, :size[0] * 4].reshape(size[1], size[0], 4).copy()
