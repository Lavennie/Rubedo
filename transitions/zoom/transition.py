import cv2


def _scaled(image, scale):
    h, w = image.shape[:2]
    m = cv2.getRotationMatrix2D((w / 2, h / 2), 0, scale)
    return cv2.warpAffine(image, m, (w, h))


def apply(a, b, t, p):
    s = t * t * (3 - 2 * t)
    return cv2.addWeighted(_scaled(a, 1 + s), 1 - s, _scaled(b, 0.5 + s * 0.5), s, 0)
