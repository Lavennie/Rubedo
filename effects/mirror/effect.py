import cv2
import numpy as np


def apply(image, p, ctx):
    out = image
    h, w = image.shape[:2]
    side = p["side"]
    if side == 0:
        out[:, w - w // 2:] = out[:, :w // 2][:, ::-1]
    elif side == 1:
        out[:, :w // 2] = out[:, w - w // 2:][:, ::-1]
    elif side == 2:
        out[h - h // 2:] = out[:h // 2][::-1]
    else:
        out[:h // 2] = out[h - h // 2:][::-1]
    return out
