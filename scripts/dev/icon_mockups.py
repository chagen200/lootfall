"""Mock-ups for the LOOTFALL: 64 BELOW app icon, built from the game's own art.

The brief (Chase, 2026-12-25): the stairs sign, with a 64 sign beside the crawler on
the stair. Nothing here is the shipped icon until one is chosen - this script only
writes previews:

    py -3 scripts/dev/icon_mockups.py     # -> <scratch>/icon_mockups.png (every variant, big and small)

Each variant is drawn on a 128 px logical grid and upscaled nearest-neighbour so it
reads as pixel art next to the sprites. ImageDraw REPLACES alpha in RGBA mode, so
every see-through effect (shadow, glow, vignette) is drawn on its own layer and
composited - drawing it on the base would punch holes.
"""
import os
from io import BytesIO

from PIL import Image, ImageDraw, ImageFont

ROOT = 'C:/Users/chase/lootfall'
SCRATCH = os.environ.get('TMPDIR', 'C:/Users/chase/AppData/Local/hermes/cache/scratch')
S = 128
GOLD = (242, 212, 89, 255)
GOLD_DK = (176, 138, 40, 255)
WOOD = (122, 84, 46, 255)
WOOD_DK = (66, 44, 26, 255)
INK = (18, 16, 24, 255)
FONT_BOLD = 'C:/Windows/Fonts/arialbd.ttf'


def load_rgba(path):
    return Image.open(BytesIO(open(path, 'rb').read())).convert('RGBA')


def floor_base():
    """The crypt floor kit, tiled and darkened the way the floors are drawn in-game."""
    img = Image.new('RGBA', (S, S), INK)
    kit = load_rgba(os.path.join(ROOT, 'assets/art/floor/floor_kit.png'))
    tile = Image.blend(kit, Image.new('RGBA', kit.size, (70, 74, 90, 255)), 0.72)
    for y in range(0, S, 32):
        for x in range(0, S, 32):
            img.paste(tile.crop((0, 0, 32, 32)), (x, y))
    vig = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    vd = ImageDraw.Draw(vig)
    for i in range(18):
        vd.rectangle([i, i, S - 1 - i, S - 1 - i], outline=(8, 7, 12, min(int(9 + i * 9), 170)), width=1)
    return Image.alpha_composite(img, vig)


def paste_alpha(base, layer, at):
    x0, y0 = at
    w, h = layer.size
    region = base.crop((x0, y0, x0 + w, y0 + h))
    base.paste(Image.alpha_composite(region, layer), (x0, y0))


def glow(base, cx, cy, r=36, col=(255, 190, 80, 9)):
    g = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    gd = ImageDraw.Draw(g)
    for i in range(r // 2, 0, -1):
        gd.ellipse([cx - i * 2, cy - i * 2, cx + i * 2, cy + i * 2], fill=col)
    return Image.alpha_composite(base, g)


def hero(facing_down=True, art='human'):
    """One 48 px cell of a hero sheet; row 0 faces the viewer."""
    sheet = load_rgba(os.path.join(ROOT, 'assets/sprites/hero/%s/body.png' % art))
    return sheet.crop((0, 0, 48, 48))


def put_hero(img, at, art='human', shadow=True):
    h = hero(art=art)
    if shadow:
        sh = Image.new('RGBA', (S, S), (0, 0, 0, 0))
        ImageDraw.Draw(sh).ellipse([at[0] + 10, at[1] + 44, at[0] + 38, at[1] + 50], fill=(0, 0, 0, 170))
        img = Image.alpha_composite(img, sh)
    paste_alpha(img, h, at)
    return img


def numerals(text, px, fill=GOLD, stroke=2):
    f = ImageFont.truetype(FONT_BOLD, px)
    n = Image.new('RGBA', (120, 90), (0, 0, 0, 0))
    ImageDraw.Draw(n).text((60, 45), text, font=f, fill=fill, anchor='mm', stroke_width=stroke, stroke_fill=INK)
    return n.crop(n.getbbox())


def put_sign(img, box, px=30):
    """A wooden board on a post carrying '64'. box = (x0, y0, x1, y1)."""
    x0, y0, x1, y1 = box
    drop = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(drop).rectangle([x0 + 3, y0 + 4, x1 + 3, y1 + 4], fill=(0, 0, 0, 120))
    img = Image.alpha_composite(img, drop)
    d = ImageDraw.Draw(img, 'RGBA')
    px0 = (x0 + x1) // 2 + 12
    d.rectangle([px0, y0 + 8, px0 + 4, 104], fill=WOOD_DK)
    d.rectangle([px0, y0 + 8, px0 + 1, 104], fill=WOOD)
    d.rectangle([x0, y0, x1, y1], fill=WOOD_DK)
    d.rectangle([x0 + 1, y0 + 1, x1 - 1, y1 - 1], fill=WOOD)
    d.rectangle([x0 + 3, y0 + 3, x1 - 3, y1 - 3], outline=WOOD_DK, width=1)
    for qx, qy in ((x0 + 5, y0 + 5), (x1 - 5, y0 + 5), (x0 + 5, y1 - 5), (x1 - 5, y1 - 5)):
        d.point((qx, qy), fill=GOLD_DK)
    n = numerals('64', px)
    paste_alpha(img, n, ((x0 + x1) // 2 - n.size[0] // 2, (y0 + y1) // 2 - n.size[1] // 2))
    return img


def ring(img, cx, cy, r):
    d = ImageDraw.Draw(img, 'RGBA')
    for rr, w, col in ((r, 3, GOLD_DK), (r - 4, 3, GOLD), (r - 14, 2, GOLD_DK), (r - 17, 2, GOLD)):
        d.ellipse([cx - rr, cy - rr // 2 - 1, cx + rr, cy + rr // 2 - 1], outline=col, width=w)
    return img


def chevrons(img, cx, y0, w=22, n=3, gap=9, col=GOLD, lw=3):
    d = ImageDraw.Draw(img, 'RGBA')
    for i in range(n):
        y = y0 + i * gap
        d.line([(cx - w, y), (cx, y + 7)], fill=col, width=lw)
        d.line([(cx + w, y), (cx, y + 7)], fill=col, width=lw)
    return img


def frame(img):
    d = ImageDraw.Draw(img, 'RGBA')
    d.rectangle([0, 0, S - 1, S - 1], outline=INK, width=4)
    d.rectangle([3, 3, S - 4, S - 4], outline=GOLD_DK, width=1)
    return img


def a_sign_and_stair():
    """A: the floor's exit ring as the stair, the crawler on it, a 64 sign beside."""
    img = floor_base()
    img = glow(img, 50, 56)
    img = ring(img, 50, 92, 27)
    img = chevrons(img, 50, 84, w=8, n=2, gap=5, lw=2)
    img = put_hero(img, (26, 48))
    img = put_sign(img, (66, 22, 120, 58))
    return frame(img)


def b_steps():
    """B: a real stairway sinking into the dark, the crawler on the top step, sign lower right."""
    img = floor_base()
    d = ImageDraw.Draw(img, 'RGBA')
    cx, top = 52, 52
    widths = [92, 74, 56, 38]
    for i, w in enumerate(widths):
        y = top + i * 12
        d.rectangle([cx - w // 2, y, cx + w // 2, y + 12], fill=(38, 36, 48, 255))
        d.line([(cx - w // 2, y), (cx + w // 2, y)], fill=GOLD, width=2)
        d.line([(cx - w // 2, y + 1), (cx - w // 2, y + 12)], fill=GOLD_DK, width=1)
        d.line([(cx + w // 2, y + 1), (cx + w // 2, y + 12)], fill=GOLD_DK, width=1)
    d.rectangle([cx - 19, top + 48, cx + 19, top + 60], fill=(6, 5, 9, 255))      # the pit
    img = glow(img, cx, 56)
    img = put_hero(img, (cx - 24, top - 36))
    img = put_sign(img, (80, 74, 124, 106), px=24)
    return frame(img)


def c_big_64():
    """C: the number leads - big gold 64 over down-chevrons, the crawler beneath on the ring."""
    img = floor_base()
    n = numerals('64', 52, stroke=3)
    drop = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(drop).bitmap((68 - n.size[0] // 2 + 2, 30 - n.size[1] // 2 + 3), n, fill=(0, 0, 0, 150)) if False else None
    img = glow(img, 64, 34, r=44)
    paste_alpha(img, n, (64 - n.size[0] // 2, 28 - n.size[1] // 2))
    img = chevrons(img, 64, 56, w=20, n=2, gap=10, lw=3)
    img = ring(img, 64, 100, 30)
    img = put_hero(img, (40, 62), art='wretch' if os.path.exists(os.path.join(ROOT, 'assets/sprites/hero/wretch/body.png')) else 'human')
    return frame(img)


VARIANTS = [('A  sign beside the stair', a_sign_and_stair), ('B  stairway into the dark', b_steps), ('C  the number leads', c_big_64)]


def sheet():
    big = 256
    pad = 16
    smalls = (96, 48)
    cols = len(VARIANTS)
    w = cols * (big + pad) + pad
    h = pad + big + 12 + 96 + 12 + 48 + pad
    out = Image.new('RGBA', (w, h), (30, 30, 38, 255))
    for i, (name, fn) in enumerate(VARIANTS):
        img = fn().resize((big, big), Image.Resampling.NEAREST)
        x = pad + i * (big + pad)
        out.paste(img, (x, pad), img)
        y = pad + big + 12
        for sz in smalls:
            s = img.resize((sz, sz), Image.Resampling.LANCZOS)
            out.paste(s, (x, y), s)
            y += sz + 12
    path = os.path.join(SCRATCH, 'icon_mockups.png')
    out.save(path)
    print(path)


if __name__ == '__main__':
    sheet()
