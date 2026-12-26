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
    k = 2 * np.pi / max(2.0, p["size"] * ctx.scale)
    t = ctx.integrate("speed") * 2 * np.pi
    a = p["amount"] * ctx.scale
    dx = a * np.sin(y * k + t) * np.sin(x * k * 0.37 + t * 0.7)
    dy = a * 0.5 * np.sin(x * k * 0.8 - t) * np.sin(y * k * 0.51 + t)
    return remap(image, x + dx, y + dy)
