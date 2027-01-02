"""Colour themes, background images and curve colours."""
import hashlib
import json
import random
import re
import shutil
from pathlib import Path

import cv2
import numpy as np
from PySide6.QtCore import Qt, QRectF
from PySide6.QtGui import QColor, QPalette, QImage, QPixmap, QFont

from . import theme_art, formats, VERSION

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
    "effect_icon": "Icon for effects that have none",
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


NO_SHIFT = {"hue": 0, "saturation": 100, "brightness": 100}
CURVES = ["#4c8dff", "#fa8c46", "#4cc8a0", "#e86ebe", "#aa82ff", "#c8d250", "#ff6464", "#5ad2eb"]

# A theme either stands alone (no "base") or builds on another one: it takes the base's colors,
# optionally shifts their hue, saturation and brightness, and then replaces the ones it names itself.
BUILTIN = {
    "Dark": {"colors": _colors("#26272c", "#1d1e22", "#2e3037", "#33353c", "#e3e4e8", "#83858f",
                               "#4c8dff", "#18191c", "#1e1f23", "#282a30", "#46484f", "#ffc43d",
                               "#ff5252", "#52555f"),
             "curves": CURVES, "styles": [1, 2, 3, 4], "images": {}},
}
BUILTIN["Light"] = {
    "colors": dict(_colors("#eef0f4", "#ffffff", "#ffffff", "#dde0e8", "#20222a", "#8a8e9a",
                           "#2563d9", "#b9bcc6", "#f8f9fb", "#ffffff", "#d5d8e0", "#e08a00",
                           "#d92d2d", "#c3c7d2"), key_selected="#111111", clip_video="#7ba6f0",
                   clip_image="#6fc2a4", clip_audio="#e0a869", clip_text="#c092e0"),
    "curves": ["#2563d9", "#d9620a", "#14866a", "#b8328c", "#6b3fd0", "#6f7a00", "#c62828",
               "#007b99"], "styles": [1, 2, 3, 4], "images": {}}
# neutral greys everywhere, one color for titles, buttons and marks: made to be built on
BUILTIN["Graphite"] = {
    "colors": dict(_colors("#29292b", "#1f1f21", "#323235", "#3b3e46", "#e8e8ea", "#919196",
                           "#4a7fd0", "#19191a", "#212123", "#262628", "#45454a", "#8fbcff",
                           "#d6e6ff", "#55555b"),
                   button="#3c4659", group_video="#4a5f85", group_properties="#3d6db8",
                   group_timing="#35587f", group_mask="#5a5296", clip_video="#4272c4",
                   clip_image="#35718f", clip_audio="#5a5296", clip_text="#6d7f9e",
                   mask="#ff285a", loop_range="#4640a8c8", mark="#558fbcff"),
    "curves": ["#6ea8ff", "#f0f0f2", "#5ad2eb", "#aa9bff", "#4cc8a0", "#ffc46b", "#ff8a9a",
               "#b8c4d8"], "styles": [1, 2, 3, 4], "images": {}}


def _variant(base, hue, saturation=100, brightness=100, **colors):
    return {"base": base, "shift": {"hue": hue, "saturation": saturation, "brightness": brightness},
            "colors": colors}


BUILTIN["Rubedo"] = _variant("Graphite", 138, 115)
BUILTIN["Amethyst"] = _variant("Graphite", 52, 105)
BUILTIN["Emerald"] = _variant("Graphite", -62, 100, 92)
BUILTIN["Ocean"] = _variant("Graphite", -25, 115, 95)
BUILTIN["Slime"] = dict(_variant("Graphite", -115, 115, 92, highlight_text="#0c1a05",
                                 keyframe="#b6ff3b", animated="#b6ff3b", playhead="#e9ffd6"),
                        images={r: f"builtin:slime_{r}" for r in IMAGE_ROLES})
BUILTIN["Blossom"] = {
    "colors": dict(_colors("#f6f2f3", "#ffffff", "#ffffff", "#f8d7e2", "#2b2226", "#97878e",
                           "#d6487c", "#cbc2c5", "#fbf8f9", "#ffffff", "#e6dade", "#c92f68",
                           "#7a1f44", "#ddc9d0"),
                   key_selected="#111111", group_video="#b0587a", group_properties="#d6487c",
                   group_timing="#a2607f", group_mask="#8e4a86", clip_video="#ee8fb0",
                   clip_image="#f3b0a0", clip_audio="#cf9fd8", clip_text="#e8a8c4",
                   active_range="#96f08fb4", loop_range="#46b070d0", mark="#50ff9cc0"),
    "curves": ["#d6487c", "#7a4fc0", "#1f8a70", "#d9622b", "#2f6fd0", "#8a7a10", "#b02a2a",
               "#4a4a52"], "styles": [1, 2, 3, 4],
    "images": {r: f"builtin:flower_{r}" for r in ("toolbar", "effect_list", "curves", "property_icon",
                                                  "effect_icon")}}
BUILTIN["Wheat Field"] = {
    "colors": dict(_colors("#27251f", "#1d1c17", "#312e26", "#453d24", "#efebdd", "#98917c",
                           "#e0b43c", "#171612", "#201e19", "#26241d", "#4a4638", "#ffd964",
                           "#fff0b8", "#565039"),
                   highlight_text="#201a05", group_video="#8a7326", group_properties="#d9ae38",
                   group_timing="#77702c", group_mask="#a8702a", clip_video="#b28d22",
                   clip_image="#87802f", clip_audio="#a8682a", clip_text="#8f7a48",
                   loop_range="#46b8a840", mark="#55ffd964"),
    "curves": ["#ffd964", "#f59e42", "#c8d250", "#fff3c4", "#8fd3ff", "#ff8a6a", "#b7e08a",
               "#d9b3ff"], "styles": [1, 2, 3, 4],
    "images": {r: f"builtin:wheat_{r}" for r in ("toolbar", "effect_list", "curves", "property_icon",
                                                 "effect_icon")}}

DEFAULT = "Rubedo"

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


def _read_shift(raw):
    shift = dict(NO_SHIFT)
    if isinstance(raw, dict):
        for key, (low, high) in (("hue", (-180, 180)), ("saturation", (0, 200)), ("brightness", (30, 170))):
            value = raw.get(key)
            if isinstance(value, (int, float)) and value == value:
                shift[key] = int(max(low, min(high, value)))
    return shift


def spec(name):
    """What a theme says itself (not what it takes from its base). None if there is no such theme."""
    if name in BUILTIN:
        data, folder = BUILTIN[name], None
    else:
        path = find(name)
        if not path:
            return None
        try:
            data = json.loads(path.read_text(encoding="utf-8-sig"))
            folder = path.parent
            if not isinstance(data, dict):
                return None
            data, _ = formats.upgrade("theme", data)      # a newer theme: use what is understood
        except (ValueError, OSError):
            return None
    colors = data.get("colors") if isinstance(data.get("colors"), dict) else {}
    out = {"name": name, "base": data.get("base") if isinstance(data.get("base"), str) else "",
           "shift": _read_shift(data.get("shift")),
           "colors": {k: v for k, v in colors.items() if k in COLOR_NAMES and isinstance(v, str)
                      and QColor(v).isValid()},
           "images": {}}
    for key in ("curves", "styles"):
        if isinstance(data.get(key), list) and data[key]:
            out[key] = list(data[key])
    images = data.get("images") if isinstance(data.get("images"), dict) else {}
    for role, ref in images.items():
        if role in IMAGE_ROLES and isinstance(ref, str):
            out["images"][role] = str(folder / ref) if folder and ref.startswith("images/") else ref
    return out


def shift_color(value, shift):
    """"#rrggbb" or "#aarrggbb" with its hue turned and saturation and brightness scaled."""
    color = QColor(value)
    h, s, v, a = color.getHsvF()
    if h >= 0:                                        # greys have no hue to turn
        h = (h + shift["hue"] / 360) % 1
    s = min(1.0, s * shift["saturation"] / 100)
    v = min(1.0, v * shift["brightness"] / 100)
    out = QColor.fromHsvF(max(h, 0.0), s, v, a)
    return out.name(QColor.HexArgb) if len(value) == 9 else out.name()


def resolve(own, seen=()):
    """The full theme that `own` (see spec) describes. Every image is (file, hue, saturation,
    brightness): inherited pictures are shifted together with the colors."""
    name, base = own["name"], own.get("base", "")
    shift = _read_shift(own.get("shift"))
    seen = (*seen, name)
    under = spec(base) if base and base not in seen else None
    if under:
        full = resolve(under, seen)
        if shift != NO_SHIFT:
            full["colors"] = {k: shift_color(v, shift) for k, v in full["colors"].items()}
            full["curves"] = [shift_color(v, shift) if QColor(v).isValid() else v for v in full["curves"]]
            full["images"] = {role: (ref, hue + shift["hue"], sat * shift["saturation"] / 100,
                                     val * shift["brightness"] / 100)
                              for role, (ref, hue, sat, val) in full["images"].items()}
    else:
        dark = BUILTIN["Dark"]
        full = {"colors": dict(dark["colors"]), "curves": list(dark["curves"]),
                "styles": list(dark["styles"]), "images": {}}
    full["colors"].update(own.get("colors", {}))
    for key in ("curves", "styles"):
        if own.get(key):
            full[key] = list(own[key])
    for role, ref in own.get("images", {}).items():
        if ref:
            full["images"][role] = (ref, 0, 1.0, 1.0)
        else:                                          # "" takes an inherited picture away
            full["images"].pop(role, None)
    full["name"] = name
    return full


def load(name):
    """A full theme; unknown or damaged entries fall back to the default one."""
    return resolve(spec(name) or spec(DEFAULT))


current = load(DEFAULT)         # the theme in use


def builds_on(name, other):
    """Is `other` somewhere underneath the theme `name`?"""
    seen = set()
    while name and name not in seen:
        seen.add(name)
        name = (spec(name) or {}).get("base", "")
        if name == other:
            return True
    return False


def standalone(own):
    """The same look with no base: everything written out."""
    full = resolve(own)
    return {"name": own["name"], "base": "", "shift": dict(NO_SHIFT), "colors": full["colors"],
            "curves": full["curves"], "styles": full["styles"],
            "images": {role: _shifted_file(*image) if image[1:] != (0, 1.0, 1.0) else image[0]
                       for role, image in full["images"].items()}}


def on_base(own, base):
    """The same theme rebuilt on `base` (""): what already matches the base is taken from it."""
    if not base:
        return standalone(own)
    if own.get("base"):                                # changing the base keeps one's own choices
        return dict(own, base=base)
    under = resolve(spec(base))
    out = dict(own, base=base, shift=dict(NO_SHIFT))
    out["colors"] = {k: v for k, v in own.get("colors", {}).items()
                     if QColor(v) != QColor(under["colors"][k])}
    for key in ("curves", "styles"):
        if out.get(key) == under[key]:
            del out[key]
    out["images"] = {role: ref for role, ref in own.get("images", {}).items()
                     if under["images"].get(role, ("",))[0] != ref}
    return out


def save(theme):
    """Stores a theme as described by spec(): only what it sets itself."""
    name = re.sub(r'[\\/:*?"<>|]', "", theme["name"]).strip()
    if not name or name in BUILTIN:
        raise ValueError("Choose a different theme name.")
    folder = theme_folders()[0]
    folder.mkdir(parents=True, exist_ok=True)
    images = {}
    for role, ref in theme.get("images", {}).items():      # pictures travel with the theme
        source = Path(ref)
        if ref and not ref.startswith("builtin:") and source.is_file():
            target = folder / "images" / f"{name} {role}{source.suffix.lower()}"
            if source.resolve() != target.resolve():
                target.parent.mkdir(exist_ok=True)
                shutil.copyfile(source, target)
            ref = f"images/{target.name}"
        images[role] = ref
    data = {"format": formats.THEME, "app_version": VERSION,
            **{k: v for k, v in theme.items() if k not in ("name", "format", "app_version")}}
    data["images"] = images
    if not data.get("base"):
        data.pop("base", None)
        data.pop("shift", None)
    (folder / f"{name}.json").write_text(json.dumps(data, indent=1), encoding="utf-8")
    return name


def delete(name):
    """Removes a theme of one's own. Themes built on it keep their look."""
    if name in BUILTIN:
        return
    for other in names():
        if other not in BUILTIN and (spec(other) or {}).get("base") == name:
            save(standalone(spec(other)))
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
def _drawn(ref):
    """The file of a picture that comes with the app, drawn on first use."""
    path = _folder / "cache" / f"{ref[8:]}.v3.png"
    if not path.is_file():
        path.parent.mkdir(parents=True, exist_ok=True)
        family, role = ref[8:].split("_", 1)
        theme_art.draw(family, role).save(str(path))
    return str(path)


def _shifted_file(ref, hue, saturation, brightness):
    """A file with the picture `ref`, its colors shifted like the theme's."""
    path = _drawn(ref) if ref.startswith("builtin:") else ref
    if (hue % 360, saturation, brightness) == (0, 1.0, 1.0) or not Path(path).is_file():
        return path if Path(path).is_file() else ""
    key = f"{path}|{Path(path).stat().st_mtime_ns}|{hue % 360}|{saturation:.3f}|{brightness:.3f}"
    target = _folder / "cache" / f"shift-{hashlib.sha1(key.encode('utf-8')).hexdigest()[:16]}.png"
    if not target.is_file():
        image = QImage(path).convertToFormat(QImage.Format_RGBA8888)
        if image.isNull():
            return path
        w, h, line = image.width(), image.height(), image.bytesPerLine()
        pixels = np.frombuffer(image.constBits(), np.uint8).reshape(h, line)[:, :w * 4].reshape(h, w, 4)
        hsv = cv2.cvtColor(pixels[..., :3].astype(np.float32) / 255, cv2.COLOR_RGB2HSV)
        hsv[..., 0] = (hsv[..., 0] + hue) % 360
        hsv[..., 1] = np.clip(hsv[..., 1] * saturation, 0, 1)
        hsv[..., 2] = np.clip(hsv[..., 2] * brightness, 0, 1)
        rgb = np.clip(cv2.cvtColor(hsv, cv2.COLOR_HSV2RGB) * 255 + 0.5, 0, 255).astype(np.uint8)
        out = np.ascontiguousarray(np.dstack([rgb, pixels[..., 3]]))
        target.parent.mkdir(parents=True, exist_ok=True)
        QImage(out.data, w, h, w * 4, QImage.Format_RGBA8888).save(str(target))
    return str(target)


def image_path(role):
    image = current["images"].get(role)
    return _shifted_file(*image) if image and image[0] else ""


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


def readable_on(color):
    """White or near-black, whichever shows better on `color`."""
    light = 0.299 * color.redF() + 0.587 * color.greenF() + 0.114 * color.blueF()
    return "#17171a" if light > 0.6 else "#ffffff"


def stylesheet():
    col = lambda k: c(k).name()
    css = f"""
QGroupBox {{ background: {col('panel')}; border: 1px solid {col('border')}; border-radius: 6px;
             margin-top: 2.4em; padding: 6px; font-weight: bold; }}
QGroupBox::title {{ subcontrol-origin: margin; left: 0px; top: 4px; padding: 4px 10px;
                    border-radius: 4px; }}
QGroupBox QLabel, QGroupBox QCheckBox {{ font-weight: normal; }}
"""
    for kind in ("video", "properties", "timing", "mask"):
        css += (f"QGroupBox#{kind}::title {{ background: {col('group_' + kind)}; "
                f"color: {readable_on(c('group_' + kind))}; }}\n")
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
