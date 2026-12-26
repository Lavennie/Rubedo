import cv2
import numpy as np


def apply(image, p, ctx):
    soft = cv2.GaussianBlur(image, (0, 0), max(0.3, p["radius"] * ctx.scale))
    return cv2.addWeighted(image, 1 + p["amount"], soft, -p["amount"], 0)
