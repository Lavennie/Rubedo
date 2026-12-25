import cv2
import numpy as np


def apply(image, p, ctx):
    hsv = cv2.cvtColor(image.astype(np.float32) / 255, cv2.COLOR_RGB2HSV)  # hue is 0..360
    hsv[..., 0] = np.mod(hsv[..., 0] + p["hue"] + ctx.integrate("cycle"), 360)
    hsv[..., 1] = np.clip(hsv[..., 1] * p["saturation"], 0, 1)
    out = np.clip(cv2.cvtColor(hsv, cv2.COLOR_HSV2RGB) * 255 + 0.5, 0, 255).astype(np.uint8)

    d = p["split"] * ctx.scale
    if d > 0:
        a = np.radians(p["angle"])
        h, w = out.shape[:2]
        source = out.copy()
        for channel, sign in ((0, 1), (2, -1)):     # red one way, blue the other
            m = np.float32([[1, 0, sign * d * np.cos(a)], [0, 1, sign * d * np.sin(a)]])
            out[..., channel] = cv2.warpAffine(source[..., channel], m, (w, h),
                                               borderMode=cv2.BORDER_REFLECT)
    return out
