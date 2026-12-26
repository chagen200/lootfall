"""Higher-craft mock-ups for the LOOTFALL: 64 BELOW app icon: an exit stairway sign.

Brief (Chase, 2026-12-25): an ACTUAL exit stairway sign, with 64 beside the running
figure on the sign - and it must not look cheap. So: native 64 px pixel art (each
variant is drawn on a 64 x 64 grid and shown scaled up), a hand-placed running man
descending a stair (MAN below), block-built numerals, and a plate with a bevel,
rivets, a drop shadow and a stone wall behind.

    python scripts/dev/icon_sign_mockups2.py   # -> <TMPDIR>/icon_sign_v3.png

Previews only: nothing here is the shipped icon until one variant is chosen.
MAN is the design surface: edit the '#' rows to change the figure. Keep every row
18 characters wide; the figure faces right and runs DOWN the stair.
"""
import os
import random
import sys

from PIL import Image

S = 64
TMP = os.environ.get('TMPDIR', 'C:/Users/chase/AppData/Local/hermes/cache/scratch')
OUT = os.path.join(TMP, 'icon_sign_v3.png')

WHITE = (246, 247, 242)
GOLD = (246, 214, 96)
GOLD_DK = (96, 70, 22)
GREEN = (18, 150, 74)
GREEN_LT = (34, 176, 96)
GREEN_DK = (6, 92, 46)
IRON = (52, 50, 66)
IRON_LT = (98, 94, 120)
IRON_DK = (28, 27, 38)
MORTAR = (30, 29, 42)
BRICKS = [(60, 58, 78), (54, 52, 70), (66, 63, 84)]
SHADOW = (12, 11, 18)

MAN = [
    '.......###........',
    '......#####.......',
    '......#####.......',
    '............##....',
    '.......###.###....',
    '......#######.....',
    '......######......',
    '....##..#####.....',
    '...###..#####.....',
    '..###...####......',
    '.###....####......',
    '.###....####......',
    '.....#..###.......',
    '....##..###.......',
    '...##...####......',
    '..##.....####.....',
    '..##......###.....',
    '.##.......###.....',
    '.##........###....',
    '###.........###...',
    '..............##..',
    '.........####.##..',
    '.........########.',
    '..............####',
    '................##',
]
MAN = [[c == '#' for c in row] for row in MAN]

DIGITS = {
    '6': ['01110', '10000', '10000', '11111', '10001', '10001', '01110'],
    '4': ['00010', '00110', '01010', '10010', '11111', '00010', '00010'],
}


def blank(c=(0, 0, 0)):
    return Image.new('RGB', (S, S), c)


def rect(img, x0, y0, x1, y1, c):
    """Inclusive fill, clipped to the canvas."""
    for y in range(max(0, y0), min(S, y1 + 1)):
        for x in range(max(0, x0), min(S, x1 + 1)):
            img.putpixel((x, y), c)


def wall(img, seed=7):
    """Dungeon stone: offset brick courses, per-brick shading, top highlight, vignette."""
    r = random.Random(seed)
    rect(img, 0, 0, S - 1, S - 1, MORTAR)
    for row, y in enumerate(range(0, S, 8)):
        off = -8 if row % 2 else 0
        for x in range(off, S, 16):
            base = r.choice(BRICKS)
            rect(img, x + 1, y + 1, x + 14, y + 6, base)
            rect(img, x + 1, y + 1, x + 14, y + 1, tuple(min(255, v + 8) for v in base))
            rect(img, x + 1, y + 6, x + 14, y + 6, tuple(max(0, v - 10) for v in base))
            for _ in range(3):                                              # wear specks
                px = (r.randint(max(0, x + 1), min(S - 1, x + 14)), r.randint(y + 1, y + 6))
                img.putpixel(px, tuple(max(0, v - 12) for v in base))
    for y in range(S):                                                      # vignette
        for x in range(S):
            k = max(0.0, (max(abs(x - 31.5), abs(y - 31.5)) - 14) / 18.0)
            if k > 0:
                p = img.getpixel((x, y))
                img.putpixel((x, y), tuple(int(v * (1 - 0.42 * k)) for v in p))


def chains(img, xs, y_end):
    for x in xs:
        for y in range(0, y_end):
            img.putpixel((x, y), IRON_LT if y % 3 else IRON)


def plate(img, x0, y0, x1, y1, face, lt, dk, field=None, field_dk=None):
    """A mounted plate: drop shadow, face, bevel, rivets; field = the painted area."""
    rect(img, x0 + 3, y1 + 3, x1 + 3, y1 + 3, SHADOW)
    rect(img, x1 + 3, y0 + 3, x1 + 3, y1 + 3, SHADOW)
    rect(img, x0, y0, x1, y1, face)
    rect(img, x0, y0, x1, y0, lt)
    rect(img, x0, y0, x0, y1, lt)
    rect(img, x0, y1, x1, y1, dk)
    rect(img, x1, y0, x1, y1, dk)
    if field:
        fx0, fy0, fx1, fy1 = x0 + 4, y0 + 4, x1 - 4, y1 - 4
        rect(img, fx0, fy0, fx1, fy1, field)
        for y in range(fy0, fy1 + 1):                                        # lit top band, dim foot
            for x in range(fx0, fx1 + 1):
                if y < fy0 + 3:
                    img.putpixel((x, y), tuple(min(255, v + 14) for v in field))
                elif y > fy1 - 4 and field_dk and ((x + y) & 1):
                    img.putpixel((x, y), field_dk)
    rivet_lt, rivet_dk = (IRON_LT, IRON_DK) if field else (GOLD, GOLD_DK)
    for rx, ry in ((x0 + 2, y0 + 2), (x1 - 2, y0 + 2), (x0 + 2, y1 - 2), (x1 - 2, y1 - 2)):
        rect(img, rx, ry, rx + 1, ry + 1, rivet_lt)
        img.putpixel((rx + 1, ry + 1), rivet_dk)


def stamp(img, mask, ox, oy, fill, shadow=None, sc=1):
    """Draw a boolean mask at (ox, oy). sc = pixels per mask cell."""
    h, w = len(mask), len(mask[0])
    on = lambda x, y: 0 <= x < w and 0 <= y < h and mask[y][x]
    for y in range(h):
        for x in range(w):
            if on(x, y):
                rect(img, ox + x * sc, oy + y * sc, ox + (x + 1) * sc - 1, oy + (y + 1) * sc - 1, fill)
            elif shadow and (on(x - 1, y) or on(x, y - 1)):                  # 1px drop shadow
                rect(img, ox + x * sc, oy + y * sc, ox + (x + 1) * sc - 1, oy + (y + 1) * sc - 1, shadow)


def text_mask(text):
    """Block digits, one blank column between characters."""
    rows = len(DIGITS['6'])
    out = [[False] * (len(text) * 6 - 1) for _ in range(rows)]
    for i, ch in enumerate(text):
        for y, line in enumerate(DIGITS[ch]):
            for x, v in enumerate(line):
                out[y][i * 6 + x] = v == '1'
    return out


def chevron(img, cx, y, fill):
    for i, half in enumerate((5, 4, 3, 2, 1, 0)):                # open V, 2 px thick
        rect(img, cx - half, y + i, cx - half + 1, y + i, fill)
        rect(img, cx + half - 1, y + i, cx + half, y + i, fill)


def scene(seed, field, field_dk, ink, ink_sh):
    img = blank()
    wall(img, seed)
    chains(img, (12, 51), 9)
    plate(img, 5, 9, 58, 53, IRON, IRON_LT, IRON_DK, field=field, field_dk=field_dk)
    stamp(img, MAN, 10, 18, ink, shadow=ink_sh)                        # 18 x 25
    stamp(img, text_mask('64'), 33, 18, ink, shadow=ink_sh, sc=2)      # 20 x 14
    chevron(img, 42, 36, ink)
    chevron(img, 42, 42, ink)
    return img


def d_green_on_stone():
    """D: the classic green exit sign, hung by chains on a dungeon wall."""
    return scene(7, GREEN, GREEN_DK, WHITE, GREEN_DK)


def e_gold_on_iron():
    """E: the same sign, but aged iron and gold paint - the game's own palette."""
    return scene(11, None, None, GOLD, (14, 13, 20))


def f_flat_green():
    """F: flat app-icon style - the green sign face alone, man and stairs at 2x, 64 beside."""
    img = blank(GREEN)
    rect(img, 0, 0, S - 1, 0, GREEN_LT)
    rect(img, 0, 0, 0, S - 1, GREEN_LT)
    rect(img, 0, S - 1, S - 1, S - 1, GREEN_DK)
    rect(img, S - 1, 0, S - 1, S - 1, GREEN_DK)
    stamp(img, MAN, 3, 8, WHITE, shadow=GREEN_DK, sc=2)        # 36 x 50, cols 3..38, rows 8..57
    stamp(img, text_mask('64'), 42, 25, WHITE, shadow=GREEN_DK, sc=2)   # cols 42..61, rows 25..38
    return img


VARIANTS = [d_green_on_stone, e_gold_on_iron, f_flat_green]


def sheet():
    big = 256
    sizes = (128, 64, 48, 32)
    pad = 14
    w = len(VARIANTS) * (big + pad) + pad
    h = pad + big + 12 + 128 + pad
    out = Image.new('RGB', (w, h), (34, 34, 42))
    for i, fn in enumerate(VARIANTS):
        img = fn()
        x = pad + i * (big + pad)
        out.paste(img.resize((big, big), Image.Resampling.NEAREST), (x, pad))
        sx, sy = x, pad + big + 12
        for sz in sizes:
            out.paste(img.resize((sz, sz), Image.Resampling.NEAREST), (sx, sy + 128 - sz))
            sx += sz + 14
    out.save(OUT)
    print(OUT)


ICON_DIR = 'assets/icon'


def scale(img, size):
    """Pixel art: exact multiples stay crisp (NEAREST), anything else is box-averaged."""
    return img.resize((size, size), Image.Resampling.NEAREST if size % S == 0 else Image.Resampling.BOX)


def ship():
    """Write the chosen icon (variant E) to assets/icon/. Godot + the export presets read these."""
    chosen = e_gold_on_iron()
    os.makedirs(ICON_DIR, exist_ok=True)
    for size in (64, 128, 192, 256, 512):
        scale(chosen, size).save(f'{ICON_DIR}/lootfall_icon_{size}.png')
    for size in (144, 180):                                                # progressive web app
        scale(chosen, size).save(f'{ICON_DIR}/lootfall_icon_{size}.png')
    small = {n: scale(chosen, n) for n in (16, 24, 32, 48, 64, 128)}
    small[256] = scale(chosen, 256)
    small[256].save(f'{ICON_DIR}/lootfall_icon.ico', format='ICO',
                    sizes=[(n, n) for n in (16, 24, 32, 48, 64, 128, 256)],
                    append_images=[small[n] for n in (16, 24, 32, 48, 64, 128)])
    print('shipped:', sorted(os.listdir(ICON_DIR)))


if __name__ == '__main__':
    assert all(len(r) == 18 for r in MAN), [len(r) for r in MAN]
    ship() if '--ship' in sys.argv else sheet()
