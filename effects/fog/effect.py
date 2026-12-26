import cv2
import numpy as np


def apply(image, p, ctx):
    h, w = image.shape[:2]
    noise = np.random.default_rng(5).random((12, 24)).astype(np.float32)
    noise = cv2.resize(np.tile(noise, (1, 2)), (512, 128), interpolation=cv2.INTER_CUBIC)
    start = int(np.mod(ctx.integrate("speed"), 1) * 256)
    fog = cv2.resize(noise[:, start:start + 256], (w, h), interpolation=cv2.INTER_CUBIC)
    y = np.linspace(0, 1, h, dtype=np.float32)[:, None]
    a = np.clip(fog * p["density"] * np.clip((y - p["height"]) * 2.5, 0, 1) * 1.4, 0, 1)[..., None]
    return (image * (1 - a) + 225 * a).astype(np.uint8)
