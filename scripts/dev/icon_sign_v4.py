"""LOOTFALL: 64 BELOW app icon, exit-stairway brief (Chase, 2026-12-25).

A figure walking down a staircase whose risers spell EXIT, x64 beside his head,
in the gold-on-iron palette. Native 64 px pixel art on a 64 x 64 grid.

    python scripts/dev/icon_sign_v4.py           # preview sheet -> <TMPDIR>/icon_sign_v4.png
    python scripts/dev/icon_sign_v4.py --ship    # also write assets/icon/lootfall_icon_*

WALKER is the design surface (9 columns, '#' = ink, faces right, strides toward
the first step). Keep every row 9 characters wide.
"""
import os
import random
import sys

from PIL import Image, ImageFilter

S = 64
TMP = os.environ.get('TMPDIR', 'C:/Users/chase/AppData/Local/hermes/cache/scratch')
OUT = os.path.join(TMP, 'icon_sign_v4.png')
ICON_DIR = 'assets/icon'

GOLD = (236, 196, 80)          # stair faces
GOLD_LT = (255, 240, 168)      # stair treads
INK = (255, 232, 128)          # figure, x64
IRON = (52, 50, 66)
IRON_LT = (98, 94, 120)
IRON_DK = (28, 27, 38)
DARK = (14, 13, 20)           # letters cut into the gold, shadows

WALKER = [
    '...####..',
    '..#####..',
    '..#####..',
    '...####..',
    '....##...',
    '...#####.',
    '...#####.',
    '..#######',
    '..#######',
    '.#.######',
    '.#.######',
    '...####.#',
    '...##.##.',
    '...##.##.',
    '..##..##.',
    '..##...##',
    '.##....##',
    '.##....##',
    '##.....##',
    '###....##',
    '.......##',
]
WALKER = [[c == '#' for c in row] for row in WALKER]

LETTERS = {
    'E': ['11111', '10000', '11110', '10000', '11111'],
    'X': ['10001', '01010', '00100', '01010', '10001'],
    'I': ['11111', '00100', '00100', '00100', '11111'],
    'T': ['11111', '00100', '00100', '00100', '00100'],
    '6': ['01110', '10000', '10000', '11111', '10001', '10001', '01110'],
    '4': ['00010', '00110', '01010', '10010', '11111', '00010', '00010'],
}
LETTERS = {k: [[c == '1' for c in r] for r in v] for k, v in LETTERS.items()}


def rect(img, x0, y0, x1, y1, c):
    """Inclusive fill, clipped to the canvas."""
    for y in range(max(0, y0), min(S, y1 + 1)):
        for x in range(max(0, x0), min(S, x1 + 1)):
            img.putpixel((x, y), c)


def stamp(img, mask, ox, oy, fill, sc=1):
    for y, row in enumerate(mask):
        for x, on in enumerate(row):
            if on:
                rect(img, ox + x * sc, oy + y * sc, ox + (x + 1) * sc - 1, oy + (y + 1) * sc - 1, fill)


def iron_ground(img):
    """Aged iron plate face with a faint course line and a soft vignette."""
    rect(img, 0, 0, S - 1, S - 1, IRON)
    for y in range(S):                                        # vignette
        for x in range(S):
            k = max(0.0, (max(abs(x - 31.5), abs(y - 31.5)) - 18) / 14.0)
            if k > 0:
                p = img.getpixel((x, y))
                img.putpixel((x, y), tuple(int(v * (1 - 0.45 * k)) for v in p))


def stairs(img):
    """Landing plus three steps, descending right. Each riser face carries one letter of EXIT."""
    tread = 25                                   # landing surface row
    pitch = 8                                    # 1 px tread + 7 px riser face
    spans = ((0, 19), (20, 32), (33, 45), (46, 59))
    for i, ((x0, x1), ch) in enumerate(zip(spans, 'EXIT')):
        top = tread + i * pitch
        rect(img, x1 + 1, top + 1, min(x1 + 4, S - 1), top + 4, DARK)           # shadow under the tread lip
        rect(img, x0, top, x1, top, GOLD_LT)                                   # tread
        rect(img, x0, top + 1, x1, top + 7, GOLD)                              # riser face
        rect(img, x0, top + 1, x0, top + 7, (188, 146, 44))                     # shaded step edge
        stamp(img, LETTERS[ch], x0 + (x1 - x0 + 1 - 5) // 2, top + 2, DARK)


def scene():
    img = Image.new('RGB', (S, S), IRON)
    iron_ground(img)
    stairs(img)
    stamp(img, WALKER, 9, 4, INK)                                 # rows 4..24, feet on the landing
    img.putpixel((14, 5), DARK)                                   # eye
    # x64 beside the head: a small times sign, then the block digits
    for x, y in ((20, 7), (22, 7), (21, 8), (20, 9), (22, 9)):
        img.putpixel((x, y), INK)
    stamp(img, LETTERS['6'], 24, 6, INK)
    stamp(img, LETTERS['4'], 30, 6, INK)
    # plate bevel
    rect(img, 0, 0, S - 1, 1, IRON_LT)
    rect(img, 0, 0, 1, S - 1, IRON_LT)
    rect(img, 0, S - 2, S - 1, S - 1, IRON_DK)
    rect(img, S - 2, 0, S - 1, S - 1, IRON_DK)
    return img


def scaled(img, size):
    """Pixel art: exact multiples stay crisp (NEAREST), anything else is box-averaged."""
    return img.resize((size, size), Image.Resampling.NEAREST if size % S == 0 else Image.Resampling.BOX)


def sheet(img):
    big, sizes, pad = 256, (128, 64, 48, 32), 14
    w = pad + big + 12 + sum(sizes) + pad * (len(sizes) - 1)
    out = Image.new('RGB', (w, pad * 2 + big), (34, 34, 42))
    x, sy = pad, pad + big - 128
    out.paste(img.resize((big, big), Image.Resampling.NEAREST), (x, pad))
    x += big + 12
    for sz in sizes:
        out.paste(scaled(img, sz), (x, sy + 128 - sz))
        x += sz + pad
    out.save(OUT)
    print(OUT)


def ship(img):
    os.makedirs(ICON_DIR, exist_ok=True)
    for size in (64, 128, 144, 180, 192, 256, 512):
        scaled(img, size).save(f'{ICON_DIR}/lootfall_icon_{size}.png')
    small = [scaled(img, n) for n in (16, 24, 32, 48, 64, 128, 256)]
    small[-1].save(f'{ICON_DIR}/lootfall_icon.ico', format='ICO', append_images=small[:-1],
                   sizes=[(n, n) for n in (16, 24, 32, 48, 64, 128, 256)])
    # Adaptive launcher layers (Android 8+): launchers mask to the centre 264 px of 432, so the
    # full-bleed 64 px art sits at 3x (192 px) in the middle over a dimmed, blurred copy of itself.
    mono = Image.new('RGBA', (432, 432), (255, 255, 255, 0))
    art = Image.new("RGBA", (192, 192), (255, 255, 255, 255))
    art.putalpha(scaled(img, 192).convert("L").point(lambda v: 255 if v > 150 else 0))
    mono.paste(art, (120, 120))
    mono.save(f'{ICON_DIR}/lootfall_icon_monochrome.png')
    fg = Image.new('RGBA', (432, 432), (0, 0, 0, 0))
    fg.paste(scaled(img, 192).convert('RGBA'), (120, 120))
    fg.save(f'{ICON_DIR}/lootfall_icon_adaptive_fg.png')
    bg = scaled(img, 432).convert('RGB').filter(ImageFilter.GaussianBlur(18))
    bg = Image.eval(bg, lambda v: v * 2 // 5).convert('RGBA')
    bg.save(f'{ICON_DIR}/lootfall_icon_adaptive_bg.png')
    print('shipped:', sorted(os.listdir(ICON_DIR)))


if __name__ == '__main__':
    assert all(len(r) == 9 for r in WALKER), [len(r) for r in WALKER]
    icon = scene()
    sheet(icon)
    if '--ship' in sys.argv:
        ship(icon)
