import cv2


def apply(a, b, t, p):
    return cv2.addWeighted(a, 1 - t, b, t, 0)
