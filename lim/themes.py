"""Colour themes, background images and curve colours."""
import colorsys
import json
import random
import re
import shutil
from pathlib import Path

from PySide6.QtCore import Qt, QRectF, QPointF
from PySide6.QtGui import QColor, QPalette, QImage, QPainter, QPainterPath, QPixmap, QFont

COLOR_NAMES = {
    "window": "Window", "base": "Lists and fields", "panel": "Group boxes", "button": "Buttons",
    "text": "Text", "muted": "Muted text", "highlight": "Selection", "highlight_text": "Selected text",
    "border": "Borders", "accent": "Accent", "preview": "Preview background",
    "timeline": "Timeline background", "curves": "Curve editor background", "grid": "Grid lines",
    "row": "Selected row", "keyframe": "Keyframes", "key_selected": "Selected keyframes",
    "playhead": "Playhead", "animated": "Animated property names", "static": "Curves not animated",
    "active_range": "Active ranges", "loop_range": "Loop ranges", "mark": "Marked section",
    "mask": "Mask overlay", "group_video": "Heading: video", "group_properties": "Heading: properties",
    "group_timing": "Heading: timing", "group_mask": "Heading: mask", "clip_video": "Clips: video",
    "clip_image": "Clips: image", "clip_audio": "Clips: audio", "clip_text": "Clips: text",
}
IMAGE_ROLES = {
    "window": "Window background", "toolbar": "Toolbar", "effect_list": "Effect list",
    "properties": "Properties panel", "timeline": "Timeline", "curves": "Curve editor",
    "preview": "Preview", "property_icon": "Icon beside property names",
    "effect_icon": "Icon beside effect names",
}
LINE_STYLES = {"Solid for the first, then dashed": [1, 2, 3, 4], "All solid": [1],
               "Dashed": [2], "Dotted": [3]}


def _colors(window, base, panel, button, text, muted, accent, preview, timeline, curves, grid,
            keyframe, playhead, border):
    return dict(window=window, base=base, panel=panel, button=button, text=text, muted=muted,
                highlight=accent, highlight_text="#ffffff", border=border, accent=accent,
                preview=preview, timeline=timeline, curves=curves, grid=grid, row="#22808080",
                keyframe=keyframe, key_selected="#ffffff", playhead=playhead, animated=text,
                static=muted, active_range="#96" + accent[1:], loop_range="#4638c8a0",
                mark="#55ffc43d", mask="#ff285a", group_video="#555a66", group_properties=accent,
                group_timing="#2f8a6e", group_mask="#a8456b", clip_video="#3d6fd1",
                clip_image="#2f8a6e", clip_audio="#a86a2f", clip_text="#8a4fb0")


BUILTIN = {
    "Dark": {"colors": _colors("#26272c", "#1d1e22", "#2e3037", "#33353c", "#e3e4e8", "#83858f",
                               "#4c8dff", "#18191c", "#1e1f23", "#282a30", "#46484f", "#ffc43d",
                               "#ff5252", "#52555f"),
             "curves": ["#4c8dff", "#fa8c46", "#4cc8a0", "#e86ebe", "#aa82ff", "#c8d250",
                        "#ff6464", "#5ad2eb"], "styles": [1, 2, 3, 4], "images": {}},
}
BUILTIN["Light"] = {
    "colors": dict(_colors("#eef0f4", "#ffffff", "#ffffff", "#dde0e8", "#20222a", "#8a8e9a",
                           "#2563d9", "#b9bcc6", "#f8f9fb", "#ffffff", "#d5d8e0", "#e08a00",
                           "#d92d2d", "#c3c7d2"), key_selected="#111111", clip_video="#7ba6f0",
                   clip_image="#6fc2a4", clip_audio="#e0a869", clip_text="#c092e0"),
    "curves": ["#2563d9", "#d9620a", "#14866a", "#b8328c", "#6b3fd0", "#6f7a00", "#c62828",
               "#007b99"], "styles": [1, 2, 3, 4], "images": {}}
BUILTIN["Lavender"] = {
    "colors": dict(_colors("#2d2640", "#231d35", "#372f4f", "#473c66", "#efe9ff", "#9d91bd",
                           "#9b7be8", "#1b1629", "#241e37", "#2c2542", "#4a3f69", "#e8c7ff",
                           "#ff8fc7", "#655690"), group_video="#6b5b95", group_timing="#5c7fb8",
                   group_mask="#b05c9e", clip_video="#7b63c9", clip_image="#5c7fb8",
                   clip_audio="#b05c9e", clip_text="#8d55b5", loop_range="#46b8a0ff",
                   mask="#ff4fa8"),
    "curves": ["#b79cff", "#ff9ed2", "#8fd3ff", "#ffd28f", "#a8f0c6", "#f7a8ff", "#c9d0ff",
               "#ff8f8f"], "styles": [1, 2, 3, 4], "images": {}}
BUILTIN["Slime"] = {
    "colors": dict(_colors("#13230f", "#0e1a0b", "#1d3416", "#2b4d1d", "#e6ffd6", "#7fa46b",
                           "#63c82f", "#08110a", "#0f1d0c", "#132510", "#2c4a22", "#b6ff3b",
                           "#ff5fa2", "#4b7a2e"), highlight_text="#0b1607", key_selected="#ffffff",
                   animated="#b6ff3b", group_video="#3f6b2a", group_properties="#4f9e24",
                   group_timing="#23855c", group_mask="#8a4a9a", clip_video="#4f9e24",
                   clip_image="#23855c", clip_audio="#9a7a1c", clip_text="#8a4a9a",
                   loop_range="#5030e0b0"),
    "curves": ["#b6ff3b", "#3bffd0", "#ffe03b", "#ff7ab8", "#7ad1ff", "#c49bff", "#ffa13b",
               "#ffffff"], "styles": [1, 2, 3, 4],
    "images": {r: f"builtin:slime_{r}" for r in IMAGE_ROLES}}

current = dict(BUILTIN["Dark"], name="Dark")
_folder = Path("userdata")
_extra = None
_pixmaps = {}


def set_folder(folder, extra=""):
    """folder: the app's data folder (themes in its "themes"); extra: one more folder of themes."""
    global _folder, _extra
    _folder = Path(folder)
    _extra = Path(extra) if extra else None
    _pixmaps.clear()


def theme_folders():
    """Where themes are, the preferred one first."""
    return ([_extra] if _extra else []) + [_folder / "themes"]


def find(name):
    return next((f / f"{name}.json" for f in theme_folders() if (f / f"{name}.json").is_file()), None)


def names():
    user = sorted({p.stem for f in theme_folders() for p in f.glob("*.json")})
    return list(BUILTIN) + [n for n in user if n not in BUILTIN]


def load(name):
    """A full theme; unknown or damaged entries fall back to Dark."""
    base = json.loads(json.dumps(BUILTIN.get(name, BUILTIN["Dark"])))
    path = find(name)
    if name not in BUILTIN and path:
        try:
            user = json.loads(path.read_text(encoding="utf-8"))
            base["colors"].update({k: v for k, v in user.get("colors", {}).items()
                                   if k in base["colors"] and QColor(v).isValid()})
            for key in ("curves", "styles", "images"):
                if user.get(key):
                    base[key] = user[key]
            base["images"] = {role: str(path.parent / ref) if ref.startswith("images/") else ref
                              for role, ref in base["images"].items()}
        except (ValueError, OSError, AttributeError, TypeError):
            pass
    else:
        name = name if name in BUILTIN else "Dark"
    base["name"] = name
    return base


def save(theme):
    name = re.sub(r'[\\/:*?"<>|]', "", theme["name"]).strip()
    if not name or name in BUILTIN:
        raise ValueError("Choose a different theme name.")
    folder = theme_folders()[0]
    folder.mkdir(parents=True, exist_ok=True)
    images = {}
    for role, ref in theme.get("images", {}).items():      # pictures travel with the theme
        source = Path(ref)
        if not ref.startswith("builtin:") and source.is_file():
            target = folder / "images" / f"{name} {role}{source.suffix.lower()}"
            if source.resolve() != target.resolve():
                target.parent.mkdir(exist_ok=True)
                shutil.copyfile(source, target)
            ref = f"images/{target.name}"
        images[role] = ref
    (folder / f"{name}.json").write_text(json.dumps(dict(theme, images=images), indent=1),
                                         encoding="utf-8")
    return name


def delete(name):
    if name not in BUILTIN:
        for folder in theme_folders():
            (folder / f"{name}.json").unlink(missing_ok=True)


def use(theme):
    global current
    current = theme
    _pixmaps.clear()


def c(key):
    return QColor(current["colors"].get(key, "#ff00ff"))


def curve_color(i):
    colors = current["curves"] or BUILTIN["Dark"]["curves"]
    return QColor(colors[i % len(colors)])


def curve_style(i):
    styles = current["styles"] or [1]
    return Qt.PenStyle(styles[i % len(styles)])


def generate_palette(kind, base, count=8):
    h, s, v = QColor(base).getHsvF()[:3]
    h, s, v = max(h, 0), max(s, 0.45), max(v, 0.7)
    out = []
    for i in range(count):
        if kind == "Golden ratio":
            hue, sat, val = h + i * 0.618034, s, v
        elif kind == "Analogous":
            hue, sat, val = h + (i - count / 2) * 0.045, s, v - 0.04 * (i % 3)
        elif kind == "Complementary":
            hue, sat, val = h + 0.5 * (i % 2) + 0.04 * (i // 2), s, v
        elif kind == "Triad":
            hue, sat, val = h + (i % 3) / 3 + 0.03 * (i // 3), s, v
        elif kind == "Monochrome":
            hue, sat, val = h, s * (1 - 0.09 * i), v
        else:  # Random
            hue, sat, val = random.random(), random.uniform(0.5, 0.9), random.uniform(0.75, 1)
        out.append(QColor.fromHsvF(hue % 1, min(1, max(0, sat)), min(1, max(0, val))).name())
    return out


PALETTE_KINDS = ["Golden ratio", "Analogous", "Complementary", "Triad", "Monochrome", "Random"]


# -- images ------------------------------------------------------------------
def image_path(role):
    ref = current["images"].get(role, "")
    if not ref:
        return ""
    if ref.startswith("builtin:"):
        path = _folder / "cache" / f"{ref[8:]}.png"
        if not path.is_file():
            path.parent.mkdir(parents=True, exist_ok=True)
            _draw_slime(ref[8:].removeprefix("slime_")).save(str(path))
        return str(path)
    return ref if Path(ref).is_file() else ""


def pixmap(role):
    if role not in _pixmaps:
        path = image_path(role)
        _pixmaps[role] = QPixmap(path) if path else QPixmap()
    return _pixmaps[role]


def icon_pixmap(role, size):
    pm = pixmap(role)
    return pm if pm.isNull() else pm.scaled(size, size, Qt.KeepAspectRatio, Qt.SmoothTransformation)


def paint_background(painter, rect, role):
    """Draws the theme image so that it covers rect."""
    pm = pixmap(role)
    if pm.isNull() or rect.isEmpty():
        return
    scale = max(rect.width() / pm.width(), rect.height() / pm.height())
    w, h = rect.width() / scale, rect.height() / scale
    painter.drawPixmap(QRectF(rect), pm, QRectF((pm.width() - w) / 2, 0, w, h))


def _draw_slime(role):
    """The artwork of the Slime theme."""
    icon = role.endswith("icon")
    w, h = (64, 64) if icon else (1200, 120 if role == "toolbar" else 700)
    image = QImage(w, h, QImage.Format_ARGB32_Premultiplied)
    image.fill(Qt.transparent)
    p = QPainter(image)
    p.setRenderHint(QPainter.Antialiasing)
    p.setPen(Qt.NoPen)
    rng = random.Random(role)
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
    p.end()
    return image


# -- applying to Qt widgets ----------------------------------------------------
def palette():
    p = QPalette()
    roles = {"Window": "window", "WindowText": "text", "Base": "base", "AlternateBase": "panel",
             "Text": "text", "Button": "button", "ButtonText": "text", "Highlight": "highlight",
             "HighlightedText": "highlight_text", "ToolTipBase": "button", "ToolTipText": "text",
             "PlaceholderText": "muted", "Mid": "border"}
    for role, key in roles.items():
        p.setColor(getattr(QPalette, role), c(key))
    p.setColor(QPalette.Light, c("button").lighter(130))
    p.setColor(QPalette.Midlight, c("button").lighter(115))
    p.setColor(QPalette.Dark, c("window").darker(150))
    for role in ("WindowText", "Text", "ButtonText"):
        p.setColor(QPalette.Disabled, getattr(QPalette, role), c("muted"))
    return p


def stylesheet():
    col = lambda k: c(k).name()
    css = f"""
QGroupBox {{ background: {col('panel')}; border: 1px solid {col('border')}; border-radius: 6px;
             margin-top: 2.4em; padding: 6px; font-weight: bold; }}
QGroupBox::title {{ subcontrol-origin: margin; left: 0px; top: 4px; padding: 4px 10px;
                    border-radius: 4px; color: white; }}
QGroupBox QLabel, QGroupBox QCheckBox {{ font-weight: normal; }}
"""
    for kind in ("video", "properties", "timing", "mask"):
        css += f"QGroupBox#{kind}::title {{ background: {col('group_' + kind)}; }}\n"
    # the two tab buttons at the top right
    css += (f"QMenuBar QToolButton {{ padding: 2px 10px; border: 1px solid {col('border')}; "
            f"border-radius: 4px; background: {col('button')}; color: {col('muted')}; }}\n"
            f"QMenuBar QToolButton:checked {{ background: {col('accent')}; "
            f"color: {col('highlight_text')}; font-weight: bold; }}\n")
    # a see-through highlight in the effect list, so the drop line and texts stay readable
    mark = c("highlight")
    css += (f"QListWidget#effects::item {{ padding: 2px 0; }}\n"
            f"QListWidget#effects::item:selected {{ background: rgba({mark.red()}, {mark.green()}, "
            f"{mark.blue()}, 85); color: {col('text')}; }}\n")
    bar = image_path("toolbar")
    if bar:
        url = Path(bar).as_posix()
        css += f'QToolBar {{ border-image: url("{url}") 0 0 0 0 stretch stretch; }}\n'
    return css


def apply(app, theme, text_size):
    use(theme)
    font = QFont(app.font())
    font.setPointSize(max(7, min(24, int(text_size))))
    app.setFont(font)
    app.setPalette(palette())
    app.setStyleSheet(stylesheet())
