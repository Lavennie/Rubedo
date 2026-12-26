import numpy as np


def apply(a, b, t, p):
    h, w = a.shape[:2]
    rng = np.random.default_rng(int(t * 24) + 1)
    power = (1 - abs(t * 2 - 1)) * p["amount"]
    out = (a if t < 0.5 else b).copy()
    other = b if t < 0.5 else a
    for _ in range(int(14 * power) + (1 if power > 0 else 0)):
        top = rng.integers(0, h)
        band = slice(top, min(h, top + int(rng.integers(2, max(3, h // 8)))))
        shift = int(rng.uniform(-0.15, 0.15) * w * power)
        source = other if rng.random() < 0.3 else out
        out[band] = np.roll(source[band], shift, axis=1)
    split = int(w * 0.02 * power)
    if split:
        out[..., 0] = np.roll(out[..., 0], split, axis=1)
        out[..., 2] = np.roll(out[..., 2], -split, axis=1)
        out[..., :3] = np.minimum(out[..., :3], out[..., 3:])
    return out
