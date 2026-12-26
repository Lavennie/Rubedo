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
    dx, dy = x - w / 2, y - h / 2
    r = np.hypot(dx, dy) / p["zoom"]
    step = 2 * np.pi / p["slices"]
    a = np.mod(np.arctan2(dy, dx), step)
    a = np.minimum(a, step - a) + np.radians(ctx.integrate("spin"))
    return remap(image, w / 2 + r * np.cos(a), h / 2 + r * np.sin(a))
