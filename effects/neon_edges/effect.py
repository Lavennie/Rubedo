import cv2
import numpy as np


def apply(image, p, ctx):
    gray = cv2.cvtColor(image, cv2.COLOR_RGB2GRAY)
    edges = cv2.magnitude(cv2.Sobel(gray, cv2.CV_32F, 1, 0), cv2.Sobel(gray, cv2.CV_32F, 0, 1))
    color = cv2.GaussianBlur(image, (0, 0), 3).astype(np.float32)
    color *= 255 / np.maximum(color.max(axis=2, keepdims=True), 1)
    lines = color * np.clip(edges / 255 * p["intensity"], 0, 1)[..., None]
    if p["glow"] > 0:
        lines += cv2.GaussianBlur(lines, (0, 0), max(0.3, p["glow"] * ctx.scale))
    return np.clip(lines + image * p["keep"], 0, 255).astype(np.uint8)
