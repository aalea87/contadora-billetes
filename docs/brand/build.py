"""Regenera los SVG de la marca y los íconos de Android, iOS y web.

Uso, desde la raíz del repositorio (requiere fonttools, pillow, Google Chrome y URW Gothic):
    python3 docs/brand/build.py
"""
import pathlib, re, shutil, subprocess, tempfile

from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.ttLib import TTFont
from PIL import Image

GREEN, IVORY, GOLD = "#0F3D30", "#F6F2E9", "#C8A04E"
FONTS = "/usr/share/fonts/opentype/urw-base35/URWGothic-%s.otf"
ROOT = pathlib.Path(__file__).resolve().parents[2]
SVG = ROOT / "docs/brand/svg"
RES = ROOT / "android/app/src/main/res"
IOS = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"

# Símbolo: tres billetes que forman una F. Caja: x 72..424, y 120..392.
TOP = "M192 120H424L392 192H160Z"
MID = "M148 220H340L308 292H116Z"
LOW = "M104 320H200L168 392H72Z"
CX, CY = 248, 256


def symbol(fg, accent):
    return f'<path d="{TOP}" fill="{accent}"/><path d="{MID}{LOW}" fill="{fg}"/>'


def outline(text, weight, size, x, baseline, fill, tracking=0):
    """Texto convertido a trazos: (svg, derecha, arriba, abajo)."""
    font = TTFont(FONTS % weight)
    glyphs, cmap, s = font.getGlyphSet(), font.getBestCmap(), size / font["head"].unitsPerEm
    out, top, bottom, right = [], baseline, baseline, x
    for ch in text:
        glyph = glyphs[cmap[ord(ch)]]
        path, box = SVGPathPen(glyphs), BoundsPen(glyphs)
        glyph.draw(path)
        glyph.draw(box)
        if box.bounds:
            out.append(f'<path transform="translate({x:.2f} {baseline}) scale({s:.5f} {-s:.5f})" d="{path.getCommands()}"/>')
            top = min(top, baseline - box.bounds[3] * s)
            bottom = max(bottom, baseline - box.bounds[1] * s)
            right = x + box.bounds[2] * s
        x += glyph.width * s + tracking
    return f'<g fill="{fill}">{"".join(out)}</g>', right, top, bottom


def document(body, x, y, w, h):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{x:.0f} {y:.0f} {w:.0f} {h:.0f}" '
            f'role="img" aria-label="fajo">{body}</svg>\n')


def lockup(fg, accent):
    # La "f" mide lo mismo que el símbolo y comparte su línea base.
    _, _, top, _ = outline("f", "Demi", 1000, 0, 0, fg)
    size = 272 / -top * 1000
    word, right, w_top, w_bottom = outline("fajo", "Demi", size, 496, 392, fg)
    tag, t_right, _, t_bottom = outline("CUENTA RÁPIDO", "Book", 54, 500, w_bottom + 70, fg, 17)
    m = 72  # área de respeto: el alto de un billete
    x, y = 72 - m, min(120, w_top) - m
    return document(symbol(fg, accent) + word + tag, x, y, max(right, t_right) + m - x, t_bottom + m - y)


def icon(radius):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512" width="1024" height="1024">'
            f'<rect width="512" height="512" rx="{radius}" fill="{GREEN}"/>'
            f'<g transform="translate(256 256) scale(.92) translate({-CX} {-CY})">{symbol(IVORY, GOLD)}</g></svg>')


def render(svg):
    chrome = shutil.which("google-chrome") or shutil.which("chromium")
    with tempfile.TemporaryDirectory() as d:
        page, png = pathlib.Path(d, "i.html"), pathlib.Path(d, "i.png")
        page.write_text(f'<body style="margin:0">{svg}')
        subprocess.run([chrome, "--headless=new", "--disable-gpu", "--hide-scrollbars",
                        "--default-background-color=00000000", "--window-size=1024,1024",
                        f"--screenshot={png}", page.as_uri()], check=True, capture_output=True)
        return Image.open(png).convert("RGBA")


def vector(top, rest):
    # Lienzo adaptable de 108 dp; la marca queda dentro del círculo seguro de 66 dp.
    k = 0.144
    paths = "".join(f'\n        <path android:fillColor="{c}" android:pathData="{d}" />'
                    for c, d in ((top, TOP), (rest, MID + LOW)))
    return f'''<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp" android:height="108dp"
    android:viewportWidth="108" android:viewportHeight="108">
    <group android:scaleX="{k}" android:scaleY="{k}"
        android:translateX="{54 - CX * k:.3f}" android:translateY="{54 - CY * k:.3f}">{paths}
    </group>
</vector>
'''


def main():
    SVG.mkdir(parents=True, exist_ok=True)
    mark = lambda fg, a: document(symbol(fg, a), 0, 48, 496, 416)
    files = {
        "fajo-simbolo.svg": mark(GREEN, GOLD),
        "fajo-simbolo-negativo.svg": mark(IVORY, GOLD),
        "fajo-simbolo-una-tinta.svg": mark("#000000", "#000000"),
        "fajo-logotipo.svg": lockup(GREEN, GOLD),
        "fajo-logotipo-negativo.svg": lockup(IVORY, GOLD),
        "fajo-logotipo-una-tinta.svg": lockup("#000000", "#000000"),
        "fajo-icono.svg": icon(0) + "\n",
    }
    for name, text in files.items():
        (SVG / name).write_text(text)

    rounded, square = render(icon(114)), render(icon(0)).convert("RGB")  # iOS no admite alfa
    for density, px in dict(mdpi=48, hdpi=72, xhdpi=96, xxhdpi=144, xxxhdpi=192).items():
        rounded.resize((px, px), Image.LANCZOS).save(RES / f"mipmap-{density}/ic_launcher.png")
    for png in IOS.glob("*.png"):
        side, scale = re.match(r"Icon-App-([\d.]+)x[\d.]+@(\d)x", png.name).groups()
        px = round(float(side) * int(scale))
        square.resize((px, px), Image.LANCZOS).save(png)
        assert Image.open(png).size == (px, px) and Image.open(png).mode == "RGB", png

    web = ROOT / "web"
    rounded.resize((32, 32), Image.LANCZOS).save(web / "favicon.png")
    for px in (192, 512):
        rounded.resize((px, px), Image.LANCZOS).save(web / f"icons/Icon-{px}.png")
        square.resize((px, px), Image.LANCZOS).save(web / f"icons/Icon-maskable-{px}.png")

    for folder in ("drawable", "mipmap-anydpi-v26", "values"):
        (RES / folder).mkdir(exist_ok=True)
    (RES / "drawable/ic_launcher_foreground.xml").write_text(vector(GOLD, IVORY))
    (RES / "drawable/ic_launcher_monochrome.xml").write_text(vector("#FFFFFF", "#FFFFFF"))
    (RES / "values/ic_launcher_background.xml").write_text(
        f'<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <color name="ic_launcher_background">{GREEN}</color>\n</resources>\n')
    (RES / "mipmap-anydpi-v26/ic_launcher.xml").write_text('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
    <monochrome android:drawable="@drawable/ic_launcher_monochrome" />
</adaptive-icon>
''')


if __name__ == "__main__":
    main()
