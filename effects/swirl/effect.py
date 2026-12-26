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
    r = np.hypot(dx, dy)
    k = np.clip(1 - r / (p["radius"] * max(w, h) / 2), 0, 1)
    a = np.radians(p["angle"]) * k * k
    return remap(image, cx + dx * np.cos(a) - dy * np.sin(a), cy + dx * np.sin(a) + dy * np.cos(a))
