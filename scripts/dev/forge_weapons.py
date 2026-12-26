"""Forge the three held-weapon sprites (sword / gun / magic) plus weapon.json.

Hand-built pixel art, outlined the same way as the hero sheets (dark outline,
light from the upper left). Every sprite points UP; weapon.json records where
the grip and the tip sit so the engine can rotate it around the hand.

    py -3 scripts/dev/forge_weapons.py
"""
import json
import os

from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
OUT = os.path.normpath(os.path.join(ROOT, "assets", "sprites", "weapon"))
OUTLINE = (36, 26, 22, 255)
STEEL_L = (232, 238, 242, 255)
STEEL = (169, 180, 191, 255)
STEEL_D = (93, 103, 115, 255)
GOLD = (226, 176, 74, 255)
GOLD_D = (138, 100, 32, 255)
WOOD = (122, 74, 38, 255)
WOOD_D = (74, 44, 21, 255)
METAL = (60, 67, 76, 255)
METAL_D = (34, 38, 44, 255)
CRYSTAL = (127, 227, 255, 255)
CRYSTAL_D = (43, 127, 168, 255)


def outlined(img: Image.Image) -> Image.Image:
    """Darken every transparent pixel that touches an opaque one into outline."""
    px = img.load()
    w, h = img.size
    add = []
    for y in range(h):
        for x in range(w):
            if px[x, y][3]:
                continue
            near = False
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3]:
                    near = True
                    break
            if near:
                add.append((x, y))
    for x, y in add:
        px[x, y] = OUTLINE
    return img


def forge_sword() -> tuple:
    w, h = 11, 27
    img = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(img)
    top = 1
    # blade: one pixel at the tip widening to a 3-wide shaded face
    d.point((5, top), fill=STEEL)
    d.line((5, top + 1, 5, top + 2), fill=STEEL)
    for y in range(top + 2, 17):
        d.line((4, y, 4, y), fill=STEEL_L)
        d.line((5, y, 5, y), fill=STEEL)
        d.line((6, y, 6, y), fill=STEEL_D)
    # fuller: a darker centre line low on the blade so it reads as steel, not a stick
    for y in range(8, 16):
        d.point((5, y), fill=STEEL_D)
    # crossguard, grip, pommel
    d.rectangle((2, 17, 8, 18), fill=GOLD)
    d.line((2, 18, 8, 18), fill=GOLD_D)
    d.rectangle((4, 19, 6, 23), fill=WOOD)
    d.line((6, 19, 6, 23), fill=WOOD_D)
    d.rectangle((4, 24, 6, 25), fill=GOLD)
    return img, {"grip": [5.5, 21.5], "tip": [5.5, 1.5]}


def forge_gun() -> tuple:
    """A hand crossbow: the 'volley' family looses a fan of bolts."""
    w, h = 15, 21
    img = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(img)
    # limbs: a shallow bow across the top, wood with a lit upper edge
    d.line((1, 5, 3, 3), fill=WOOD)
    d.line((3, 3, 11, 3), fill=WOOD)
    d.line((11, 3, 13, 5), fill=WOOD)
    d.point((1, 4), fill=(150, 100, 60, 255))
    d.point((3, 2), fill=(150, 100, 60, 255))
    d.line((4, 2, 10, 2), fill=(150, 100, 60, 255))
    # string
    d.line((1, 6, 6, 8), fill=(210, 200, 180, 255))
    d.line((8, 8, 13, 6), fill=(210, 200, 180, 255))
    # bolt riding the rail
    d.point((7, 1), fill=STEEL_L)
    d.line((7, 2, 7, 7), fill=STEEL)
    # rail and body
    d.rectangle((6, 7, 8, 14), fill=METAL)
    d.line((6, 7, 6, 14), fill=(84, 92, 104, 255))
    d.rectangle((5, 8, 9, 9), fill=GOLD)
    d.line((5, 9, 9, 9), fill=GOLD_D)
    d.rectangle((6, 15, 8, 19), fill=WOOD)
    d.line((8, 15, 8, 19), fill=WOOD_D)
    return img, {"grip": [7.5, 16.5], "tip": [7.5, 1.5]}


def forge_magic() -> tuple:
    """A crooked staff crowned with a cold shard: the 'chain' family."""
    w, h = 9, 29
    img = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(img)
    # shaft, lit on the left
    d.rectangle((3, 10, 4, 26), fill=WOOD)
    d.line((4, 10, 4, 26), fill=WOOD_D)
    d.point((3, 13), fill=GOLD)
    d.point((4, 13), fill=GOLD_D)
    d.point((3, 22), fill=GOLD)
    d.point((4, 22), fill=GOLD_D)
    # gold fork cradling the shard
    d.point((1, 9), fill=GOLD)
    d.point((2, 8), fill=GOLD)
    d.point((2, 9), fill=GOLD_D)
    d.line((6, 8, 7, 9), fill=GOLD)
    d.point((6, 9), fill=GOLD_D)
    # shard: a diamond, lit upper-left, dark lower-right
    d.point((4, 1), fill=CRYSTAL)
    d.line((3, 2, 4, 2), fill=CRYSTAL)
    d.line((5, 2, 5, 2), fill=CRYSTAL_D)
    d.line((2, 3, 4, 3), fill=CRYSTAL)
    d.line((5, 3, 6, 3), fill=CRYSTAL_D)
    d.line((2, 4, 5, 4), fill=CRYSTAL)
    d.point((6, 4), fill=CRYSTAL_D)
    d.line((3, 5, 6, 5), fill=CRYSTAL_D)
    d.line((4, 6, 5, 6), fill=CRYSTAL_D)
    d.point((4, 7), fill=(236, 252, 255, 255))
    d.line((3, 8, 5, 8), fill=CRYSTAL_D)
    return img, {"grip": [4.5, 22.5], "tip": [4.5, 3.5]}


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    spec = {}
    for key, fn in (("sword", forge_sword), ("gun", forge_gun), ("magic", forge_magic)):
        img, s = fn()
        outlined(img).save(os.path.join(OUT, key + ".png"))
        spec[key] = s
        print("forged %s %dx%s grip=%s tip=%s" % (key, img.width, img.height, s["grip"], s["tip"]))
    with open(os.path.join(OUT, "weapon.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(spec, f, indent=1)
        f.write("\n")


if __name__ == "__main__":
    main()
