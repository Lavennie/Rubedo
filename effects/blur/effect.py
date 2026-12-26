import cv2
import numpy as np


def apply(image, p, ctx):
    s = p["radius"] * ctx.scale
    return cv2.GaussianBlur(image, (0, 0), s) if s > 0.05 else image
