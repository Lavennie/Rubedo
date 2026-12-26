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
    cx, cy = p["center_x"] * w, p["center_y"] * h
    dx, dy = x - cx, y - cy
    k = np.clip(1 - np.hypot(dx, dy) / (p["radius"] * max(w, h) / 2), 0, 1)
    f = 1 - p["amount"] * k * k
    return remap(image, cx + dx * f, cy + dy * f)
