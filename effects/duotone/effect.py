import cv2
import numpy as np


def apply(image, p, ctx):
    dark, light = [((40, 20, 5), (255, 236, 200)), ((45, 20, 80), (232, 214, 255)),
                   ((5, 45, 20), (190, 255, 90)), ((60, 10, 70), (255, 190, 90)),
                   ((5, 20, 60), (150, 240, 255)), ((0, 0, 0), (255, 255, 255))][p["style"]]
    g = cv2.cvtColor(image, cv2.COLOR_RGB2GRAY).astype(np.float32)[..., None] / 255
    return (np.float32(dark) * (1 - g) + np.float32(light) * g + 0.5).astype(np.uint8)
