"""Dessine le plan du moulin vu du dessus, d'après data/mill/map.json."""

import argparse
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "village"))
from draw_map import INK, MEADOW, PAPER, PAVING, WATER, smooth

METRE = 22
NAMES = {
    "for_sale": "écriteau", "mailbox": "boîte aux lettres", "willow": "vieux saule", "bench": "banc", "louise": "une dame",
    "small_gate": "petite vanne", "big_gate": "grande vanne", "jetty": "ponton", "boat": "barque", "gauge": "repère de l'eau",
    "cabin": "cabane", "apple_tree": "pommier", "swing": "balançoire", "washing_line": "linge", "wheel": "roue", "well": "puits",
}
TREE_SIZES = {"Willows": 2.1, "Lindens": 2.4, "Poplars": 1.3, "AppleTrees": 1.5}


def draw(plan, font_path):
    left, top, wide, deep = plan["bounds"]
    image = Image.new("RGB", (wide * METRE, deep * METRE), MEADOW)
    pen = ImageDraw.Draw(image)

    def at(spot):
        return ((spot[0] - left) * METRE, (spot[1] - top) * METRE)

    def disc(spot, radius, colour, outline=None):
        x, y = at(spot)
        pen.ellipse((x - radius * METRE, y - radius * METRE, x + radius * METRE, y + radius * METRE), fill=colour, outline=outline, width=2)

    def ribbon(line, half_width, colour):
        for a, b in zip(line, line[1:]):
            for step in range(12):
                disc((a[0] + (b[0] - a[0]) * step / 12, a[1] + (b[1] - a[1]) * step / 12), half_width, colour)

    dam = tuple(int(c * 0.86) for c in MEADOW)
    for x, z, radius in plan["pond"]["circles"]:
        disc((x, z), radius + 3.2, dam)
    for path in plan["paths"]:
        ribbon(smooth(path["line"]), path["half_width"], PAVING)
    for x, z, radius in plan["yard"]:
        disc((x, z), radius, PAVING)
    ribbon(smooth(plan["river"]["line"]), plan["river"]["half_width"], WATER)
    ribbon(smooth(plan["tailrace"]), 0.95, WATER)
    ribbon(smooth(plan["spillway"]), 0.9, WATER)
    disc(plan["hollow"], plan["hollow"][2], WATER)
    for x, z, radius in plan["pond"]["circles"]:
        disc((x, z), radius, WATER)
    ribbon(plan["pond"]["intake"][:2], plan["pond"]["intake"][2], WATER)
    disc(plan["island"], plan["island"][2], MEADOW)
    for kind, spots in plan["trees"].items():
        for spot in spots:
            disc(spot, TREE_SIZES[kind], (150, 182, 112), INK)
    x, z = plan["house"]["at"]
    a, b, w, d = plan["house"]["footprint"]
    pen.rectangle((*at((x + a, z + b)), *at((x + a + w, z + b + d))), fill=(196, 84, 56), outline=INK, width=3)
    bridge = plan["bridge"]["at"]
    pen.rectangle((*at((bridge[0] - 1.75, bridge[1] - 3.3)), *at((bridge[0] + 1.75, bridge[1] + 3.3))), fill=PAPER, outline=INK, width=3)
    font = ImageFont.truetype(font_path, 17)
    for key, name in NAMES.items():
        spot = plan["spots"][key]
        disc(spot, 0.28, INK)
        px, py = at(spot)
        pen.text((px + 9, py - 11), name, font=font, fill=INK, stroke_width=3, stroke_fill=PAPER)
    return image


if __name__ == "__main__":
    asked = argparse.ArgumentParser(description=__doc__)
    asked.add_argument("--font", default="assets/fonts/Andika-Bold.ttf")
    asked.add_argument("--out", default="docs/plans/moulin.png")
    options = asked.parse_args()
    draw(json.loads(Path("data/mill/map.json").read_text(encoding="utf-8")), options.font).save(options.out)
