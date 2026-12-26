import cv2
import numpy as np


def apply(image, p, ctx):
    h, w = image.shape[:2]
    ycc = cv2.cvtColor(image, cv2.COLOR_RGB2YCrCb)
    d = max(1, int(p["bleed"] * ctx.scale))
    ycc[..., 1:] = np.roll(cv2.blur(ycc[..., 1:], (d * 2 + 1, 1)), d // 2, axis=1)
    out = cv2.cvtColor(ycc, cv2.COLOR_YCrCb2RGB)
    rng = np.random.default_rng(int(ctx.time * 24) + 3)
    x, y = np.meshgrid(np.arange(w, dtype=np.float32), np.arange(h, dtype=np.float32))
    x = x + p["wobble"] * ctx.scale * np.sin(y / max(2.0, 9 * ctx.scale) + ctx.time * 9)
    out = cv2.remap(out, x.astype(np.float32), y, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)
    lines = rng.random((h, 1)).astype(np.float32)
    lines = (lines > 0.985) * 120 + (lines - 0.5) * 40
    return np.clip(out + (lines * p["noise"])[..., None], 0, 255).astype(np.uint8)
