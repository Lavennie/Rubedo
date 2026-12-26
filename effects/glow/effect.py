import cv2
import numpy as np


def apply(image, p, ctx):
    bright = np.clip(image.astype(np.float32) - p["threshold"] * 255, 0, None) * 2
    bright = cv2.GaussianBlur(bright, (0, 0), max(0.3, p["radius"] * ctx.scale))
    return np.clip(image + bright * p["intensity"], 0, 255).astype(np.uint8)
