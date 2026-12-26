import cv2
import numpy as np


def apply(a, b, t, p):
    h, w = a.shape[:2]
    block = max(1, int(round(w * p["block"] / 100)))
    small = np.random.default_rng(7).random((h // block + 1, w // block + 1), np.float32)
    noise = cv2.resize(small, None, fx=block, fy=block, interpolation=cv2.INTER_NEAREST)[:h, :w]
    return np.where((noise < t)[..., None], b, a)
