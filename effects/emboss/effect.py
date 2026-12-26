import cv2
import numpy as np


def apply(image, p, ctx):
    d = p["depth"]
    kernel = np.float32([[-d, -d / 2, 0], [-d / 2, 1, d / 2], [0, d / 2, d]])
    return cv2.filter2D(image, -1, kernel)
