"""Draws the timeline at a moment in time. Layers are premultiplied: (rgb, alpha or None)."""
import os
from collections import OrderedDict

import cv2
import numpy as np
from PySide6.QtCore import Qt, QPointF
from PySide6.QtGui import (QImage, QImageReader, QPainter, QPainterPath, QPen, QColor, QFont,
                           QFontMetricsF)

from ..media import VideoSource
from . import transitions as transition_plugins
from .model import TEXT_STYLE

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


def _times(rgb, alpha):
    """rgb * alpha / 255 for a one-channel alpha."""
    return cv2.multiply(rgb, cv2.merge([alpha] * rgb.shape[2]), scale=1 / 255)


class Composer:
    """The picture source of a project: renders its timeline."""
    path = None

    def __init__(self, project, transitions=None):
        self.project = project
        self.transitions = transition_plugins.discover()[0] if transitions is None else transitions
        self.errors = {}
        self._videos = OrderedDict()
        self._small = OrderedDict()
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

    def _frame(self, clip, local):
        if clip.kind == "image":
            return clip.image
        if not os.path.isfile(clip.path):
            raise FileNotFoundError(f"Missing file: {clip.path}")
        source = self._video(clip)
        return source.frame(max(0.0, clip.source_time(local)))

    def _scaled(self, image, size, still):
        if not still:
            return cv2.resize(image, size, interpolation=cv2.INTER_AREA)
        key = (id(image), size)
        hit = self._small.get(key)
        if hit is None or hit[0] is not image:
            hit = self._small[key] = (image, cv2.resize(image, size, interpolation=cv2.INTER_AREA))
            while len(self._small) > 16:
                self._small.popitem(last=False)
        return hit[1]

    # -- one clip ------------------------------------------------------------------
    def layer(self, track, clip, local, size):
        """The clip as a canvas-sized layer, or None when nothing is visible."""
        if local > clip.duration:           # held beyond its end, during a transition
            opacity = clip.value("opacity", clip.duration) / 100
        else:
            opacity = clip.value("opacity", local) / 100 * clip.fade(local)
        if opacity <= 0:
            return None
        if clip.kind == "text":
            return self._text_layer(track, clip, local, size, opacity)
        return self._media_layer(clip, local, size, opacity)

    def _media_layer(self, clip, local, size, opacity):
        image = self._frame(clip, local)
        cw, ch = self.project.timeline.size
        out_w, out_h = size
        sx, sy = out_w / cw, out_h / ch
        mh, mw = image.shape[:2]
        if clip.fit == "fit":
            fx = fy = min(cw / mw, ch / mh)
        elif clip.fit == "fill":
            fx = fy = max(cw / mw, ch / mh)
        elif clip.fit == "stretch":
            fx, fy = cw / mw, ch / mh
        else:
            fx = fy = 1.0
        scale = clip.value("scale", local) / 100
        fx, fy = fx * scale * sx, fy * scale * sy      # media pixels -> output pixels
        if fx <= 0 or fy <= 0:
            return None
        x, y = clip.value("x", local) / 100 * out_w, clip.value("y", local) / 100 * out_h
        angle = clip.value("rotation", local)
        width, height = mw * fx, mh * fy
        plain = not angle and not x and not y and abs(width - out_w) < 0.6 and abs(height - out_h) < 0.6
        if plain:
            if (mw, mh) != size:
                image = self._scaled(image, size, clip.kind == "image")
        elif fx < 0.75 or fy < 0.75:      # shrink first, warping alone would alias
            w, h = max(1, round(width)), max(1, round(height))
            image = self._scaled(image, (w, h), clip.kind == "image")
            mw, mh, fx, fy = w, h, width / w, height / h
        rgb, alpha = image[..., :3], image[..., 3] if image.shape[2] == 4 else None
        if not plain:
            c, s = np.cos(np.radians(angle)), np.sin(np.radians(angle))
            linear = np.array([[c * fx, -s * fy], [s * fx, c * fy]])
            middle = np.array([out_w / 2 + x, out_h / 2 + y])
            shift = middle - linear @ np.array([mw / 2, mh / 2]) + linear @ np.array([0.5, 0.5]) - 0.5
            m = np.float32(np.column_stack([linear, shift]))
            rgb = cv2.warpAffine(rgb, m, size, flags=cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
            alpha = cv2.warpAffine(np.full((mh, mw), 255, np.uint8) if alpha is None else alpha,
                                   m, size, flags=cv2.INTER_LINEAR)
        if alpha is None:
            if opacity >= 1:
                return np.ascontiguousarray(rgb), None
            alpha = np.full((out_h, out_w), 255, np.uint8)
        if opacity < 1:
            alpha = cv2.convertScaleAbs(alpha, alpha=opacity)
        alpha = np.ascontiguousarray(alpha)
        return _times(np.ascontiguousarray(rgb), alpha), alpha

    def text_style(self, track, clip):
        style = dict(TEXT_STYLE)
        if track.kind == "lyrics":
            style.update(track.style)
            if track.singers:
                style["color"] = track.singers[min(clip.lane, len(track.singers) - 1)]["color"]
        style.update(clip.style)
        return style

    def _text_layer(self, track, clip, local, size, opacity):
        if not clip.text.strip():
            return None
        cw, ch = self.project.timeline.size
        style = self.text_style(track, clip)
        x, y = clip.value("x", local), clip.value("y", local)
        if track.kind == "lyrics" and track.singers:
            y += track.singers[min(clip.lane, len(track.singers) - 1)]["y"]
        scale, angle = clip.value("scale", local) / 100, clip.value("rotation", local)
        if scale <= 0:
            return None
        key = (clip.text, tuple(sorted(style.items())), x, y, scale, angle, size, (cw, ch))
        image = self._text.get(key)
        if image is None:
            image = self._text[key] = draw_text(clip.text, style, size, size[1] / ch,
                                                (cw, ch), x, y, scale, angle)
            while len(self._text) > 24:
                self._text.popitem(last=False)
        if opacity < 1:
            image = cv2.convertScaleAbs(image, alpha=opacity)
        return np.ascontiguousarray(image[..., :3]), np.ascontiguousarray(image[..., 3])

    # -- the whole picture ------------------------------------------------------------
    def frame(self, t, size=None):
        tl, fps = self.project.timeline, self.project.fps
        size = size or tl.size
        t = max(0.0, min(t, self.project.duration - 1e-4))
        self.errors = {}
        color = QColor(tl.background)
        out = None
        for track in reversed(tl.tracks):
            if track.hidden or track.kind == "audio":
                continue
            for clip in track.clips:
                if not clip.start - 1e-6 <= t < clip.end - 1e-6:
                    continue
                local = max(0.0, t - clip.start)
                try:
                    layer = self.layer(track, clip, local, size)
                    layer = self._transition(track, clip, local, size, layer, fps)
                except Exception as e:
                    self.errors[clip.name or clip.kind] = str(e)
                    continue
                if layer is None:
                    continue
                rgb, alpha = layer
                if alpha is None:
                    out = rgb
                    continue
                if out is None:
                    out = np.full((size[1], size[0], 3), (color.red(), color.green(), color.blue()), np.uint8)
                out = cv2.add(rgb, _times(out, cv2.bitwise_not(alpha)))
        if out is None:
            out = np.full((size[1], size[0], 3), (color.red(), color.green(), color.blue()), np.uint8)
        return out

    def _transition(self, track, clip, local, size, layer, fps):
        effect = self.transitions.get(clip.transition)
        length = min(clip.transition_len, clip.duration)
        if effect is None or length <= 0 or local >= length:
            if clip.transition and effect is None:
                self.errors[clip.name or clip.kind] = f"transition '{clip.transition}' is missing"
            return layer
        before = track.previous(clip, 1.5 / fps)
        old = self.layer(track, before, before.duration + local, size) if before else None
        result = effect.apply(_rgba(old, size), _rgba(layer, size), local / length,
                              effect.values(clip.transition_params))
        if result.shape != (size[1], size[0], 4) or result.dtype != np.uint8:
            raise ValueError("apply() must return an RGBA image of the same size")
        return np.ascontiguousarray(result[..., :3]), np.ascontiguousarray(result[..., 3])


def _rgba(layer, size):
    out = np.zeros((size[1], size[0], 4), np.uint8)
    if layer:
        out[..., :3] = layer[0]
        out[..., 3] = 255 if layer[1] is None else layer[1]
    return out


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


def draw_text(text, style, size, scale_to_output, canvas, x, y, scale, angle):
    """Premultiplied RGBA picture of the text on an empty canvas."""
    image = QImage(size[0], size[1], QImage.Format_RGBA8888_Premultiplied)
    image.fill(Qt.transparent)
    p = QPainter(image)
    p.setRenderHint(QPainter.Antialiasing)
    font = QFont(style["font"]) if style["font"] else QFont()
    pixels = max(2.0, style["size"] / 100 * canvas[1])
    font.setPixelSize(int(round(pixels)))
    font.setBold(bool(style["bold"]))
    font.setItalic(bool(style["italic"]))
    metrics = QFontMetricsF(font)
    lines = wrap_lines(text, metrics, canvas[0] * 0.92)
    p.translate(size[0] / 2 + x / 100 * size[0], size[1] / 2 + y / 100 * size[1])
    p.rotate(angle)
    p.scale(scale * scale_to_output, scale * scale_to_output)
    height = metrics.lineSpacing() * len(lines)
    widest = max(metrics.horizontalAdvance(line) for line in lines)
    if style["box"]:
        pad = pixels * 0.3
        p.setPen(Qt.NoPen)
        p.setBrush(QColor(style["box_color"]))
        p.drawRoundedRect(int(-widest / 2 - pad), int(-height / 2 - pad / 2),
                          int(widest + 2 * pad), int(height + pad), pad / 2, pad / 2)
    path = QPainterPath()
    for i, line in enumerate(lines):
        baseline = -height / 2 + i * metrics.lineSpacing() + metrics.ascent()
        path.addText(QPointF(-metrics.horizontalAdvance(line) / 2, baseline), font, line)
    outline = style["outline"] / 100 * pixels
    if outline > 0:
        p.strokePath(path, QPen(QColor(style["outline_color"]), outline * 2, Qt.SolidLine,
                                Qt.RoundCap, Qt.RoundJoin))
    p.fillPath(path, QColor(style["color"]))
    p.end()
    data = np.frombuffer(image.constBits(), np.uint8).reshape(size[1], image.bytesPerLine())
    return data[:, :size[0] * 4].reshape(size[1], size[0], 4).copy()
