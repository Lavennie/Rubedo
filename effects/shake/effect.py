import cv2
import numpy as np


def apply(image, p, ctx):
    h, w = image.shape[:2]
    t = ctx.integrate("speed")
    n = lambda k: np.sin(t * k) + 0.5 * np.sin(t * k * 2.3 + k)
    m = cv2.getRotationMatrix2D((w / 2, h / 2), p["rotate"] * n(1.7) / 1.5, 1.04)
    m[0, 2] += p["amount"] * ctx.scale * n(2.9) / 1.5
    m[1, 2] += p["amount"] * ctx.scale * n(3.7) / 1.5
    return cv2.warpAffine(image, m, (w, h), borderMode=cv2.BORDER_REFLECT)
