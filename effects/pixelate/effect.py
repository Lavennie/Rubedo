import cv2


def apply(image, p, ctx):
    block = p["size"] * ctx.scale
    if block <= 1:
        return image
    h, w = image.shape[:2]
    small = (max(1, round(w / block)), max(1, round(h / block)))
    method = cv2.INTER_AREA if p["smooth"] else cv2.INTER_NEAREST
    return cv2.resize(cv2.resize(image, small, interpolation=method), (w, h),
                      interpolation=cv2.INTER_NEAREST)
