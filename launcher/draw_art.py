"""Draws Rubedo's icon (a red violet as a mesh) and the loading screen art as vector graphics, then renders them.

python draw_art.py [preview.png]      (needs PySide6, numpy and Pillow)"""
import io, os, sys
os.environ["QT_QPA_PLATFORM"] = "offscreen"
from PySide6.QtCore import QByteArray, QBuffer, QIODevice, Qt
from PySide6.QtGui import QImage, QPainter, QGuiApplication
from PySide6.QtSvg import QSvgRenderer
from PIL import Image
from bloom import mesh_svg
app = QGuiApplication([])
A = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'rubedo', 'assets', '')

def icon_svg(size):
    """The same blossom for an icon drawn at `size` pixels: the smaller, the coarser the mesh."""
    if size <= 32:
        look = dict(cells=(3, 2), wire=0, rim_width=2.6, glow=0.08, rim_color='#ff6675')
    elif size <= 64:
        look = dict(cells=(4, 2), wire=0.45, rim_width=1.3, glow=0.06)
    else:
        look = dict(cells=(6, 4), wire=0.25, rim_width=0.6, glow=0.03)
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">'
            + mesh_svg(box=(1.5, 1.5, 62.5, 62.5), **look) + '</svg>')     # the loading screen's view

def splash_svg():
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 480 480">'
            '<rect width="480" height="480" fill="#241315"/>'
            '<circle cx="240" cy="232" r="176" fill="#2b161a"/><circle cx="240" cy="232" r="128" fill="#33181d"/>'
            + mesh_svg() + '</svg>')

def render(svg, size):
    r = QSvgRenderer(QByteArray(svg.encode()))
    img = QImage(size, size, QImage.Format_ARGB32_Premultiplied); img.fill(Qt.transparent)
    p = QPainter(img); p.setRenderHint(QPainter.Antialiasing); r.render(p); p.end()
    data = QByteArray(); buf = QBuffer(data); buf.open(QIODevice.WriteOnly); img.save(buf, "PNG")
    return Image.open(io.BytesIO(bytes(data))).convert("RGBA")

open(A + 'icon.svg', 'w').write(icon_svg(256))
open(A + 'loading.svg', 'w').write(splash_svg())
sizes = [16, 20, 24, 32, 40, 48, 64, 128, 256]
frames = {n: render(icon_svg(n), n * 4).resize((n, n), Image.LANCZOS) for n in sizes}
frames[256].save(A + 'icon.ico', format='ICO', sizes=[(n, n) for n in sizes],
                 append_images=[frames[n] for n in sizes[:-1]], bitmap_format="bmp")
frames[256].save(A + 'icon.png', optimize=True)

# the loading screen, with the name set in outlines of its own so that it needs no font at run time
from PIL import ImageDraw, ImageFont
for side in (480, 960):
    im = render(splash_svg(), side * 2).convert("RGB").resize((side, side), Image.LANCZOS)
    d = ImageDraw.Draw(im)
    f = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf', side * 50 // 480)
    d.text((side / 2, side * 50 // 480), "Rubedo", font=f, fill=(255, 208, 213), anchor="mm")
    im.save(A + f'loading_{side}.png', optimize=True)

# a sheet to look at: the icon at its real sizes on dark and light, and enlarged
sheet = Image.new("RGB", (980, 500), "#888888")
sheet.paste(Image.open(A + 'loading_480.png'), (0, 0))
d = ImageDraw.Draw(sheet)
for row, bg in enumerate(("#1e1e22", "#f3f3f3")):
    d.rectangle((490, row * 90, 980, row * 90 + 90), fill=bg)
    x = 500
    for n in sizes[:7]:
        ico = Image.open(A + 'icon.ico'); ico.size = (n, n); ico.load()
        sheet.paste(ico, (x, row * 90 + 45 - n // 2), ico.convert("RGBA")); x += n + 18
big = frames[256]; sheet.paste(big, (510, 210), big)
small = frames[16].resize((128, 128), Image.NEAREST); sheet.paste(small, (810, 260), small)
sheet.save(sys.argv[1] if len(sys.argv) > 1 else os.devnull, format="PNG")
