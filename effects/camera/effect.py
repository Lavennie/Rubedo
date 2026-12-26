import cv2
import numpy as np


def apply(image, p, ctx):
    h, w = image.shape[:2]
    m = cv2.getRotationMatrix2D((w / 2, h / 2), p["rotate"], p["zoom"])
    m[0, 2] -= p["pan_x"] * w / 2
    m[1, 2] -= p["pan_y"] * h / 2
    return cv2.warpAffine(image, m, (w, h), flags=cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)
