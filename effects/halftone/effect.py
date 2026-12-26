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
    s = max(3.0, p["size"] * ctx.scale)
    small = cv2.resize(image, (max(1, int(w / s)), max(1, int(h / s))), interpolation=cv2.INTER_AREA)
    color = cv2.resize(small, (w, h), interpolation=cv2.INTER_NEAREST).astype(np.float32)
    lum = color.max(axis=2) / 255
    dist = np.hypot(np.mod(x, s) - s / 2, np.mod(y, s) - s / 2)
    dot = np.clip(np.sqrt(lum) * s * 0.7 - dist + 0.5, 0, 1)
    return (color * dot[..., None]).astype(np.uint8)
