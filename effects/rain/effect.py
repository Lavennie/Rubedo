import cv2
import numpy as np


def sprites(image, p, ctx, seed):
    """Stable random particles: positions, depth and phase."""
    rng = np.random.default_rng(seed)
    return rng.random((int(p["count"]), 4))


def apply(image, p, ctx):
    h, w = image.shape[:2]
    layer = np.zeros_like(image)
    t, a = ctx.integrate("speed"), np.radians(p["angle"])
    for x, y, depth, _ in sprites(image, p, ctx, 23):
        near = 0.4 + 0.6 * depth
        fall = np.mod(y + t * near, 1.2) - 0.1
        px, py = np.mod(x + fall * np.sin(a) * h / w, 1) * w, fall * h
        ln = p["length"] * ctx.scale * near
        cv2.line(layer, (int(px), int(py)), (int(px - ln * np.sin(a)), int(py - ln * np.cos(a))),
                 (int(130 * near), int(150 * near), int(190 * near)), 1, cv2.LINE_AA)
    return cv2.add(image, layer)
