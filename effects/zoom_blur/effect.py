import cv2
import numpy as np


def apply(image, p, ctx):
    h, w = image.shape[:2]
    c = (p["center_x"] * w, p["center_y"] * h)
    total = image.astype(np.float32)
    for i in range(1, 8):
        m = cv2.getRotationMatrix2D(c, 0, 1 + p["amount"] * i / 7)
        total += cv2.warpAffine(image, m, (w, h), borderMode=cv2.BORDER_REFLECT)
    return (total / 8 + 0.5).astype(np.uint8)
