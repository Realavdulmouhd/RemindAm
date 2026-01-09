"""RemindAm logo explorations: three directions as SVG masters plus previews.

Every symbol is drawn on a 96 x 96 unit grid with an 8-unit module. Wordmarks
are real font outlines (shaped with HarfBuzz, so kerning is applied), so the
SVGs do not depend on the font being installed.
"""
import io, sys
from pathlib import Path
import cairosvg
import uharfbuzz as hb
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from PIL import Image, ImageDraw, ImageFont

import os

# Writes into design/brand/explorations/. Font files are not committed:
# download them from github.com/google/fonts (ofl/fraunces, ofl/bricolagegrotesque,
# ofl/manrope), name them as in CONCEPTS, and point REMINDAM_BRAND_FONTS at
# the folder. Run with: python3 make_brand.py
OUT = Path(__file__).parent
FONTS = Path(os.environ.get("REMINDAM_BRAND_FONTS", Path(__file__).parents[1] / "fonts"))

INK = "#14213D"     # navy ink
PAPER = "#FBF8F1"   # warm paper
RUST = "#C44E24"    # credit
GREEN = "#1E9E63"   # paid / settled
MARIGOLD = "#E8A33D"

# ---------------------------------------------------------------- symbols
# Each returns SVG elements for a 96-unit square. `mono` draws one colour.

def tally(fg, mono=False, accent=GREEN, bg=None, bars=4):
    """A: Tally close. Upright strokes are the record; the diagonal stroke
    closes the group, the way a settled count is marked by hand. Below
    24 px use bars=3 so the strokes stay apart."""
    xs = {4: (22, 36, 50, 64), 3: (26, 43.5, 61)}[bars]
    w = 9 if bars == 4 else 11
    out = "".join(
        f'<rect x="{x}" y="22" width="{w}" height="52" rx="{w/2}" fill="{fg}"/>' for x in xs
    )
    sw = 9 if bars == 4 else 11
    if mono:
        # Knock a gap around the diagonal so it still reads in one colour.
        out += (f'<line x1="16" y1="70" x2="80" y2="26" stroke="{bg or "#FFFFFF"}" '
                f'stroke-width="{sw + 8}" stroke-linecap="round"/>')
    out += (f'<line x1="16" y1="70" x2="80" y2="26" stroke="{fg if mono else accent}" '
            f'stroke-width="{sw}" stroke-linecap="round"/>')
    return out


def folded_r(fg, mono=False, accent=RUST, bg=None):
    """B: Folded R. One paper strip rises as the stem, curls over into the
    bowl, then folds under and runs down as the leg, like a slip tucked into
    a book. The leg starts beneath the bowl with a square end, so the fold
    shows as an overlap rather than a join."""
    leg = (f'<path d="M46 50 L68 80" fill="none" stroke="{fg if mono else accent}" '
           f'stroke-width="12" stroke-linecap="round"/>')
    gap = (f'<path d="M30 80 V30 Q30 18 42 18 H50 A15 15 0 0 1 50 48 H38" fill="none" '
           f'stroke="{bg or "#FFFFFF"}" stroke-width="20" stroke-linecap="round" stroke-linejoin="round"/>') if mono else ""
    strip = (f'<path d="M30 80 V30 Q30 18 42 18 H50 A15 15 0 0 1 50 48 H38" '
             f'fill="none" stroke="{fg}" stroke-width="12" stroke-linecap="round" stroke-linejoin="round"/>')
    # Leg first, strip on top: the strip folds over the leg.
    return leg + gap + strip


def round_trip(fg, mono=False, out=RUST, back=GREEN, bg=None):
    """C: Round trip. A line leaves to the right (credit given), turns, and
    comes back (payment) to stop at a dot just short of where it began.
    The dot is the settled balance; the gap keeps the shape open and easy
    to read at small sizes."""
    if mono:
        path = (f'<path d="M22 32 H56 A18 18 0 0 1 56 68 H40" fill="none" stroke="{fg}" '
                f'stroke-width="12" stroke-linecap="round"/>')
        return path + f'<circle cx="24" cy="68" r="7" fill="{fg}"/>'
    top = (f'<path d="M22 32 H56 A18 18 0 0 1 74 50" fill="none" stroke="{out}" '
           f'stroke-width="12" stroke-linecap="round"/>')
    bottom = (f'<path d="M74 50 A18 18 0 0 1 56 68 H40" fill="none" stroke="{back}" '
              f'stroke-width="12" stroke-linecap="round"/>')
    return top + bottom + f'<circle cx="24" cy="68" r="7" fill="{fg}"/>'


CONCEPTS = {
    "a_tally": dict(name="Tally close", symbol=tally,
                    font="fraunces_Fraunces[SOFT,WONK,opsz,wght].ttf",
                    axes={"wght": 600, "opsz": 72, "SOFT": 50, "WONK": 0},
                    font_name="Fraunces", tracking=-10),
    "b_folded_r": dict(name="Folded R", symbol=folded_r,
                       font="bricolagegrotesque_BricolageGrotesque[opsz,wdth,wght].ttf",
                       axes={"wght": 700, "opsz": 48, "wdth": 92},
                       font_name="Bricolage Grotesque", tracking=-10),
    "c_round_trip": dict(name="Round trip", symbol=round_trip,
                         font="manrope_Manrope[wght].ttf", axes={"wght": 760},
                         font_name="Manrope", tracking=-12),
}

# --------------------------------------------------------------- wordmark

def wordmark_path(cfg, text="RemindAm"):
    """Returns (svg path d, width, cap height) in font units at size 1000."""
    tt = TTFont(FONTS / cfg["font"])
    inst = instantiateVariableFont(tt, cfg["axes"], inplace=False)
    buf = io.BytesIO(); inst.save(buf); data = buf.getvalue()
    face = hb.Face(data); font = hb.Font(face)
    upem = face.upem
    font.scale = (upem, upem)
    b = hb.Buffer(); b.add_str(text); b.guess_segment_properties()
    hb.shape(font, b, {"kern": True, "liga": True})
    glyphset = inst.getGlyphSet()
    order = inst.getGlyphOrder()
    pen = SVGPathPen(glyphset)
    x = 0
    for info, pos in zip(b.glyph_infos, b.glyph_positions):
        name = order[info.codepoint]
        t = TransformPen(pen, (1, 0, 0, -1, x + pos.x_offset, 0))
        glyphset[name].draw(t)
        x += pos.x_advance + cfg["tracking"] * upem / 1000
    cap = inst["OS/2"].sCapHeight or int(upem * 0.7)
    return pen.getCommands(), x, cap, upem


def svg_doc(w, h, body, bg=None):
    rect = f'<rect width="{w}" height="{h}" fill="{bg}"/>' if bg else ""
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}">{rect}{body}</svg>'


def wordmark_svg(cfg, colour, height=48):
    d, width, cap, upem = wordmark_path(cfg)
    s = height / cap  # cap height becomes `height` units
    w = width * s
    body = f'<path d="{d}" fill="{colour}" transform="translate(0 {height}) scale({s})"/>'
    return body, w, height


def lockup_svg(cfg, fg, mono=False, bg=None):
    sym = cfg["symbol"](fg, mono=mono, bg=bg)
    word, ww, wh = wordmark_svg(cfg, fg, height=40)
    # Symbol 96 high; wordmark cap height 40, centred; gap = one module (16).
    body = f'<g>{sym}</g><g transform="translate({96 + 8} {48 - wh / 2})">{word}</g>'
    return svg_doc(int(96 + 8 + ww + 16), 96, body, bg)


def render(svg, w=None):
    return Image.open(io.BytesIO(cairosvg.svg2png(bytestring=svg.encode(), output_width=w))).convert("RGBA")


def tile(cfg, size, mono=False):
    small = size <= 24 and cfg["symbol"] is tally
    """Launcher-style tile: symbol scaled into the central 66% safe zone."""
    if mono:
        bg = "#3C5A46"
        sym = cfg["symbol"]("#FFFFFF", mono=True, bg=bg)
    else:
        sym = tally(INK, bars=3) if small else cfg["symbol"](INK, mono=False)
        bg = PAPER
    body = (f'<rect width="96" height="96" rx="21" fill="{bg}"/>'
            f'<g transform="translate(16.3 16.3) scale(0.66)">{sym}</g>')
    return render(svg_doc(96, 96, body), size)


def main():
    fnt = ImageFont.truetype(str(FONTS / "manrope_Manrope[wght].ttf"), 22)
    small = ImageFont.truetype(str(FONTS / "manrope_Manrope[wght].ttf"), 16)
    sheets = []
    for key, cfg in CONCEPTS.items():
        d = OUT / key; d.mkdir(exist_ok=True)
        (d / "symbol.svg").write_text(svg_doc(96, 96, cfg["symbol"](INK)))
        (d / "symbol-mono.svg").write_text(svg_doc(96, 96, cfg["symbol"](INK, mono=True, bg="#FFFFFF")))
        if cfg["symbol"] is tally:
            (d / "symbol-small.svg").write_text(svg_doc(96, 96, tally(INK, bars=3)))
        word, ww, wh = wordmark_svg(cfg, INK)
        (d / "wordmark.svg").write_text(svg_doc(int(ww) + 2, wh + 14, f'<g transform="translate(0 2)">{word}</g>'))
        (d / "lockup.svg").write_text(lockup_svg(cfg, INK))
        (d / "lockup-dark.svg").write_text(lockup_svg(cfg, PAPER, bg=INK))

        sheet = Image.new("RGB", (1400, 760), (238, 236, 230))
        dr = ImageDraw.Draw(sheet)
        dr.text((30, 20), f"{cfg['name']}  ·  wordmark: {cfg['font_name']} (SIL OFL 1.1)", fill=INK, font=fnt)
        # Symbol light / dark / mono black / mono white
        x = 30
        for label, svg in [
            ("Light", svg_doc(96, 96, cfg["symbol"](INK), PAPER)),
            ("Dark", svg_doc(96, 96, cfg["symbol"](PAPER), INK)),
            ("Mono", svg_doc(96, 96, cfg["symbol"]("#111111", mono=True, bg="#FFFFFF"), "#FFFFFF")),
            ("Mono reversed", svg_doc(96, 96, cfg["symbol"]("#FFFFFF", mono=True, bg="#111111"), "#111111")),
        ]:
            sheet.paste(render(svg, 200), (x, 70))
            dr.text((x, 276), label, fill=INK, font=small)
            x += 220
        # Launcher tiles at real pixel sizes, plus 3x zoom of the 24 px one.
        tx = 920
        for s in (64, 48, 32, 24, 16):
            im = tile(cfg, s); sheet.paste(im, (tx, 70 + (64 - s)), im); tx += s + 14
        z = tile(cfg, 24).resize((96, 96), Image.NEAREST); sheet.paste(z, (920, 160), z)
        mz = tile(cfg, 48, mono=True); sheet.paste(mz, (1030, 160), mz)
        dr.text((920, 262), "Launcher sizes 64–16 px · 24 px zoomed · themed", fill=INK, font=small)
        # Wordmark and lockups
        sheet.paste(render(svg_doc(int(ww) + 2, wh + 14, f'<g transform="translate(0 2)">{word}</g>', PAPER), 420), (30, 320))
        l1 = render(lockup_svg(cfg, INK, bg=PAPER), 620); sheet.paste(l1, (30, 430))
        l2 = render(lockup_svg(cfg, PAPER, bg=INK), 620); sheet.paste(l2, (690, 430))
        l3 = render(lockup_svg(cfg, "#111111", mono=True, bg="#FFFFFF"), 420); sheet.paste(l3, (30, 620))
        dr.text((470, 330), "Wordmark", fill=INK, font=small)
        dr.text((470, 640), "Mono lockup", fill=INK, font=small)
        sheet.save(d / "sheet.png")
        sheets.append(sheet)
    # Side-by-side comparison of the three symbols and lockups.
    cmp = Image.new("RGB", (1400, 560), (238, 236, 230))
    dr = ImageDraw.Draw(cmp)
    for i, (key, cfg) in enumerate(CONCEPTS.items()):
        x = 30 + i * 460
        dr.text((x, 20), f"{'ABC'[i]}  {cfg['name']}", fill=INK, font=fnt)
        cmp.paste(render(svg_doc(96, 96, cfg["symbol"](INK), PAPER), 180), (x, 60))
        cmp.paste(render(svg_doc(96, 96, cfg["symbol"](PAPER), INK), 180), (x + 200, 60))
        cmp.paste(render(lockup_svg(cfg, INK, bg=PAPER), 420), (x, 270))
        cmp.paste(render(lockup_svg(cfg, PAPER, bg=INK), 420), (x, 390))
        for j, sz in enumerate((48, 32, 24)):
            im = tile(cfg, sz); cmp.paste(im, (x + 200 + j * 60, 250 - sz), im)
    cmp.save(OUT / "compare.png")
    print("done")


if __name__ == "__main__":
    main()
