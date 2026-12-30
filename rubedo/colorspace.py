"""Colour models for the picker. Everything works on numpy arrays (or plain numbers).

RGB values are 0..1 sRGB; each model has its own friendly channel ranges."""
import numpy as np


def _hue_rgb(h, c, m):
    """Shared end of HSV and HSL: h in degrees, c chroma, m the added grey."""
    k = (np.asarray(h, float) / 60) % 6
    x = c * (1 - np.abs(k % 2 - 1))
    z = np.zeros_like(k * c)
    i = k.astype(int) % 6
    c, x = np.broadcast_to(c, z.shape), np.broadcast_to(x, z.shape)
    r = np.choose(i, [c, x, z, z, x, c])
    g = np.choose(i, [x, c, c, x, z, z])
    b = np.choose(i, [z, z, x, c, c, x])
    return np.stack([r + m, g + m, b + m], -1)


def _hue_of(rgb):
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    hi, lo = rgb.max(-1), rgb.min(-1)
    d = hi - lo
    safe = np.where(d > 1e-9, d, 1)
    h = np.select([hi == r, hi == g], [((g - b) / safe) % 6, (b - r) / safe + 2], (r - g) / safe + 4)
    return np.where(d > 1e-9, h * 60, 0), hi, lo, d


def hsv_to_rgb(h, s, v):
    s, v = np.asarray(s, float) / 100, np.asarray(v, float) / 100
    c = v * s
    return _hue_rgb(h, c, v - c)


def rgb_to_hsv(rgb):
    h, hi, lo, d = _hue_of(rgb)
    return h, np.where(hi > 0, d / np.where(hi > 0, hi, 1), 0) * 100, hi * 100


def hsl_to_rgb(h, s, l):
    s, l = np.asarray(s, float) / 100, np.asarray(l, float) / 100
    c = (1 - np.abs(2 * l - 1)) * s
    return _hue_rgb(h, c, l - c / 2)


def rgb_to_hsl(rgb):
    h, hi, lo, d = _hue_of(rgb)
    l = (hi + lo) / 2
    span = 1 - np.abs(2 * l - 1)
    s = np.where(span > 1e-9, d / np.where(span > 1e-9, span, 1), 0)
    return h, np.clip(s, 0, 1) * 100, l * 100


def rgb8_to_rgb(r, g, b):
    return np.stack(np.broadcast_arrays(*(np.asarray(v, float) / 255 for v in (r, g, b))), -1)


def rgb_to_rgb8(rgb):
    return rgb[..., 0] * 255, rgb[..., 1] * 255, rgb[..., 2] * 255


def cmyk_to_rgb(c, m, y, k):
    k = np.asarray(k, float) / 100
    return np.stack(np.broadcast_arrays(*((1 - np.asarray(v, float) / 100) * (1 - k)
                                          for v in (c, m, y))), -1)


def rgb_to_cmyk(rgb):
    k = 1 - rgb.max(-1)
    safe = np.where(k < 1 - 1e-9, 1 - k, 1)
    c, m, y = (np.where(k < 1 - 1e-9, (1 - rgb[..., i] - k) / safe, 0) * 100 for i in range(3))
    return c, m, y, k * 100


def _linear(v):
    return np.where(v <= 0.04045, v / 12.92, ((v + 0.055) / 1.055) ** 2.4)


def _gamma(v):
    v = np.clip(v, 0, 1)
    return np.where(v <= 0.0031308, v * 12.92, 1.055 * v ** (1 / 2.4) - 0.055)


def oklch_to_rgb(L, C, h):
    L = np.asarray(L, float) / 100
    h = np.radians(np.asarray(h, float))
    C = np.asarray(C, float)
    L, a, b = np.broadcast_arrays(L, C * np.cos(h), C * np.sin(h))
    l = (L + 0.3963377774 * a + 0.2158037573 * b) ** 3
    m = (L - 0.1055613458 * a - 0.0638541728 * b) ** 3
    s = (L - 0.0894841775 * a - 1.2914855480 * b) ** 3
    return np.stack([_gamma(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
                     _gamma(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
                     _gamma(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)], -1)


def rgb_to_oklch(rgb):
    lin = _linear(rgb)
    r, g, b = lin[..., 0], lin[..., 1], lin[..., 2]
    l = np.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
    m = np.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
    s = np.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
    L = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s
    a = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
    bb = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
    C = np.hypot(a, bb)
    return L * 100, C, np.where(C > 1e-4, np.degrees(np.arctan2(bb, a)) % 360, 0)


_WHITE = np.array([0.95047, 1.0, 1.08883])
_XYZ = np.array([[0.4124564, 0.3575761, 0.1804375], [0.2126729, 0.7151522, 0.0721750],
                 [0.0193339, 0.1191920, 0.9503041]])


def lab_to_rgb(L, a, b):
    L, a, b = np.broadcast_arrays(*(np.asarray(v, float) for v in (L, a, b)))
    fy = (L + 16) / 116
    f = np.stack([fy + a / 500, fy, fy - b / 200], -1)
    xyz = np.where(f > 6 / 29, f ** 3, 3 * (6 / 29) ** 2 * (f - 4 / 29)) * _WHITE
    return _gamma(xyz @ np.linalg.inv(_XYZ).T)


def rgb_to_lab(rgb):
    t = (_linear(rgb) @ _XYZ.T) / _WHITE
    f = np.where(t > (6 / 29) ** 3, np.cbrt(t), t / (3 * (6 / 29) ** 2) + 4 / 29)
    return (116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2]))


# name -> (channels [(label, min, max, decimals)], to_rgb, from_rgb, default field axes x, y)
MODELS = {
    "HSV": ([("Hue", 0, 360, 0), ("Saturation", 0, 100, 0), ("Value", 0, 100, 0)],
            hsv_to_rgb, rgb_to_hsv, (1, 2)),
    "HSL": ([("Hue", 0, 360, 0), ("Saturation", 0, 100, 0), ("Lightness", 0, 100, 0)],
            hsl_to_rgb, rgb_to_hsl, (1, 2)),
    "RGB": ([("Red", 0, 255, 0), ("Green", 0, 255, 0), ("Blue", 0, 255, 0)],
            rgb8_to_rgb, rgb_to_rgb8, (0, 1)),
    "OKLCH": ([("Lightness", 0, 100, 1), ("Chroma", 0, 0.37, 3), ("Hue", 0, 360, 0)],
              oklch_to_rgb, rgb_to_oklch, (1, 0)),
    "CIE Lab": ([("L*", 0, 100, 1), ("a*", -128, 127, 1), ("b*", -128, 127, 1)],
                lab_to_rgb, rgb_to_lab, (1, 2)),
    "CMYK": ([("Cyan", 0, 100, 0), ("Magenta", 0, 100, 0), ("Yellow", 0, 100, 0),
              ("Black", 0, 100, 0)], cmyk_to_rgb, rgb_to_cmyk, (0, 1)),
}


def to_int(rgb):
    r, g, b = (int(v) for v in np.clip(np.asarray(rgb) * 255 + 0.5, 0, 255))
    return r << 16 | g << 8 | b


def from_int(value):
    value = int(value)
    return np.array([(value >> 16) & 255, (value >> 8) & 255, value & 255], float) / 255
