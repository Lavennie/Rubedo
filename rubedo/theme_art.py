"""The pictures of the built-in themes, drawn in code."""
import random

from PySide6.QtCore import Qt, QPointF
from PySide6.QtGui import QColor, QImage, QPainter, QPainterPath, QPen


def draw(family, role):
    icon = role.endswith("icon")
    w, h = (64, 64) if icon else (1200, 120 if role == "toolbar" else 700)
    image = QImage(w, h, QImage.Format_ARGB32_Premultiplied)
    image.fill(Qt.transparent)
    p = QPainter(image)
    p.setRenderHint(QPainter.Antialiasing)
    p.setPen(Qt.NoPen)
    rng = random.Random(role)
    {"slime": _slime, "flower": _flower, "wheat": _wheat}[family](p, role, w, h, rng)
    p.end()
    return image


def _slime(p, role, w, h, rng):
    icon = role.endswith("icon")
    if icon:
        body = QPainterPath(QPointF(6, 54))
        body.cubicTo(2, 30, 18, 8, 34, 8)
        body.cubicTo(52, 8, 62, 34, 58, 52)
        body.cubicTo(46, 62, 16, 62, 6, 54)
        p.fillPath(body, QColor("#7fe03a" if role == "property_icon" else "#3bffd0"))
        p.setBrush(QColor("#10240a"))
        p.drawEllipse(QPointF(24, 36), 5, 7)
        p.drawEllipse(QPointF(43, 36), 5, 7)
        p.setBrush(QColor(255, 255, 255, 190))
        p.drawEllipse(QPointF(22, 20), 6, 4)
    else:
        strong = role == "toolbar"
        alpha = 75 if strong else 38
        if role in ("toolbar", "timeline", "properties", "effect_list", "window"):
            path = QPainterPath(QPointF(0, 0))
            x, top = 0.0, h * (0.12 if strong else 0.02)
            path.lineTo(0, top)
            while x < w:
                gap, width = rng.uniform(30, 110), rng.uniform(14, 34)
                depth = top + rng.uniform(0.05, 0.3 if strong else 0.1) * h
                path.cubicTo(x + gap * 0.5, top * 1.6, x + gap, top, x + gap, top + 6)
                path.lineTo(x + gap, depth)
                path.cubicTo(x + gap, depth + width * 0.8, x + gap + width, depth + width * 0.8,
                             x + gap + width, depth)
                path.lineTo(x + gap + width, top + 6)
                x += gap + width
            path.lineTo(w, top)
            path.lineTo(w, 0)
            p.fillPath(path, QColor(105, 215, 45, alpha))
        if role in ("curves", "preview", "window", "properties"):
            puddle = QPainterPath(QPointF(0, h))
            puddle.lineTo(0, h * 0.9)
            for i in range(8):
                puddle.quadTo(w * (i + 0.5) / 8, h * rng.uniform(0.78, 0.95), w * (i + 1) / 8, h * 0.9)
            puddle.lineTo(w, h)
            p.fillPath(puddle, QColor(105, 215, 45, 45))
        for _ in range(8 if strong else 38):
            x, y, r = rng.uniform(0, w), rng.uniform(0, h), rng.uniform(4, 24)
            p.setBrush(QColor(140, 240, 70, 26))
            p.drawEllipse(QPointF(x, y), r, r)
            p.setBrush(QColor(230, 255, 200, 46))
            p.drawEllipse(QPointF(x - r * 0.35, y - r * 0.35), r * 0.22, r * 0.16)


def _bloom(p, x, y, r, turn, petal, heart):
    p.save()
    p.translate(x, y)
    p.rotate(turn)
    p.setBrush(petal)
    for _ in range(5):
        p.drawEllipse(QPointF(0, -r * 0.55), r * 0.38, r * 0.55)
        p.rotate(72)
    p.setBrush(heart)
    p.drawEllipse(QPointF(0, 0), r * 0.27, r * 0.27)
    p.restore()


def _flower(p, role, w, h, rng):
    if role.endswith("icon"):
        petal = QColor("#e8588c" if role == "property_icon" else "#f08cb0")
        _bloom(p, 32, 34, 30, 0, petal, QColor("#ffd45a"))
        return
    strong = role == "toolbar"
    for i in range(26 if strong else 34):
        if strong:
            x, y, r = i * w / 26 + rng.uniform(-12, 12), rng.choice((rng.uniform(0, 14), rng.uniform(h - 16, h))), rng.uniform(10, 22)
        else:                                   # blooms gather towards the bottom corners
            x = rng.choice((rng.uniform(0, w * 0.3), rng.uniform(w * 0.7, w), rng.uniform(0, w)))
            y, r = h - rng.random() ** 2 * h * 0.55, rng.uniform(10, 36)
        alpha = 80 if strong else 46
        _bloom(p, x, y, r, rng.uniform(0, 72), QColor(232, 100, 148, alpha), QColor(255, 196, 70, alpha + 30))
    for _ in range(30):                          # loose petals
        p.save()
        p.translate(rng.uniform(0, w), rng.uniform(0, h))
        p.rotate(rng.uniform(0, 180))
        p.setBrush(QColor(240, 140, 175, 55))
        p.drawEllipse(QPointF(0, 0), 9, 4.5)
        p.restore()


def _ear(p, x, y, size, lean, color, fat=1.0):
    """One ear of wheat: a stalk from (x, y) with grains along its top."""
    top = QPointF(x + lean * size, y - size)
    stalk = QPainterPath(QPointF(x, y))
    stalk.quadTo(x, y - size * 0.6, top.x(), top.y())
    pen = QPen(color, max(1.2, size * 0.018 * fat), Qt.SolidLine, Qt.RoundCap)
    p.strokePath(stalk, pen)
    p.setBrush(color)
    for i in range(6 if fat == 1.0 else 4):
        at = stalk.pointAtPercent(1.0 - i * (0.065 if fat == 1.0 else 0.13))
        for side in (-1, 1):
            p.save()
            p.translate(at)
            p.rotate(side * 34 + lean * 40)
            p.drawEllipse(QPointF(0, -size * 0.045), size * 0.022 * fat, size * 0.055 * fat ** 0.5)
            p.restore()
    p.drawEllipse(QPointF(top.x(), top.y() - size * 0.04), size * 0.022 * fat, size * 0.055 * fat ** 0.5)


def _wheat(p, role, w, h, rng):
    if role.endswith("icon"):
        gold = QColor("#f0c04a" if role == "property_icon" else "#ffd964")
        _ear(p, 22, 64, 58, 0.3, gold, fat=2.9)
        return
    strong = role == "toolbar"
    for i in range(150 if strong else 110):
        x = rng.uniform(-20, w + 20)
        size = rng.uniform(0.45, 0.9) * h if strong else rng.uniform(0.08, 0.3) * h
        color = QColor.fromHsv(rng.randint(36, 48), rng.randint(150, 215), rng.randint(170, 240),
                               58 if strong else 52)
        _ear(p, x, h + 4, size, rng.uniform(-0.18, 0.3), color)
