import cv2
import numpy as np


def sprites(image, p, ctx, seed):
    """Stable random particles: positions, depth and phase."""
    rng = np.random.default_rng(seed)
    return rng.random((int(p["count"]), 4))


def apply(image, p, ctx):
    h, w = image.shape[:2]
    layer = np.zeros_like(image)
    t = ctx.integrate("speed") * 2 * np.pi
    for x, y, depth, phase in sprites(image, p, ctx, 53):
        a = phase * 6.28
        px = int(np.mod(x + 0.05 * np.sin(t * (1 + depth) + a), 1) * w)
        py = int(np.mod(y + 0.05 * np.cos(t * (0.7 + phase) + a * 2), 1) * h)
        k = 0.5 + 0.5 * np.sin(t * 6 * (0.5 + depth) + a)
        cv2.circle(layer, (px, py), max(1, int(p["size"] * ctx.scale)),
                   (int(220 * k), int(255 * k), int(90 * k)), -1, cv2.LINE_AA)
    halo = cv2.GaussianBlur(layer, (0, 0), max(0.5, p["size"] * 2 * ctx.scale))
    return cv2.add(image, cv2.addWeighted(layer, 1, halo, 2.5, 0))
