import cv2
import numpy as np


def apply(image, p, ctx):
    x = image.astype(np.float32) / 255
    x = np.clip((x - 0.5) * p["contrast"] + 0.5 + p["brightness"], 0, 1) ** (1 / p["gamma"])
    x = x * np.float32([1 + 0.3 * p["temperature"], 1, 1 - 0.3 * p["temperature"]])
    return np.clip(x * 255 + 0.5, 0, 255).astype(np.uint8)
