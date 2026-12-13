"""Renders the app icon PNGs in media/ from vector geometry.

Usage: python tool/generate_app_icon.py   (requires Pillow)

Outputs (1024x1024):
  icon_dark.png        full icon on bg.canvas, used for legacy launchers
  icon_light.png       light variant for store/marketing use only
  icon_foreground.png  adaptive icon foreground, transparent background
"""

import math
from pathlib import Path

from PIL import Image, ImageDraw

SIZE = 1024
SUPERSAMPLE = 4
OUT_DIR = Path(__file__).resolve().parent.parent / "media"

# Colour tokens from docs/ui-design.md.
CANVAS = "#09090B"
PRIMARY = "#FAFAFA"
BREAK = "#38BDF8"
# accent.break is ~2.1:1 on a light background; sky-600 keeps the arc legible.
BREAK_ON_LIGHT = "#0284C7"

# Geometry in logo units: outer ring centre at (0, 0), ring radius 1.
STROKE = 0.1
RING_GAP_START_DEG = 226.8  # screen angle (clockwise from +x) where the ring opens
INNER_RADIUS = 0.72
INNER_END_DEG = 58.0
DOT_RADIUS = 0.085
STEM = ((0.0, -1.0), (-0.035, -1.16), (-0.09, -1.29))
LEAF_BASE = (0.04, -1.0)
LEAF_TIP = (0.42, -1.36)
# Control-point offset from the base-tip axis, as a fraction of leaf length.
LEAF_BULGE = 0.42

# Logo units -> fraction of canvas. The furthest point (leaf tip) sits ~1.33 units
# from the visual centre, giving 0.293 of the canvas: inside the adaptive icon
# safe zone (66dp of 108dp = radius 0.306).
UNIT = 0.22
# Shift the ring down so the ring + leaf bounding box is centred.
CENTER_Y_OFFSET = 0.15


def _arc(radius: float, start_deg: float, sweep_deg: float, steps: int = 240):
    return [
        (radius * math.cos(math.radians(a)), radius * math.sin(math.radians(a)))
        for a in (start_deg + sweep_deg * i / steps for i in range(steps + 1))
    ]


def _quad(p0, p1, p2, steps: int = 80):
    pts = []
    for i in range(steps + 1):
        t = i / steps
        u = 1 - t
        pts.append(
            (
                u * u * p0[0] + 2 * u * t * p1[0] + t * t * p2[0],
                u * u * p0[1] + 2 * u * t * p1[1] + t * t * p2[1],
            )
        )
    return pts


def _render(background: str | None, primary: str, accent: str) -> Image.Image:
    px = SIZE * SUPERSAMPLE
    img = Image.new("RGBA", (px, px), background or (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    scale = UNIT * px
    cx, cy = px / 2, px / 2 + CENTER_Y_OFFSET * scale
    width = round(STROKE * scale)

    def to_px(points):
        return [(cx + x * scale, cy + y * scale) for x, y in points]

    def stroke(points, color, closed=False):
        # Stamping discs along the path gives clean round caps and joins;
        # ImageDraw.line leaves jagged seams on thick curved polylines.
        pts = to_px(points)
        if closed:
            pts.append(pts[0])
        r = width / 2
        spacing = max(1.0, r / 8)
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            n = max(1, math.ceil(math.hypot(x1 - x0, y1 - y0) / spacing))
            for i in range(n + 1):
                x, y = x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n
                draw.ellipse((x - r, y - r, x + r, y + r), fill=color)

    # Outer ring: clockwise from the top (270 deg) round to the gap.
    stroke(_arc(1.0, 270.0, (RING_GAP_START_DEG + 360.0) - 270.0), primary)
    stroke(_quad(*STEM), primary)
    (bx, by), (tx, ty) = LEAF_BASE, LEAF_TIP
    mx, my = (bx + tx) / 2, (by + ty) / 2
    # Perpendicular to the base-tip axis, scaled by leaf length.
    nx, ny = -(ty - by) * LEAF_BULGE, (tx - bx) * LEAF_BULGE
    leaf = _quad(LEAF_BASE, (mx - nx, my - ny), LEAF_TIP) + _quad(
        LEAF_TIP, (mx + nx, my + ny), LEAF_BASE
    )[1:]
    stroke(leaf, primary, closed=True)
    stroke(_arc(INNER_RADIUS, 270.0, (INNER_END_DEG + 360.0) - 270.0), accent)

    r = DOT_RADIUS * scale
    draw.ellipse((cx - r, cy - r, cx + r, cy + r), fill=primary)

    return img.resize((SIZE, SIZE), Image.Resampling.LANCZOS)


def main() -> None:
    OUT_DIR.mkdir(exist_ok=True)
    outputs = {
        "icon_dark.png": _render(CANVAS, PRIMARY, BREAK),
        "icon_light.png": _render(PRIMARY, CANVAS, BREAK_ON_LIGHT),
        "icon_foreground.png": _render(None, PRIMARY, BREAK),
    }
    for name, image in outputs.items():
        image.save(OUT_DIR / name, optimize=True)
        print(f"wrote {OUT_DIR / name}")


if __name__ == "__main__":
    main()
