"""Draws the RemindAm launcher icon and writes every Android and iOS size.

Run from the app/ folder:  python3 tool/icons/make_icons.py
Needs Pillow. The output PNGs are committed, so a normal build does not run this.

The mark is a ledger page (cream, with a rust margin and ruled lines) on
navy, with a green tick badge for a settled or acknowledged balance.
"""

import json
from pathlib import Path

from PIL import Image, ImageDraw

NAVY = (20, 33, 61)
CREAM = (251, 248, 241)
RUST = (196, 78, 36)
LINE = (20, 33, 61, 70)
GREEN = (30, 158, 99)

S = 1024  # master canvas


def draw_mark(size, *, mono=False, background=True, scale=1.0):
    """Returns an RGBA image. [scale] shrinks the mark toward the centre,
    used to keep the adaptive-icon foreground inside its safe zone."""
    big = S * 4
    # The drawing below is laid out on a unit square; DX and DY move it so
    # the page and badge together sit in the centre.
    dx, dy = -0.052, -0.037

    def at(x, y):
        c = big / 2
        return (c + ((x + dx) * big - c) * scale, c + ((y + dy) * big - c) * scale)

    img = Image.new("RGBA", (big, big), NAVY + (255,) if background else (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    white = (255, 255, 255, 255)

    def box(x0, y0, x1, y1):
        return [*at(x0, y0), *at(x1, y1)]

    page = box(0.24, 0.17, 0.76, 0.80)
    d.rounded_rectangle(page, radius=0.06 * big * scale, fill=white if mono else CREAM)
    if not mono:
        margin = box(0.24, 0.17, 0.315, 0.80)
        d.rounded_rectangle(margin, radius=0.06 * big * scale, fill=RUST)
        d.rectangle(box(0.29, 0.17, 0.315, 0.80), fill=RUST)
        overlay = Image.new("RGBA", img.size, (0, 0, 0, 0))
        od = ImageDraw.Draw(overlay)
        for y in (0.33, 0.45, 0.57):
            od.rounded_rectangle(box(0.37, y, 0.68, y + 0.035), radius=0.02 * big * scale, fill=LINE)
        img = Image.alpha_composite(img, overlay)
        d = ImageDraw.Draw(img)

    # Tick badge overlapping the page's lower right corner.
    badge = box(0.56, 0.60, 0.84, 0.88)
    ring = box(0.535, 0.575, 0.865, 0.905)
    if mono:
        # Cut a gap around the badge so the silhouette still reads.
        d.ellipse(ring, fill=(0, 0, 0, 0))
        d.ellipse(badge, fill=white)
        tick_colour = (0, 0, 0, 0)
    else:
        d.ellipse(ring, fill=NAVY + (255,) if background else (0, 0, 0, 0))
        d.ellipse(badge, fill=GREEN)
        tick_colour = CREAM
    pts = [at(x, y) for x, y in [(0.635, 0.745), (0.69, 0.80), (0.78, 0.69)]]
    d.line(pts, fill=tick_colour, width=int(0.035 * big * scale), joint="curve")
    r = 0.0175 * big * scale
    for x, y in (pts[0], pts[-1]):
        d.ellipse([x - r, y - r, x + r, y + r], fill=tick_colour)

    return img.resize((size, size), Image.LANCZOS)


def save(img, path, rgb=False):
    path.parent.mkdir(parents=True, exist_ok=True)
    (img.convert("RGB") if rgb else img).save(path, optimize=True)


def main():
    root = Path(__file__).resolve().parents[2]
    res = root / "android/app/src/main/res"
    densities = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}
    for name, f in densities.items():
        folder = res / f"mipmap-{name}"
        # Legacy square icon for Android 7 and older.
        legacy = draw_mark(int(48 * f))
        rounded = Image.new("RGBA", legacy.size, (0, 0, 0, 0))
        mask = Image.new("L", legacy.size, 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, legacy.size[0] - 1, legacy.size[1] - 1], radius=int(legacy.size[0] * 0.18), fill=255)
        rounded.paste(legacy, (0, 0), mask)
        save(rounded, folder / "ic_launcher.png")
        # Adaptive layers: 108 dp canvas. At scale 0.63 every part of the mark
        # stays inside the 66 dp safe circle that launchers never crop.
        fg = int(108 * f)
        save(draw_mark(fg, background=False, scale=0.63), folder / "ic_launcher_foreground.png")
        save(draw_mark(fg, background=False, scale=0.63, mono=True), folder / "ic_launcher_monochrome.png")

    ios = root / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    contents = json.loads((ios / "Contents.json").read_text())
    for item in contents["images"]:
        pts = float(item["size"].split("x")[0])
        px = round(pts * int(item["scale"].rstrip("x")))
        # App Store icons must be opaque; iOS applies its own corner mask.
        save(draw_mark(px), ios / item["filename"], rgb=True)

    save(draw_mark(512), root / "tool/icons/preview.png")


if __name__ == "__main__":
    main()
