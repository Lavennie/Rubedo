"""Shape morphing between two masks: blobs travel, turn, scale and reshape (no cross-fading)."""
import cv2
import numpy as np

WORK = 384          # longest side used for the shape maths
MAX_BLOBS = 10
_cache = {}
_shapes = {}


class Shape:
    def __init__(self, soft, binary):
        ys, xs = np.nonzero(binary)
        self.binary = binary
        self.area = len(xs)
        self.center = np.array([xs.mean(), ys.mean()])
        x, y = xs - self.center[0], ys - self.center[1]
        cxx, cyy, cxy = (x * x).mean(), (y * y).mean(), (x * y).mean()
        self.angle = 0.5 * np.arctan2(2 * cxy, cxx - cyy)
        spread = np.hypot(cxx - cyy, 2 * cxy)
        self.elongated = (cxx + cyy + spread) > 1.5 * max(cxx + cyy - spread, 1e-6)
        near = cv2.dilate(binary, np.ones((31, 31), np.uint8)) > 0
        edge = cv2.morphologyEx(binary, cv2.MORPH_GRADIENT, np.ones((3, 3), np.uint8))
        band = np.count_nonzero(near & (soft > 0.1) & (soft < 0.9))
        self.width = float(np.clip(1.5 * band / max(1, np.count_nonzero(edge) / 2), 1.5, 60))
        self.peak = float(soft[binary > 0].max())


def shapes(soft):
    peak = soft.max()
    if peak < 0.02:
        return []
    binary = (soft >= peak * 0.5).astype(np.uint8)
    count, labels, stats, _ = cv2.connectedComponentsWithStats(binary)
    if count - 1 > MAX_BLOBS:
        return [Shape(soft, binary)]
    return [Shape(soft, (labels == i).astype(np.uint8))
            for i in range(1, count) if stats[i, cv2.CC_STAT_AREA] > 3]


def pair_up(a, b):
    """Every blob gets a partner, so blobs can also split and merge."""
    if not a or not b:
        return [(s, None) for s in a] + [(None, s) for s in b]
    dist = lambda s, t: np.linalg.norm(s.center - t.center)
    pairs = [(s, min(b, key=lambda t: dist(s, t))) for s in a]
    used = {id(t) for _, t in pairs}
    pairs += [(min(a, key=lambda s: dist(s, t)), t) for t in b if id(t) not in used]
    return pairs


def signed_distance(binary):
    if not binary.any():
        return np.full(binary.shape, -1e4, np.float32)
    if binary.all():
        return np.full(binary.shape, 1e4, np.float32)
    return (cv2.distanceTransform(binary, cv2.DIST_L2, 5)
            - cv2.distanceTransform(1 - binary, cv2.DIST_L2, 5))


def moved(shape, center, angle, scale):
    c, s = np.cos(angle) * scale, np.sin(angle) * scale
    m = np.array([[c, -s], [s, c]])
    matrix = np.hstack([m, (center - m @ shape.center)[:, None]])
    h, w = shape.binary.shape
    border = cv2.BORDER_REPLICATE if shape.binary.all() else cv2.BORDER_CONSTANT
    return cv2.warpAffine(shape.binary * 255, matrix, (w, h), borderMode=border) > 127


def position(p0, p1, p2, p3, u, path):
    """Where a blob centre is on its way from p1 to p2."""
    d = p2 - p1
    if path == "smooth":            # Catmull-Rom through the neighbouring keyframes
        m1 = (p2 - p0) / 2 if p0 is not None else d
        m2 = (p3 - p1) / 2 if p3 is not None else d
        u2, u3 = u * u, u * u * u
        return ((2 * u3 - 3 * u2 + 1) * p1 + (u3 - 2 * u2 + u) * m1
                + (-2 * u3 + 3 * u2) * p2 + (u3 - u2) * m2)
    point = p1 + d * u
    if path in ("arc_left", "arc_right"):
        side = np.array([d[1], -d[0]]) * (1 if path == "arc_left" else -1)
        point = point + side * 0.4 * np.sin(np.pi * min(max(u, 0), 1))
    return point


def nearest(blobs, point):
    if not blobs:
        return None
    return min(blobs, key=lambda s: np.linalg.norm(s.center - point)).center


def morph_pair(a, b, u, path="straight", before=(), after=()):
    place, u = u, min(max(u, 0.0), 1.0)      # overshoot moves the blob, not its shape
    if a is None or b is None:           # appear from / vanish into its own middle
        shape, k = (b, u) if a is None else (a, 1 - u)
        inside = moved(shape, shape.center, 0, max(k, 1e-3)).astype(np.uint8)
        return inside_to_alpha(signed_distance(inside), shape.width, shape.peak)
    center = position(nearest(before, a.center), a.center, b.center,
                      nearest(after, b.center), place, path)
    turn = 0.0
    if a.elongated and b.elongated:
        turn = (b.angle - a.angle + np.pi / 2) % np.pi - np.pi / 2
    grow = np.sqrt(b.area / a.area)
    from_a = moved(a, center, turn * u, grow ** u).astype(np.uint8)
    from_b = moved(b, center, -turn * (1 - u), (1 / grow) ** (1 - u)).astype(np.uint8)
    phi = signed_distance(from_a) * (1 - u) + signed_distance(from_b) * u
    return inside_to_alpha(phi, a.width * (1 - u) + b.width * u, a.peak * (1 - u) + b.peak * u)


def inside_to_alpha(phi, width, peak):
    x = np.clip(phi / width + 0.5, 0, 1)
    return x * x * (3 - 2 * x) * peak


def _size(mask):
    h, w = mask.shape
    s = min(1.0, WORK / max(h, w))
    return max(1, round(w * s)), max(1, round(h * s))


def shapes_of(mask):
    """Blobs of a mask at working size (cached)."""
    if mask is None:
        return ()
    hit = _shapes.get(id(mask))
    if hit is None or hit[0] is not mask:
        small = cv2.resize(mask, _size(mask), interpolation=cv2.INTER_AREA).astype(np.float32) / 255
        if len(_shapes) > 64:
            _shapes.clear()
        hit = _shapes[id(mask)] = (mask, shapes(small))
    return hit[1]


def _pairs(a, b):
    key = (id(a), id(b))
    hit = _cache.get(key)
    if hit is None or hit[0] is not a or hit[1] is not b:
        if len(_cache) > 64:
            _cache.clear()
        hit = _cache[key] = (a, b, pair_up(shapes_of(a), shapes_of(b)))
    return hit[2]


def travel(a, b):
    """How far the blobs move between two masks, in working pixels."""
    moves = [np.linalg.norm(t.center - s.center) for s, t in _pairs(a, b) if s and t]
    return float(np.mean(moves)) if moves else 0.0


def trajectories(a, b, path, before=None, after=None):
    scale = np.array(_size(a), float)
    lines = []
    for s, t in _pairs(a, b):
        if s and t and np.linalg.norm(t.center - s.center) > 1:
            p0 = nearest(shapes_of(before), s.center)
            p3 = nearest(shapes_of(after), t.center)
            lines.append([tuple((position(p0, s.center, t.center, p3, u, path) + 0.5) / scale)
                          for u in np.linspace(0, 1, 25)])
    return lines


def morph(a, b, u, path="straight", before=None, after=None):
    """a, b: uint8 masks of equal size; u: progress (may overshoot 0..1)."""
    if abs(u) < 1e-6 or a is b and before is None and after is None:
        return a
    if abs(u - 1) < 1e-6:
        return b
    size, pairs = _size(a), _pairs(a, b)
    before, after = shapes_of(before), shapes_of(after)
    out = np.zeros((size[1], size[0]), np.float32)
    for pa, pb in pairs:
        np.maximum(out, morph_pair(pa, pb, u, path, before, after), out=out)
    out = (out * 255 + 0.5).astype(np.uint8)
    return cv2.resize(out, (a.shape[1], a.shape[0]), interpolation=cv2.INTER_LINEAR)
