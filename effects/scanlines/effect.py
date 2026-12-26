import cv2
import numpy as np


def grid(image):
    h, w = image.shape[:2]
    x, y = np.meshgrid(np.arange(w, dtype=np.float32), np.arange(h, dtype=np.float32))
    return x, y, w, h


def remap(image, x, y):
    return cv2.remap(image, x.astype(np.float32), y.astype(np.float32), cv2.INTER_LINEAR,
                     borderMode=cv2.BORDER_REFLECT)


def apply(image, p, ctx):
    x, y, w, h = grid(image)
    nx, ny = x / w * 2 - 1, y / h * 2 - 1
    bend = 1 + p["curve"] * (nx * nx + ny * ny)
    out = cv2.remap(image, ((nx * bend + 1) * w / 2).astype(np.float32),
                    ((ny * bend + 1) * h / 2).astype(np.float32), cv2.INTER_LINEAR)
    spacing = max(2.0, p["spacing"] * ctx.scale)
    wave = 0.5 + 0.5 * np.cos(2 * np.pi * (y / spacing + ctx.integrate("roll")))
    return (out * (1 - p["darkness"] * wave)[..., None]).astype(np.uint8)
