import cv2
import numpy as np


def apply(image, p, ctx):
    n = p["levels"] - 1
    return (np.round(image / 255 * n) * (255 / n) + 0.5).astype(np.uint8)
