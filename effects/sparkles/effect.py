import cv2
import numpy as np


def sprites(image, p, ctx, seed):
    """Stable random particles: positions, depth and phase."""
    rng = np.random.default_rng(seed)
    return rng.random((int(p["count"]), 4))


def apply(image, p, ctx):
    h, w = image.shape[:2]
    layer = np.zeros_like(image)
    t = ctx.integrate("speed")
    for x, y, depth, phase in sprites(image, p, ctx, 37):
        k = max(0.0, np.sin((t + phase) * 2 * np.pi)) ** 4
        r = int(p["size"] * ctx.scale * (0.4 + depth) * k)
        if r < 1:
            continue
        c, s = (int(x * w), int(y * h)), (int(255 * k), int(245 * k), int(200 * k))
        cv2.line(layer, (c[0] - r, c[1]), (c[0] + r, c[1]), s, 1, cv2.LINE_AA)
        cv2.line(layer, (c[0], c[1] - r), (c[0], c[1] + r), s, 1, cv2.LINE_AA)
        cv2.circle(layer, c, max(1, r // 4), s, -1, cv2.LINE_AA)
    return cv2.add(image, cv2.add(layer, cv2.GaussianBlur(layer, (0, 0), max(0.5, 3 * ctx.scale))))
