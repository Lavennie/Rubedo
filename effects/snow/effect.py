import cv2
import numpy as np


def sprites(image, p, ctx, seed):
    """Stable random particles: positions, depth and phase."""
    rng = np.random.default_rng(seed)
    return rng.random((int(p["count"]), 4))


def apply(image, p, ctx):
    h, w = image.shape[:2]
    layer = np.zeros_like(image)
    t, drift = ctx.integrate("speed"), ctx.integrate("wind")
    for x, y, depth, phase in sprites(image, p, ctx, 11):
        near = 0.4 + 0.6 * depth
        px = int(np.mod(x + drift * near + 0.01 * np.sin(phase * 7 + t * 20), 1) * w)
        py = int(np.mod(y + t * near, 1) * h)
        r = max(1, int(p["size"] * ctx.scale * near))
        cv2.circle(layer, (px, py), r, (int(255 * near),) * 3, -1, cv2.LINE_AA)
    return cv2.add(image, layer)
