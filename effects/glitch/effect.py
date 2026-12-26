import cv2
import numpy as np


def apply(image, p, ctx):
    h, w = image.shape[:2]
    rng = np.random.default_rng(int(ctx.integrate("rate")) + 1)
    out = image.copy()
    for _ in range(int(p["density"] * 30)):
        y = rng.integers(0, h)
        band = slice(y, min(h, y + rng.integers(1, max(2, h // 12))))
        shift = int(rng.uniform(-1, 1) * p["amount"] * ctx.scale)
        channel = rng.integers(0, 4)
        if channel == 3:
            out[band] = np.roll(image[band], shift, axis=1)
        else:
            out[band, :, channel] = np.roll(image[band, :, channel], shift, axis=1)
    return out
