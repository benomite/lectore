#!/usr/bin/env python3
"""Peint les touffes de feuilles, l'écorce des arbres, le blé, les légumes et les plumes du village (docs/07) : python3 tools/nature/paint_foliage.py"""

import math
import random
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

FOLDER = Path(__file__).resolve().parents[2] / "assets" / "art" / "nature"
SIZE = 512
FINE = 3
INK = (74, 70, 52)

TUFTS = {
    "feuillage_tilleul_v1": {"leaves": 95, "length": 0.17, "roundness": 0.40, "spread": 0.36, "greens": [(108, 143, 84), (142, 176, 98), (176, 201, 116), (207, 216, 132)]},
    "feuillage_pommier_v1": {"leaves": 105, "length": 0.165, "roundness": 0.25, "spread": 0.36, "greens": [(103, 130, 76), (134, 160, 84), (166, 184, 98), (197, 201, 118)]},
    "feuillage_peuplier_v1": {"leaves": 130, "length": 0.125, "roundness": 0.36, "spread": 0.38, "greens": [(98, 134, 104), (128, 162, 116), (158, 188, 134), (188, 206, 150)]},
}
WHEAT = [(236, 204, 122), (246, 220, 144), (250, 230, 164), (228, 192, 110)]
STRANDS = {"feuillage_saule_v1": {"strands": 9, "greens": [(140, 160, 100), (172, 186, 108), (200, 205, 120), (222, 218, 142)]}}


def shade(colour, chance, amount=12):
    drift = chance.uniform(-amount, amount)
    return tuple(int(max(0, min(255, channel + drift + chance.uniform(-4, 4)))) for channel in colour)


def leaf_outline(at, length, roundness, angle):
    steps = 14
    sides = []
    for side in (1, -1):
        for step in range(steps + 1):
            along = step / steps if side == 1 else 1 - step / steps
            wide = roundness * length * math.sin(math.pi * along ** 0.8) * side
            sides.append((along * length, wide))
    cos, sin = math.cos(angle), math.sin(angle)
    return [(at[0] + x * cos - y * sin, at[1] + x * sin + y * cos) for x, y in sides]


def paint_leaf(picture, at, length, roundness, angle, colour, chance):
    draw = ImageDraw.Draw(picture)
    outline = leaf_outline(at, length, roundness, angle)
    draw.polygon(outline, fill=(*colour, 255))
    lit = leaf_outline((at[0] - length * 0.02, at[1] - length * 0.03), length * 0.86, roundness * 0.55, angle - 0.12)
    draw.polygon(lit, fill=(*shade(tuple(min(255, c + 16) for c in colour), chance, 6), 255))
    ink = tuple(int(c * 0.45 + i * 0.55) for c, i in zip(colour, INK))
    draw.line(outline + outline[:1], fill=(*ink, 255), width=FINE + 1, joint="curve")
    tip = (at[0] + math.cos(angle) * length * 0.8, at[1] + math.sin(angle) * length * 0.8)
    draw.line([at, tip], fill=(*ink, 255), width=FINE)


def tuft(spec, chance):
    full = SIZE * FINE
    picture = Image.new("RGBA", (full, full), (*spec["greens"][1], 0))
    middle = full / 2
    for index in range(spec["leaves"]):
        depth = index / spec["leaves"]
        away = spec["spread"] * full * math.sqrt(1 - depth) * chance.uniform(0.75, 1.0)
        turn = index * 2.39996 + chance.uniform(-0.3, 0.3)
        at = (middle + math.cos(turn) * away, middle + math.sin(turn) * away)
        length = spec["length"] * full * chance.uniform(0.8, 1.15) * (1.0 - 0.15 * depth)
        droop = math.atan2(math.sin(turn) + 0.45, math.cos(turn)) + chance.uniform(-0.5, 0.5)
        start = (at[0] - math.cos(droop) * length * 0.35, at[1] - math.sin(droop) * length * 0.35)
        tone = min(len(spec["greens"]) - 1, int((depth * 0.4 + chance.uniform(0, 0.68)) * len(spec["greens"])))
        paint_leaf(picture, start, length, spec["roundness"], droop, shade(spec["greens"][tone], chance), chance)
    return picture


def strand_curtain(spec, chance):
    full = SIZE * FINE
    picture = Image.new("RGBA", (full, full), (*spec["greens"][1], 0))
    for strand in range(spec["strands"]):
        across = full * (0.12 + 0.76 * ((strand * 5) % spec["strands"]) / (spec["strands"] - 1))
        reach = full * chance.uniform(0.72, 0.97)
        sway = chance.uniform(-0.05, 0.05) * full
        down = full * 0.02
        tone = shade(spec["greens"][min(3, strand * 4 // spec["strands"])], chance)
        while down < reach:
            share = down / full
            x = across + math.sin(share * 3.0) * sway
            for side in (-1, 1):
                angle = math.pi / 2 + side * chance.uniform(0.28, 0.6)
                paint_leaf(picture, (x, down), full * 0.105 * (1.1 - 0.35 * share), 0.17, angle, shade(tone, chance, 14), chance)
            down += full * 0.036
    return picture


def wheat(chance):
    full = SIZE * FINE
    picture = Image.new("RGBA", (full, full), (*WHEAT[1], 0))
    draw = ImageDraw.Draw(picture)
    for stalk in range(26):
        foot = full * (0.3 + 0.4 * chance.random())
        lean = (foot - full / 2) * 0.7 + chance.uniform(-0.06, 0.06) * full
        top = full * chance.uniform(0.06, 0.4)
        tone = shade(chance.choice(WHEAT), chance)
        stem = [(foot + lean * (step / 12) ** 1.7, full - (full - top) * step / 12) for step in range(13)]
        draw.line(stem, fill=(*shade((186, 172, 96), chance), 255), width=FINE * 4, joint="curve")
        for awn in range(5):
            tip = (stem[-1][0] + (awn - 2) * full * 0.011, top - full * chance.uniform(0.03, 0.055))
            draw.line([(stem[-1][0], top + full * 0.03), tip], fill=(*tone, 255), width=FINE)
        for grain in range(10):
            at = (stem[-1][0] - lean * 0.02 * grain, top + full * 0.015 * grain)
            for side in (-1, 1):
                paint_leaf(picture, at, full * 0.04 * min(1.0, 0.4 + grain * 0.2), 0.26, -math.pi / 2 + side * 0.42, shade(tone, chance, 10), chance)
    return picture


def cabbage_leaf(chance):
    full = SIZE * FINE
    picture = Image.new("RGBA", (full, full), (150, 182, 118, 0))
    draw = ImageDraw.Draw(picture)
    rim = []
    for step in range(73):
        turn = math.pi / 2 + math.tau * step / 72
        ruffle = 1 + 0.035 * math.sin(turn * 11) + chance.uniform(-0.015, 0.015)
        wide = 0.46 if math.sin(turn) < 0.3 else 0.46 * (1.25 - math.sin(turn) * 0.85)
        rim.append((full / 2 + math.cos(turn) * wide * full * ruffle, full * 0.5 + math.sin(turn) * 0.48 * full * ruffle))
    draw.polygon(rim, fill=(150, 182, 118, 255))
    draw.line(rim, fill=(206, 220, 158, 255), width=FINE * 16, joint="curve")
    draw.line(rim, fill=(84, 104, 68, 255), width=FINE * 2, joint="curve")
    for side in (-1, 1):
        for vein in range(5):
            start = full * (0.86 - vein * 0.13)
            line = [(full / 2 + side * full * 0.34 * step / 8, start - full * 0.2 * (step / 8) ** 1.3) for step in range(9)]
            draw.line(line, fill=(214, 226, 178, 255), width=FINE * 5, joint="curve")
    draw.line([(full / 2, full * 0.97), (full / 2, full * 0.14)], fill=(226, 234, 196, 255), width=FINE * 11)
    return picture


def carrot_frond(chance):
    full = SIZE * FINE
    picture = Image.new("RGBA", (full, full), (128, 164, 88, 0))
    draw = ImageDraw.Draw(picture)
    draw.line([(full / 2, full), (full / 2, full * 0.06)], fill=(126, 156, 84, 255), width=FINE * 7)
    for step in range(15):
        up = step / 14
        at = (full / 2, full * (0.72 - 0.64 * up))
        reach = full * 0.4 * math.sin(math.pi * (0.24 + 0.72 * up))
        for side in (-1, 1):
            tip = (at[0] + side * reach, at[1] - reach * 0.55)
            draw.line([at, tip], fill=(126, 156, 84, 255), width=FINE * 4)
            for leaflet in range(6):
                share = (leaflet + 1) / 6
                spot = (at[0] + (tip[0] - at[0]) * share, at[1] + (tip[1] - at[1]) * share)
                tone = shade(chance.choice([(122, 158, 82), (148, 182, 96), (174, 200, 112)]), chance)
                paint_leaf(picture, spot, full * 0.075 * (1.2 - 0.4 * share), 0.3, -math.pi / 2 + side * chance.uniform(0.1, 1.5), tone, chance)
    return picture


def feather(chance):
    full = SIZE * FINE
    picture = Image.new("RGBA", (full, full), (232, 226, 216, 0))
    draw = ImageDraw.Draw(picture)
    vane = []
    for side in (1, -1):
        for step in range(41):
            along = step / 40 if side == 1 else 1 - step / 40
            wide = 0.44 * min(1, (along / 0.25) ** 0.6 if along else 0) * math.sqrt(max(0, 1 - max(0, (along - 0.72) / 0.28) ** 2))
            vane.append((full * (0.5 + side * wide), full * (0.985 - 0.965 * along)))
    draw.polygon(vane, fill=(244, 240, 234, 255))
    for barb in range(46):
        root = full * (0.95 - 0.02 * barb)
        for side in (-1, 1):
            grey = chance.randint(218, 255)
            draw.line([(full / 2, root), (full * (0.5 + side * 0.46), root - full * 0.13)], fill=(grey, grey - 5, grey - 12, 255), width=FINE * 6)
    outside = Image.new("L", (full, full), 0)
    ImageDraw.Draw(outside).polygon(vane, fill=255)
    picture.putalpha(outside)
    draw = ImageDraw.Draw(picture)
    draw.line(vane + vane[:1], fill=(255, 250, 238, 255), width=FINE * 14, joint="curve")
    draw.line(vane + vane[:1], fill=(150, 136, 126, 255), width=FINE * 4, joint="curve")
    draw.line([(full / 2, full * 0.99), (full / 2, full * 0.06)], fill=(176, 160, 148, 255), width=FINE * 5)
    return picture


def washed(picture, chance):
    small = Image.new("L", (9, 9))
    small.putdata([chance.randint(196, 255) for _ in range(81)])
    pools = small.resize(picture.size, Image.BICUBIC)
    colour = ImageChops.multiply(picture.convert("RGB"), Image.merge("RGB", (pools, pools, pools.point(lambda level: min(255, level + 8)))))
    alpha = picture.getchannel("A")
    bled = Image.composite(colour, colour.filter(ImageFilter.GaussianBlur(6)), alpha)
    bled.putalpha(alpha)
    return bled.resize((SIZE, SIZE), Image.LANCZOS)


def bark(chance):
    full = SIZE * 2
    picture = Image.new("RGB", (full, full), (156, 136, 112))
    draw = ImageDraw.Draw(picture)
    for _ in range(420):
        x, y = chance.uniform(0, full), chance.uniform(-full * 0.2, full)
        long = chance.uniform(0.08, 0.4) * full
        colour = shade(chance.choice([(134, 114, 92), (172, 152, 126), (188, 170, 144), (146, 124, 104), (150, 138, 124)]), chance)
        wave = chance.uniform(4, 14)
        line = [(x + math.sin(step * 0.8 + x) * wave, y + long * step / 10) for step in range(11)]
        for across in (-full, 0, full):
            draw.line([(px + across, py) for px, py in line], fill=colour, width=chance.randint(4, 22), joint="curve")
    for _ in range(70):
        x, y = chance.uniform(0, full), chance.uniform(-full * 0.2, full)
        long = chance.uniform(0.1, 0.35) * full
        line = [(x + math.sin(step * 0.7 + x) * 10, y + long * step / 10) for step in range(11)]
        for across in (-full, 0, full):
            draw.line([(px + across, py) for px, py in line], fill=(92, 76, 64), width=3, joint="curve")
    return picture.filter(ImageFilter.GaussianBlur(1.2)).resize((SIZE, SIZE), Image.LANCZOS)


def main():
    for name, spec in TUFTS.items():
        chance = random.Random(name)
        washed(tuft(spec, chance), chance).save(FOLDER / f"{name}.png")
    for name, spec in STRANDS.items():
        chance = random.Random(name)
        washed(strand_curtain(spec, chance), chance).save(FOLDER / f"{name}.png")
    chance = random.Random("ble")
    washed(wheat(chance), chance).save(FOLDER / "ble_v1.png")
    for name, painter in {"feuille_chou_v1": cabbage_leaf, "fane_carotte_v1": carrot_frond, "plume_v1": feather}.items():
        chance = random.Random(name)
        washed(painter(chance), chance).save(FOLDER / f"{name}.png")
    bark(random.Random("ecorce")).save(FOLDER / "ecorce_v1.png")


if __name__ == "__main__":
    main()
