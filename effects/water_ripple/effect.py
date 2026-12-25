import cv2
import numpy as np


def apply(image, p, ctx):
    h, w = image.shape[:2]
    amp = p["amplitude"] * ctx.scale
    k = 2 * np.pi / (p["wavelength"] * ctx.scale)
    phase = 2 * np.pi * ctx.integrate("speed")
    x, y = np.meshgrid(np.arange(w, dtype=np.float32), np.arange(h, dtype=np.float32))
    if p["style"] == 0:
        dx = amp * np.sin(y * k - phase)
        dy = amp * np.sin(x * k * 0.8 - phase)
    else:
        rx = x - p["center_x"] * (w - 1)
        ry = y - p["center_y"] * (h - 1)
        r = np.hypot(rx, ry)
        push = amp * np.sin(r * k - phase) / np.maximum(r, 1)
        push *= np.minimum(r * k, 1)           # calm in the very center
        dx, dy = rx * push, ry * push
    return cv2.remap(image, (x + dx).astype(np.float32), (y + dy).astype(np.float32),
                     cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)
