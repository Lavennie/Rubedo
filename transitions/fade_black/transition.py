import cv2
import numpy as np


def apply(a, b, t, p):
    colour = np.zeros_like(a)
    colour[..., 3] = 255
    if p["white"]:
        colour[..., :3] = 255
    if t < 0.5:
        return cv2.addWeighted(a, 1 - t * 2, colour, t * 2, 0)
    return cv2.addWeighted(colour, 2 - t * 2, b, t * 2 - 1, 0)
