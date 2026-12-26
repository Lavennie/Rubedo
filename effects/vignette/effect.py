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
    r = np.hypot((x - w / 2) / (w / 2), (y - h / 2) / (h / 2))
    shade = 1 - p["amount"] * np.clip((r - p["size"]) / 0.6, 0, 1)
    return (image * shade[..., None]).astype(np.uint8)
