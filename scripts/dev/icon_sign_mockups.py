"""Mock-ups for the LOOTFALL: 64 BELOW app icon - an actual exit stairway sign.

The brief (Chase, 2026-12-25): the icon is an ACTUAL exit stairway sign - the running
man descending stairs, with "64" beside the figure on the sign. Nothing here is the
shipped icon until one is chosen - this script only writes previews:

    py -3 scripts/dev/icon_sign_mockups.py   # -> <TMPDIR>/icon_mockups2.png (each variant, big and small)

Each variant is drawn on a 128 px logical grid and upscaled nearest-neighbour.
ImageDraw REPLACES alpha in RGBA mode, so every see-through effect is drawn on its
own layer and composited - drawing it on the base would punch holes.
"""
import os
from io import BytesIO

from PIL import Image, ImageDraw, ImageFont

ROOT = 'C:/Users/chase/lootfall'
SCRATCH = os.environ.get('TMPDIR', 'C:/Users/chase/AppData/Local/hermes/cache/scratch')
S = 128
GOLD = (242, 212, 89, 255)
GOLD_DK = (176, 138, 40, 255)
INK = (18, 16, 24, 255)
SAFE_GREEN = (0, 138, 58, 255)
WHITE = (245, 246, 240, 255)
FONT_BOLD = 'C:/Windows/Fonts/arialbd.ttf'


def load_rgba(path):
    return Image.open(BytesIO(open(path, 'rb').read())).convert('RGBA')


def paste_alpha(base, layer, at):
    x0, y0 = at
    w, h = layer.size
    region = base.crop((x0, y0, x0 + w, y0 + h))
    base.paste(Image.alpha_composite(region, layer), (x0, y0))


def numerals(text, px, fill=WHITE, stroke=0, stroke_fill=INK):
    f = ImageFont.truetype(FONT_BOLD, px)
    n = Image.new('RGBA', (140, 110), (0, 0, 0, 0))
    ImageDraw.Draw(n).text((70, 55), text, font=f, fill=fill, anchor='mm', stroke_width=stroke, stroke_fill=stroke_fill)
    return n.crop(n.getbbox())


def runner(img, ox, oy, col):
    """The exit-sign running man, heading down the stairs to the right."""
    d = ImageDraw.Draw(img, 'RGBA')
    d.ellipse([ox + 25, oy, ox + 35, oy + 10], fill=col)                       # head
    d.line([(ox + 26, oy + 13), (ox + 19, oy + 31)], fill=col, width=7)        # torso, leaning in
    d.line([(ox + 27, oy + 15), (ox + 40, oy + 9)], fill=col, width=4)         # front arm
    d.line([(ox + 25, oy + 17), (ox + 12, oy + 24)], fill=col, width=4)        # back arm
    d.line([(ox + 20, oy + 30), (ox + 33, oy + 39)], fill=col, width=5)       # front leg
    d.line([(ox + 33, oy + 39), (ox + 41, oy + 48)], fill=col, width=5)
    d.line([(ox + 19, oy + 30), (ox + 8, oy + 42)], fill=col, width=5)         # back leg
    for i in range(3):                                                          # stairs
        sx, sy = ox + 30 + i * 9, oy + 46 + i * 9
        d.line([(sx, sy), (sx + 17, sy)], fill=col, width=4)
        d.line([(sx + 15, sy), (sx + 15, sy + 9)], fill=col, width=4)
    return img


def arrow_down(img, cx, y0, col, w=11, n=2, gap=8, lw=3):
    d = ImageDraw.Draw(img, 'RGBA')
    for i in range(n):
        y = y0 + i * gap
        d.line([(cx - w, y), (cx, y + 7)], fill=col, width=lw)
        d.line([(cx + w, y), (cx, y + 7)], fill=col, width=lw)
    return img


def sign_panel(img, face, edge=WHITE, inset=6, rim=2):
    d = ImageDraw.Draw(img, 'RGBA')
    d.rectangle([inset, inset, S - 1 - inset, S - 1 - inset], fill=face)
    d.rectangle([inset + rim, inset + rim, S - 1 - inset - rim, S - 1 - inset - rim], outline=edge, width=1)
    d.rectangle([0, 0, S - 1, S - 1], outline=INK, width=4)
    return img


def a_green_exit():
    """A: the classic safety-green exit sign - white man and stairs, white 64 beside him."""
    img = Image.new('RGBA', (S, S), INK)
    img = sign_panel(img, SAFE_GREEN)
    img = runner(img, 12, 26, WHITE)
    n = numerals('64', 36, fill=WHITE)
    paste_alpha(img, n, (101 - n.size[0] // 2, 52 - n.size[1] // 2))
    img = arrow_down(img, 101, 78, WHITE)
    return img


def b_game_palette():
    """B: the same sign in the game's palette - dark panel, gold man, stairs and 64."""
    img = Image.new('RGBA', (S, S), INK)
    kit = load_rgba(os.path.join(ROOT, 'assets/art/floor/floor_kit.png'))
    tile = Image.blend(kit, Image.new('RGBA', kit.size, (70, 74, 90, 255)), 0.72)
    for y in range(0, S, 32):
        for x in range(0, S, 32):
            img.paste(tile.crop((0, 0, 32, 32)), (x, y))
    img = sign_panel(img, (26, 24, 36, 255), edge=GOLD_DK, inset=6, rim=3)
    img = runner(img, 12, 26, GOLD)
    n = numerals('64', 36, fill=GOLD)
    paste_alpha(img, n, (101 - n.size[0] // 2, 52 - n.size[1] // 2))
    img = arrow_down(img, 101, 78, GOLD)
    return img


def c_green_64_runs():
    """C: the green sign with a big 64 across the top and the man and stairs below it."""
    img = Image.new('RGBA', (S, S), INK)
    img = sign_panel(img, SAFE_GREEN)
    n = numerals('64', 40, fill=WHITE)
    paste_alpha(img, n, (64 - n.size[0] // 2, 34 - n.size[1] // 2))
    img = runner(img, 36, 50, WHITE)
    return img


VARIANTS = [('A  green exit sign', a_green_exit), ('B  game palette sign', b_game_palette), ('C  big 64 on green', c_green_64_runs)]


def sheet():
    big, pad, smalls = 256, 16, (96, 48)
    cols = len(VARIANTS)
    out = Image.new('RGBA', (cols * (big + pad) + pad, pad + big + 12 + 96 + 12 + 48 + pad), (30, 30, 38, 255))
    for i, (name, fn) in enumerate(VARIANTS):
        img = fn().resize((big, big), Image.Resampling.NEAREST)
        x = pad + i * (big + pad)
        out.paste(img, (x, pad), img)
        y = pad + big + 12
        for sz in smalls:
            s = img.resize((sz, sz), Image.Resampling.LANCZOS)
            out.paste(s, (x, y), s)
            y += sz + 12
    path = os.path.join(SCRATCH, 'icon_mockups2.png')
    out.save(path)
    print(path)


if __name__ == '__main__':
    sheet()
