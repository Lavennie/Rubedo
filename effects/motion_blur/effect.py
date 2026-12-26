import cv2
import numpy as np


def apply(image, p, ctx):
    n = int(p["length"] * ctx.scale) | 1
    if n <= 1:
        return image
    kernel = np.zeros((n, n), np.float32)
    kernel[n // 2] = 1
    m = cv2.getRotationMatrix2D((n // 2, n // 2), p["angle"], 1)
    kernel = cv2.warpAffine(kernel, m, (n, n))
    return cv2.filter2D(image, -1, kernel / max(kernel.sum(), 1e-6))
