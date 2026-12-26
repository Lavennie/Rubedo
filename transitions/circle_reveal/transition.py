import numpy as np


def apply(a, b, t, p):
    h, w = a.shape[:2]
    ys, xs = np.ogrid[:h, :w]
    dist = np.hypot(xs - w / 2, ys - h / 2) / np.hypot(w / 2, h / 2)
    soft = max(p["softness"], 2.0 / max(w, h))
    m = np.clip((t * (1 + soft) - dist) / soft, 0, 1).astype(np.float32)[..., None]
    return (b * m + a * (1 - m) + 0.5).astype(np.uint8)
