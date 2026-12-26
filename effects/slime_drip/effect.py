import cv2
import numpy as np


def apply(image, p, ctx):
    h, w = image.shape[:2]
    rng = np.random.default_rng(9)
    n = int(p["drips"])
    x = np.linspace(0, 1, w, dtype=np.float32)
    edge = np.full(w, p["amount"] * 0.45, np.float32)
    t = ctx.integrate("speed") * 2 * np.pi
    for i in range(n):
        c, width, length, phase = rng.random(4)
        c = (i + c) / n
        width = 0.006 + 0.02 * width
        stretch = 0.75 + 0.25 * np.sin(t + phase * 6.28)
        edge = np.maximum(edge, p["amount"] * (0.45 + length * stretch)
                          * np.clip(1.6 - np.abs((x - c) / width) ** 4, 0, 1))
    edge += 0.01 * np.sin(x * 40 + t)
    y = np.linspace(0, 1, h, dtype=np.float32)[:, None]
    depth = (edge[None, :] - y) * h
    alpha = np.clip(depth, 0, 1)[..., None] * 0.93
    base = np.float32([(90, 205, 40), (170, 130, 235), (240, 90, 170), (60, 160, 240)][p["color"]])
    shine = np.exp(-((depth - 10 * ctx.scale) / max(1.0, 5 * ctx.scale)) ** 2)[..., None]
    slime = np.clip(base * (0.75 + 0.25 * np.clip(depth / (h * 0.2), 0, 1))[..., None] + shine * 120, 0, 255)
    return (image * (1 - alpha) + slime * alpha).astype(np.uint8)
