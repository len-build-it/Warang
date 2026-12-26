"""Writes the badge and postcard art to assets/ as WebP.

Run from the repository root: python3 -B design/badges/export.py
Needs cairosvg and Pillow, at design time only.
"""
import io
import sys
from pathlib import Path

import cairosvg
from PIL import Image

HERE = Path(__file__).resolve().parent
ASSETS = HERE.parent.parent / "assets"
sys.path.insert(0, str(HERE))
from badges import BADGES, GOLD, PAPER, levels, sticker  # noqa: E402
from postcards import CARDS  # noqa: E402


def render(svg, width):
    return Image.open(io.BytesIO(cairosvg.svg2png(bytestring=svg.encode(), output_width=width)))


for folder in ("badges", "postcards"):
    (ASSETS / folder).mkdir(exist_ok=True)
for name in BADGES:
    for tier, art in enumerate(levels(name), 1):
        svg = sticker(art, GOLD if tier == 4 else PAPER, "-15 -11 270 270")
        render(svg, 576).save(ASSETS / "badges" / f"{name}-{tier}.webp", quality=86, method=6)
for name, draw in CARDS.items():
    render(draw(), 1290).convert("RGB").save(ASSETS / "postcards" / f"{name}.webp", quality=86, method=6)
