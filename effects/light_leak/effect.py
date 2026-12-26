import cv2
import numpy as np


def apply(image, p, ctx):
    h, w = image.shape[:2]
    x, y = np.meshgrid(np.linspace(0, 1, 160, dtype=np.float32), np.linspace(0, 1, 90, dtype=np.float32))
    t = ctx.integrate("speed") * 2 * np.pi
    leak = np.zeros((90, 160, 3), np.float32)
    for i, color in enumerate(((255, 110, 40), (255, 40, 120), (255, 200, 80))):
        cx = 0.5 + 0.55 * np.sin(t * (0.5 + 0.2 * i) + 2.1 * i)
        cy = 0.5 + 0.5 * np.cos(t * (0.4 + 0.15 * i) + 4.0 * i)
        leak += np.exp(-((x - cx) ** 2 + (y - cy) ** 2) / 0.08)[..., None] * np.float32(color)
    leak = np.clip(cv2.resize(leak, (w, h)) * p["intensity"], 0, 255)
    return (255 - (255 - image) * (255 - leak) / 255).astype(np.uint8)
