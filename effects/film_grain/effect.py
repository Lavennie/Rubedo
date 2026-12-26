import cv2
import numpy as np


def apply(image, p, ctx):
    h, w = image.shape[:2]
    s = max(1.0, p["size"] * ctx.scale)
    rng = np.random.default_rng(int(ctx.time * 30) + 7)
    noise = rng.standard_normal((max(1, int(h / s)), max(1, int(w / s)))).astype(np.float32)
    noise = cv2.resize(noise, (w, h), interpolation=cv2.INTER_NEAREST) * p["amount"] * 60
    return np.clip(image + noise[..., None], 0, 255).astype(np.uint8)
