import numpy as np


def apply(a, b, t, p):
    h, w = a.shape[:2]
    d = p["direction"]
    ramp = (np.arange(w) + 0.5) / w if d < 2 else (np.arange(h) + 0.5) / h
    if d in (1, 3):
        ramp = 1 - ramp
    soft = max(p["softness"], 1e-3)
    m = np.clip((t * (1 + soft) - ramp) / soft, 0, 1).astype(np.float32)
    m = m[None, :, None] if d < 2 else m[:, None, None]
    return (b * m + a * (1 - m) + 0.5).astype(np.uint8)
