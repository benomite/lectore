"""Dessine le plan du village vu du dessus, d'après data/village_map.json, avec les temps de marche."""

import argparse
import heapq
import json
import math
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

METRE = 15
FINE = 2
WALK_SPEED = 3.5
STREET_WIDTH = 3
INK = (36, 28, 23)
PAPER = (255, 251, 240)
MEADOW = (226, 232, 178)
WATER = (128, 178, 204)
PAVING = (234, 214, 176)
HOUSE_FOOTPRINTS = [[-1.75, -3.4, 3.5, 3.4], [-1.12, -2.7, 2.24, 2.7], [-1.75, -3.2, 3.5, 3.2]]
ROOFS = {"place": (196, 84, 56), "house": (206, 148, 110), "church": (176, 72, 50)}
TREE_SIZES = {"Lindens": 1.9, "Poplars": 1.2, "Willows": 2.1}
FIELDS = {"Wheat": (232, 200, 104), "Orchard": (186, 208, 128), "Lavender": (176, 156, 208), "Vegetables": (164, 184, 106)}


def smooth(line, steps=10):
    points = []
    for i in range(len(line) - 1):
        before, here, there, after = line[max(i - 1, 0)], line[i], line[i + 1], line[min(i + 2, len(line) - 1)]
        for step in range(steps):
            t = step / steps
            points.append(tuple(
                0.5 * (2 * here[k] + (there[k] - before[k]) * t + (2 * before[k] - 5 * here[k] + 4 * there[k] - after[k]) * t * t
                       + (3 * here[k] - before[k] - 3 * there[k] + after[k]) * t ** 3) for k in (0, 1)))
    return points + [tuple(line[-1])]


def walking_graph(village):
    links = {}
    for street in village["streets"].values():
        points = smooth(street["line"])
        for a, b in zip(points, points[1:]):
            links.setdefault(a, {})[b] = links.setdefault(b, {})[a] = math.dist(a, b)
    spots = list(links)
    square = [spot for spot in spots if any(math.dist(spot, (x, z)) <= radius + 0.6 for x, z, radius in village["square"])]
    for a in square:
        for b in square:
            if a != b:
                links[a][b] = math.dist(a, b)
    for a in spots:
        for b in spots:
            if a != b and math.dist(a, b) < 0.6:
                links[a][b] = math.dist(a, b)
    return links


def in_front_of(place):
    return (place["at"][0] + math.sin(place["yaw"]) * 1.8, place["at"][1] + math.cos(place["yaw"]) * 1.8)


def walk_metres(links, start, goal):
    near = lambda spot: min(links, key=lambda other: math.dist(spot, other))
    first, last = near(start), near(goal)
    waiting, reached = [(0.0, first)], {}
    while waiting:
        far, spot = heapq.heappop(waiting)
        if spot in reached:
            continue
        reached[spot] = far
        for other, metres in links[spot].items():
            if other not in reached:
                heapq.heappush(waiting, (far + metres, other))
    return math.dist(start, first) + reached[last] + math.dist(last, goal)


class Sheet:
    def __init__(self, village):
        self.left, self.top, width, depth = village["bounds"]
        self.scale = METRE * FINE
        self.size = (int(width * self.scale), int(depth * self.scale))
        self.picture = Image.new("RGB", self.size, MEADOW)
        self.chance = random.Random(8)

    def at(self, spot):
        return ((spot[0] - self.left) * self.scale, (spot[1] - self.top) * self.scale)

    def wash(self, color, draw_shape, edge=True, soft=0):
        mask = Image.new("L", self.size, 0)
        draw_shape(ImageDraw.Draw(mask))
        if soft:
            mask = mask.filter(ImageFilter.GaussianBlur(soft * self.scale))
        self.picture.paste(Image.new("RGB", self.size, color), mask=mask)
        if edge:
            rim = ImageChops.subtract(mask, mask.filter(ImageFilter.MinFilter(5)))
            darker = tuple(int(channel * 0.72) for channel in color)
            self.picture.paste(Image.new("RGB", self.size, darker), mask=rim)

    def ribbon(self, draw, line, width):
        points = [self.at(spot) for spot in smooth(line)]
        radius = width * self.scale / 2
        draw.line(points, fill=255, width=int(radius * 2), joint="curve")
        for x, y in points:
            draw.ellipse((x - radius, y - radius, x + radius, y + radius), fill=255)

    def disc(self, draw, x, z, radius, fill=255):
        px, py = self.at((x, z))
        reach = radius * self.scale
        draw.ellipse((px - reach, py - reach, px + reach, py + reach), fill=fill)

    def tree(self, x, z, radius):
        green = self.chance.choice([(126, 160, 84), (142, 172, 92), (112, 150, 88)])
        draw = ImageDraw.Draw(self.picture)
        self.disc(draw, x + 0.35, z + 0.45, radius, (176, 186, 138))
        self.disc(draw, x, z, radius, tuple(int(channel * 0.8) for channel in green))
        self.disc(draw, x, z, radius * 0.92, green)
        self.disc(draw, x - radius * 0.28, z - radius * 0.3, radius * 0.45, tuple(min(255, channel + 24) for channel in green))

    def building(self, x, z, yaw, footprint, color):
        left, back, width, depth = footprint
        right, front = left + width, back + depth
        across, ahead = (math.cos(yaw), -math.sin(yaw)), (math.sin(yaw), math.cos(yaw))
        corner = lambda side, out: self.at((x + across[0] * side + ahead[0] * out, z + across[1] * side + ahead[1] * out))
        draw = ImageDraw.Draw(self.picture)
        draw.polygon([corner(left, back), corner(right, back), corner(right, front), corner(left, front)], fill=color, outline=INK, width=4)
        middle_out, middle_side = (front + back) / 2, (left + right) / 2
        ridge = [corner(left, middle_out), corner(right, middle_out)] if width > depth else [corner(middle_side, back), corner(middle_side, front)]
        draw.line(ridge, fill=tuple(int(channel * 0.7) for channel in color), width=4)

    def label(self, x, z, text, size, background=PAPER):
        font = ImageFont.truetype(self.font, int(size * self.scale))
        draw = ImageDraw.Draw(self.picture)
        px, py = self.at((x, z))
        box = draw.textbbox((px, py), text, font=font, anchor="mm")
        if background:
            pad = 0.28 * self.scale
            draw.rounded_rectangle((box[0] - pad, box[1] - pad, box[2] + pad, box[3] + pad), radius=pad, fill=background, outline=(150, 116, 84), width=3)
        draw.text((px, py), text, font=font, fill=INK, anchor="mm")


def draw_land(sheet, village):
    for x, z, radius, height in village["hills"]:
        for step in range(5):
            share = 1 - step / 5
            tone = tuple(int(channel - 9 * (step + 1) * height / 6) for channel in MEADOW)
            sheet.wash(tone, lambda draw: sheet.disc(draw, x, z, radius * share), edge=False, soft=0.7)
    for name, field in village["fields"].items():
        x, z, width, depth = field["area"]
        sheet.wash(FIELDS[name], lambda draw: draw.rounded_rectangle((*sheet.at((x, z)), *sheet.at((x + width, z + depth))), radius=sheet.scale, fill=255))
    draw = ImageDraw.Draw(sheet.picture)
    for name in ("Wheat", "Lavender", "Vegetables"):
        x, z, width, depth = village["fields"][name]["area"]
        for row in range(1, int(depth / 1.1)):
            draw.line([sheet.at((x + 0.7, z + row * 1.1)), sheet.at((x + width - 0.7, z + row * 1.1))], fill=tuple(int(c * 0.86) for c in FIELDS[name]), width=8)


def draw_water(sheet, village):
    x, z, width, depth = village["pond"]
    sheet.wash(WATER, lambda draw: (
        sheet.ribbon(draw, village["river"]["line"], village["river"]["half_width"] * 2),
        draw.ellipse((*sheet.at((x, z)), *sheet.at((x + width, z + depth))), fill=255)))


def draw_ways(sheet, village):
    def paving(draw):
        for road in village["roads_out"]:
            sheet.ribbon(draw, road, STREET_WIDTH * 0.8)
        for street in village["streets"].values():
            sheet.ribbon(draw, street["line"], STREET_WIDTH)
        for x, z, radius in village["square"]:
            sheet.disc(draw, x, z, radius)

    water = sheet.picture.copy()
    sheet.wash(PAVING, paving)
    ford = Image.new("L", sheet.size, 0)
    x, z = village["crossings"]["Ford"]["at"]
    sheet.disc(ImageDraw.Draw(ford), x, z, 2.3)
    sheet.picture.paste(water, mask=ford)
    draw = ImageDraw.Draw(sheet.picture)
    for stone in range(-2, 3):
        sheet.disc(draw, x + stone * 0.45, z + stone * 0.95, 0.5, (196, 188, 176))


def on_dry_open_ground(village, x, z, radius):
    river = village["river"]
    if any(math.dist((x, z), spot) < river["half_width"] + radius + 0.4 for spot in smooth(river["line"])):
        return False
    ways = [street["line"] for street in village["streets"].values()] + village["roads_out"]
    return all(math.dist((x, z), spot) > STREET_WIDTH / 2 + radius for way in ways for spot in smooth(way))


def draw_plants(sheet, village):
    x, z, width, depth = village["fields"]["Orchard"]["area"]
    for row in range(3):
        for column in range(5):
            sheet.tree(x + 2 + column * (width - 4) / 4, z + 2.4 + row * (depth - 4.8) / 2, 1.2)
    for x, z, radius in village["woods"]:
        for _ in range(int(radius * 3.4)):
            turn, away = sheet.chance.random() * math.tau, radius * math.sqrt(sheet.chance.random())
            spot, size = (x + math.cos(turn) * away, z + math.sin(turn) * away * 0.8), sheet.chance.uniform(1.3, 2.1)
            if on_dry_open_ground(village, *spot, size):
                sheet.tree(*spot, size)
    for species, size in TREE_SIZES.items():
        for x, z in village["trees"][species]:
            sheet.tree(x, z, size)


def draw_buildings(sheet, village):
    for x, z, yaw, model in village["roadside_houses"] + village["faraway_houses"]:
        sheet.building(x, z, yaw, HOUSE_FOOTPRINTS[int(model)], ROOFS["house"])
    church = village["church"]
    sheet.building(*church["at"], church["yaw"], church["footprint"], ROOFS["church"])
    for place in village["places"].values():
        sheet.building(*place["at"], place["yaw"], place["footprint"], ROOFS["place"])


def draw_words(sheet, village):
    links = walking_graph(village)
    post = in_front_of(village["places"]["PostOffice"])
    for key, place in village["places"].items():
        x, z = place["at"]
        above = z + place["footprint"][1] - 1.1
        text = place["name"]
        if key != "PostOffice":
            text += f" · {round(walk_metres(links, post, in_front_of(place)) / WALK_SPEED)} s"
        sheet.label(x, above, text, 1.35)
    sheet.label(village["church"]["at"][0] - 1, village["church"]["at"][1] - 7.4, village["church"]["name"], 1.35)
    for crossing in village["crossings"].values():
        sheet.label(crossing["at"][0] + 0.4, crossing["at"][1] + 2.9, crossing["name"], 0.95)
    for field in village["fields"].values():
        x, z, width, depth = field["area"]
        sheet.label(x + width / 2, z + depth + 1, field["name"], 0.95, None)
    x, z, width, depth = village["pond"]
    sheet.label(x + width / 2, z + depth / 2, "L'Étang", 1.2, None)
    for street in village["streets"].values():
        points = smooth(street["line"])
        x, z = points[int(len(points) * street.get("name_at", 0.42))]
        sheet.label(x, z + 1.9, street["name"], 0.8, None)
    draw = ImageDraw.Draw(sheet.picture)
    for x, z in village["finds"].values():
        px, py = sheet.at((x, z))
        points = [(px + math.sin(i * math.pi / 5) * (22 if i % 2 == 0 else 9), py - math.cos(i * math.pi / 5) * (22 if i % 2 == 0 else 9)) for i in range(10)]
        draw.polygon(points, fill=(248, 206, 70), outline=INK, width=3)


def cloud(size, grains, softness, chance):
    small = Image.new("L", grains)
    small.putdata([chance.randint(0, 255) for _ in range(grains[0] * grains[1])])
    return small.resize(size, Image.BICUBIC).filter(ImageFilter.GaussianBlur(softness))


def water_the_paint(picture):
    chance = random.Random(3)
    for grains, softness, light, dark in (((22, 18), 20, (255, 252, 238), (196, 186, 170)), ((90, 74), 6, (255, 252, 240), (206, 196, 184))):
        wash = cloud(picture.size, grains, softness, chance)
        veil = Image.merge("RGB", [wash.point(lambda grey, low=low, high=high: int(low + (high - low) * grey / 255)) for low, high in zip(dark, light)])
        picture = ImageChops.multiply(picture, ImageChops.lighter(veil, Image.new("RGB", picture.size, (230, 226, 220))))
    return Image.blend(picture, Image.new("RGB", picture.size, PAPER), 0.16)


def shrunk(sheet):
    return sheet.picture.resize((sheet.size[0] // FINE, sheet.size[1] // FINE), Image.LANCZOS)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("map", nargs="?", default="data/village_map.json")
    parser.add_argument("picture", nargs="?", default="docs/plans/village.png")
    parser.add_argument("wordless", nargs="?", default="assets/art/decors/carte_village_v1.png")
    parser.add_argument("--font", required=True)
    options = parser.parse_args()
    with open(options.map, encoding="utf-8") as file:
        village = json.load(file)
    sheet = Sheet(village)
    sheet.font = options.font
    for layer in (draw_land, draw_water, draw_ways, draw_plants, draw_buildings, draw_words):
        layer(sheet, village)
        if layer is draw_buildings:
            sheet.picture = water_the_paint(sheet.picture)
            shrunk(sheet).save(options.wordless)
    shrunk(sheet).save(options.picture)


if __name__ == "__main__":
    main()
