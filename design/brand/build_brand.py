"""Builds every production RemindAm brand asset from one geometry.

Run from the repository root:

    REMINDAM_BRAND_FONTS=/path/to/fonts python3 design/brand/build_brand.py

Needs Python 3.10+, fonttools, uharfbuzz, cairosvg and Pillow. The fonts
folder must hold `fraunces_Fraunces[SOFT,WONK,opsz,wght].ttf` from
github.com/google/fonts (ofl/fraunces). Outputs:

- design/brand/final/      SVG masters and preview sheets
- app/android/.../res/     launcher icons (legacy, adaptive, themed)
- app/ios/.../AppIcon      iOS icon set
- web/public/              favicon, touch icons, social preview

The mark: four upright strokes and one diagonal that crosses them, the way
a counted group of five is closed by hand. The diagonal cuts a clear gap
through the strokes, so the mark reads in one colour and at 16 px with the
same five strokes used at every size.
"""

import io
import json
import os
from pathlib import Path

import cairosvg
import uharfbuzz as hb
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
FINAL = ROOT / "design/brand/final"
FONTS = Path(os.environ.get("REMINDAM_BRAND_FONTS", ROOT / "design/brand/fonts"))

INK = "#14213D"
PAPER = "#FBF8F1"
GREEN = "#1E8E5A"        # diagonal on light backgrounds
GREEN_ON_DARK = "#4CC38A"

# Geometry on a 96-unit square. Values were tuned by rendering at 16, 20,
# 24 and 48 px: wider strokes and gaps than the exploration, and a 29 degree
# diagonal that removes the first stroke's lower end cleanly, as a hand-drawn
# tally does, instead of leaving a sliver. check_no_slivers() enforces this.
STROKE = 13
GAP = 8.5
TOP, BOTTOM = 20, 76
DIAG = ((7, 76), (89, 30))
CUT = 3.0               # clear space each side of the diagonal

BAR_XS = [(96 - (4 * STROKE + 3 * GAP)) / 2 + i * (STROKE + GAP) for i in range(4)]


def _band_outline():
    """Outline of the diagonal plus its clear space, as a polygon. The
    strokes are clipped to everything outside it (even-odd rule), which
    cuts a real gap that stays transparent on any background."""
    import math
    (x1, y1), (x2, y2) = DIAG
    dx, dy = x2 - x1, y2 - y1
    length = math.hypot(dx, dy)
    ux, uy = dx / length, dy / length
    nx, ny = -uy, ux
    h = STROKE / 2 + CUT
    ax, ay = x1 - ux * h, y1 - uy * h      # extend past both ends
    bx, by = x2 + ux * h, y2 + uy * h
    pts = [(ax + nx * h, ay + ny * h), (bx + nx * h, by + ny * h),
           (bx - nx * h, by - ny * h), (ax - nx * h, ay - ny * h)]
    return "M" + " L".join(f"{x:.3f} {y:.3f}" for x, y in pts) + " Z"


def symbol(fg, diag=None, uid="m"):
    """SVG elements for the mark. `diag` defaults to `fg` (one colour)."""
    diag = diag or fg
    (x1, y1), (x2, y2) = DIAG
    bars = "".join(
        f'<rect x="{x:.2f}" y="{TOP}" width="{STROKE}" height="{BOTTOM - TOP}" '
        f'rx="{STROKE / 2}" fill="{fg}"/>'
        for x in BAR_XS
    )
    return (
        f'<defs><clipPath id="{uid}"><path clip-rule="evenodd" '
        f'd="M-8 -8 H104 V104 H-8 Z {_band_outline()}"/></clipPath></defs>'
        f'<g clip-path="url(#{uid})">{bars}</g>'
        f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{diag}" '
        f'stroke-width="{STROKE}" stroke-linecap="round"/>'
    )


def check_no_slivers(min_share=0.003):
    """Fails the build if the diagonal leaves a fragment of a stroke smaller
    than `min_share` of the canvas. Such slivers turn to noise at 16 px."""
    im = png(svg(96, 96, symbol("#000000", "none", "chk")), 480)
    alpha = im.split()[3].point(lambda v: 255 if v > 128 else 0)
    w, h = alpha.size
    px = alpha.load()
    seen = set()
    for y in range(h):
        for x in range(w):
            if not px[x, y] or (x, y) in seen:
                continue
            stack, size = [(x, y)], 0
            seen.add((x, y))
            while stack:
                cx, cy = stack.pop()
                size += 1
                for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                    if 0 <= nx < w and 0 <= ny < h and px[nx, ny] and (nx, ny) not in seen:
                        seen.add((nx, ny))
                        stack.append((nx, ny))
            if size < min_share * w * h:
                raise SystemExit(f"Stroke fragment of {size} px near ({x}, {y}); adjust DIAG or CUT")


def svg(w, h, body, bg=None):
    rect = f'<rect width="{w}" height="{h}" fill="{bg}"/>' if bg else ""
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w:.2f} {h:.2f}" '
            f'width="{w:.2f}" height="{h:.2f}">{rect}{body}</svg>')


def png(svg_text, size_w, size_h=None):
    data = cairosvg.svg2png(bytestring=svg_text.encode(), output_width=size_w, output_height=size_h)
    return Image.open(io.BytesIO(data)).convert("RGBA")


# ---------------------------------------------------------------- wordmark
# Fraunces at weight 600 and optical size 48: sturdier serifs than the
# display cut, which keeps "RemindAm" clear when the lockup is small.
FONT_FILE = "fraunces_Fraunces[SOFT,WONK,opsz,wght].ttf"
AXES = {"wght": 600, "opsz": 48, "SOFT": 30, "WONK": 0}
TRACKING = -6           # per 1000 em, applied after HarfBuzz kerning


def wordmark(fill, cap_height=40):
    """Returns (svg elements, width, height) with the cap height in units."""
    font = TTFont(FONTS / FONT_FILE)
    inst = instantiateVariableFont(font, AXES, inplace=False)
    buf = io.BytesIO()
    inst.save(buf)
    face = hb.Face(buf.getvalue())
    hfont = hb.Font(face)
    upem = face.upem
    hfont.scale = (upem, upem)
    text = hb.Buffer()
    text.add_str("RemindAm")
    text.guess_segment_properties()
    hb.shape(hfont, text, {"kern": True})
    glyphs, order = inst.getGlyphSet(), inst.getGlyphOrder()
    pen = SVGPathPen(glyphs)
    x = 0
    for info, pos in zip(text.glyph_infos, text.glyph_positions):
        glyphs[order[info.codepoint]].draw(TransformPen(pen, (1, 0, 0, -1, x + pos.x_offset, 0)))
        x += pos.x_advance + TRACKING * upem / 1000
    cap = inst["OS/2"].sCapHeight
    descent = -inst["OS/2"].sTypoDescender
    s = cap_height / cap
    height = cap_height + descent * s
    body = f'<path d="{pen.getCommands()}" fill="{fill}" transform="translate(0 {cap_height}) scale({s:.6f})"/>'
    return body, x * s, height


def lockup(fg, diag, bg=None, uid="l"):
    """Horizontal lockup. Symbol 96 tall; wordmark cap height 40 (ratio 2.4);
    gap 12 units between the mark's ink and the wordmark."""
    word, ww, _ = wordmark(fg)
    ink_right = DIAG[1][0] + STROKE / 2
    x_word = ink_right + 12
    body = symbol(fg, diag, uid) + f'<g transform="translate({x_word:.2f} {48 - 20})">{word}</g>'
    return svg(x_word + ww + 8, 96, body, bg)


# ---------------------------------------------------------------- icons
def tile(size, *, dark=False, mono=False, rounded=True, scale=0.62):
    bg = INK if dark else PAPER
    fg = PAPER if dark else INK
    diag = fg if mono else (GREEN_ON_DARK if dark else GREEN)
    radius = 21 if rounded else 0
    off = 48 * (1 - scale)
    body = (f'<rect width="96" height="96" rx="{radius}" fill="{bg}"/>'
            f'<g transform="translate({off:.3f} {off:.3f}) scale({scale})">{symbol(fg, diag, "t")}</g>')
    return png(svg(96, 96, body), size)


def adaptive_layer(size, *, mono=False):
    # Adaptive icons draw on a 108 dp canvas; launchers may crop to a
    # 66 dp circle. Scale 0.56 keeps every stroke inside that circle.
    fg = "#FFFFFF" if mono else INK
    diag = "#FFFFFF" if mono else GREEN
    s = 0.56 * 96 / 108
    off = 48 * (1 - s)
    body = f'<g transform="translate({off:.3f} {off:.3f}) scale({s:.4f})">{symbol(fg, diag, "a")}</g>'
    return png(svg(96, 96, body), size)


def save(img, path, rgb=False):
    path.parent.mkdir(parents=True, exist_ok=True)
    (img.convert("RGB") if rgb else img).save(path, optimize=True)


def build_masters():
    FINAL.mkdir(parents=True, exist_ok=True)
    masters = {
        "symbol.svg": svg(96, 96, symbol(INK, GREEN)),
        "symbol-dark.svg": svg(96, 96, symbol(PAPER, GREEN_ON_DARK), INK),
        "symbol-mono.svg": svg(96, 96, symbol(INK)),
        "symbol-reversed.svg": svg(96, 96, symbol("#FFFFFF"), "#111111"),
        "lockup.svg": lockup(INK, GREEN),
        "lockup-dark.svg": lockup(PAPER, GREEN_ON_DARK, INK),
        "lockup-mono.svg": lockup(INK, INK),
        "lockup-reversed.svg": lockup("#FFFFFF", "#FFFFFF", "#111111"),
    }
    word, ww, wh = wordmark(INK)
    masters["wordmark.svg"] = svg(ww + 2, wh, word)
    for name, text in masters.items():
        (FINAL / name).write_text(text + "\n")


def build_android():
    res = ROOT / "app/android/app/src/main/res"
    for name, f in {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}.items():
        d = res / f"mipmap-{name}"
        save(tile(int(48 * f)), d / "ic_launcher.png")
        save(adaptive_layer(int(108 * f)), d / "ic_launcher_foreground.png")
        save(adaptive_layer(int(108 * f), mono=True), d / "ic_launcher_monochrome.png")
    (res / "values/ic_launcher_background.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
        f'    <color name="ic_launcher_background">{PAPER}</color>\n</resources>\n')


def build_ios():
    d = ROOT / "app/ios/Runner/Assets.xcassets/AppIcon.appiconset"
    for item in json.loads((d / "Contents.json").read_text())["images"]:
        px = round(float(item["size"].split("x")[0]) * int(item["scale"].rstrip("x")))
        # Opaque and square: iOS applies its own corner mask.
        save(tile(px, rounded=False), d / item["filename"], rgb=True)


def build_web():
    web = ROOT / "web/public"
    (web / "favicon.svg").write_text(svg(96, 96, f'<rect width="96" height="96" rx="20" fill="{PAPER}"/>'
                                         f'<g transform="translate(6 6) scale(0.875)">{symbol(INK, GREEN, "f")}</g>') + "\n")
    ico = tile(48, scale=0.8)
    ico.save(web / "favicon.ico", sizes=[(16, 16), (32, 32), (48, 48)])
    save(tile(180, rounded=False, scale=0.66), web / "apple-touch-icon.png", rgb=True)
    save(tile(192, scale=0.66), web / "icon-192.png")
    save(tile(512, scale=0.66), web / "icon-512.png")
    # Social preview: brand only. It never shows customer or balance data,
    # so a shared statement link cannot leak a debt through its preview.
    lock = lockup(INK, GREEN)
    lock_w = float(lock.split('width="')[1].split('"')[0])
    target_w = 760
    k = target_w / lock_w
    inner = lock[lock.index(">") + 1:lock.rindex("</svg>")]
    body = f'<g transform="translate({(1200 - target_w) / 2:.1f} 200) scale({k:.4f})">{inner}</g>'
    card = png(svg(1200, 630, body, PAPER), 1200, 630)
    draw = ImageDraw.Draw(card)
    tagline = ImageFont.truetype(str(FONTS / FONT_FILE), 40)
    wanted = {"Weight": 480, "Optical Size": 36, "Softness": 30, "Wonky": 0}
    tagline.set_variation_by_axes([wanted.get(a["name"].decode() if isinstance(a["name"], bytes) else a["name"], a["default"])
                                   for a in tagline.get_variation_axes()])
    text = "A simple credit book for your shop."
    w = draw.textlength(text, font=tagline)
    draw.text(((1200 - w) / 2, 440), text, fill=INK, font=tagline)
    save(card, web / "social-card.png", rgb=True)


def build_previews():
    font = ImageFont.truetype(str(FONTS / FONT_FILE), 20)
    sheet = Image.new("RGB", (1400, 920), (236, 234, 228))
    d = ImageDraw.Draw(sheet)
    d.text((30, 18), "RemindAm · Tally close (final)", fill=INK, font=font)
    x = 30
    for label, text in [("Light", svg(96, 96, symbol(INK, GREEN), PAPER)),
                        ("Dark", svg(96, 96, symbol(PAPER, GREEN_ON_DARK), INK)),
                        ("Mono", svg(96, 96, symbol("#111111"), "#FFFFFF")),
                        ("Reversed", svg(96, 96, symbol("#FFFFFF"), "#111111"))]:
        sheet.paste(png(text, 180), (x, 60)); d.text((x, 246), label, fill=INK, font=font); x += 200
    # Bare symbol at real pixel sizes (favicon and in-app use), each zoomed
    # 4x with nearest-neighbour scaling so the pixels can be inspected.
    x = 30
    for s_px in (16, 20, 24, 48):
        for row, (fg, diag, bgc) in enumerate([(INK, GREEN, PAPER), (PAPER, GREEN_ON_DARK, INK), ("#111111", None, "#FFFFFF")]):
            im = png(svg(96, 96, symbol(fg, diag, f"p{s_px}{row}"), bgc), s_px)
            sheet.paste(im, (850 + x - 30, 60 + row * 52), im)
            z = im.resize((s_px * 4, s_px * 4), Image.NEAREST)
            sheet.paste(z, (30 + (x - 30) * 4, 300 + row * 200), z)
        x += s_px + 14
    themed = adaptive_layer(108, mono=True)
    bgc = Image.new("RGBA", themed.size, (58, 90, 70, 255)); bgc.alpha_composite(themed)
    m = Image.new("L", themed.size, 0); ImageDraw.Draw(m).ellipse([0, 0, 107, 107], fill=255)
    sheet.paste(bgc.convert("RGB"), (1250, 60), m)
    d.text((850, 222), "16 · 20 · 24 · 48 px: light, dark, one colour", fill=INK, font=font)
    launcher = tile(144)
    sheet.paste(launcher, (1200, 250), launcher)
    sheet.paste(png(lockup(INK, GREEN, PAPER), 560), (720, 440))
    sheet.paste(png(lockup(PAPER, GREEN_ON_DARK, INK), 560), (720, 580))
    sheet.paste(png(lockup("#111111", "#111111", "#FFFFFF"), 560), (720, 720))
    sheet.save(FINAL / "preview.png")


if __name__ == "__main__":
    check_no_slivers()
    build_masters()
    build_android()
    build_ios()
    build_web()
    build_previews()
    print("brand assets written")
