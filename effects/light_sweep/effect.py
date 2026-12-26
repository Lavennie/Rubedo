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
    a = np.radians(p["angle"])
    pos = (x / w - 0.5) * np.cos(a) + (y / h - 0.5) * np.sin(a)
    centre = np.mod(ctx.integrate("speed") + 0.2, 1) * 2 - 1
    band = np.exp(-((pos - centre) / p["width"]) ** 2) * p["intensity"] * 255
    return np.clip(image + band[..., None], 0, 255).astype(np.uint8)
