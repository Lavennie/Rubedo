import numpy as np


def apply(a, b, t, p):
    """The new picture runs down over the old one in slimy drips."""
    h, w = a.shape[:2]
    n = p["drips"]
    rng = np.random.default_rng(11)
    x = np.linspace(0, n, w, endpoint=False)
    cell = x.astype(int)
    u = (x - cell) * 2 - 1
    length = rng.uniform(0.0, 0.45, n)[cell]
    wave = 0.04 * np.sin(x * 2.3) + 0.03 * np.sin(x * 5.1 + 1)
    edge = t * 1.55 - 0.05 + wave - 0.45 + length * np.sqrt(np.clip(1 - u * u, 0, 1)) - 0.02
    ys = ((np.arange(h) + 0.5) / h)[:, None]
    depth = edge[None, :] - ys                       # > 0 where the new picture already is
    if t >= 0.999:
        return b.copy()
    out = np.where((depth > 0)[..., None], b, a)
    if p["tint"] > 0:
        rim = np.clip(1 - np.abs(depth - 0.012) / 0.03, 0, 1) * p["tint"] * (depth > -0.002)
        rim = rim[..., None].astype(np.float32)
        slime = np.array([105, 215, 45, 255], np.float32)
        out = (out * (1 - rim) + slime * rim + 0.5).astype(np.uint8)
    return out
