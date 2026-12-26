import cv2
import numpy as np


def apply(image, p, ctx):
    h, w = image.shape[:2]
    beat = np.exp(-5 * np.mod(ctx.integrate("bpm") / 60, 1))
    m = cv2.getRotationMatrix2D((w / 2, h / 2), 0, 1 + p["zoom"] * beat)
    out = cv2.warpAffine(image, m, (w, h), borderMode=cv2.BORDER_REFLECT)
    return cv2.addWeighted(out, 1, np.full_like(out, 255), p["flash"] * beat, 0)
