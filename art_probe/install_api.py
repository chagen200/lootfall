"""Install retrodiffusion.ai 4x4 walk/idle sheets into the game's sprite slots.

The API returns rows in the order down, left, up, right.  The engine reads
down, left, right, up (SpriteSheets.row_for), so rows 2 and 3 are swapped on
the way in.  Nothing else about the art is touched: cell size and row count
are written into a sheet.json beside the png, the same way the hand-authored
sheets declare themselves.

    py -3 art_probe/install_api.py --dry      # show the plan
    py -3 art_probe/install_api.py            # write it

Source pngs live in art_probe/api_raw/.  Keep them: re-running is free, and a
regenerate just replaces one file and re-runs this script.
"""
import argparse
import json
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
RAW = os.path.join(HERE, "api_raw")

# raw file -> (destination png, cell size to write, resize-to cell or None)
JOBS = [
    # mimics: the sheet the gatekeeper chest actually needed - a lid with
    # teeth, four directions, eight frames of chewing
    ("mimic_walkidle.png", "assets/sprites/enemy/mimic.png", 64, None),
    # husks: hooded things.  Same 64 cell the old one-pose sheet used
    ("ghoul_walkidle.png", "assets/sprites/enemy/husk.png", 64, None),
    # revenant -> the armoured sentinel line
    ("revenant_walkidle.png", "assets/sprites/enemy/sentinel.png", 48, 48),
    # ogre -> the brute slot, scaled down so it stays the same size on screen
    ("ogre_walkidle_v2.png", "assets/sprites/enemy/brute.png", 48, 48),
    # hero silhouettes: alternate bodies picked up in the Look screen
    ("hero_ashen_walkidle.png", "assets/sprites/hero/ashen/body.png", 48, 48),
    ("hero_duelist_v2.png", "assets/sprites/hero/duelist/body.png", 48, 48),
    ("hero_ranger_walkidle.png", "assets/sprites/hero/ranger/body.png", 48, 48),
]

COLS = 4
ROWS = 4
SRC_CELL = 64   # what rd_animation__large_walking_idle hands back


def load(path):
    from PIL import Image
    return Image.open(path).convert("RGBA")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry", action="store_true")
    args = ap.parse_args()

    done = 0
    skipped = []
    for src_name, dst_rel, cell, resize_cell in JOBS:
        src = os.path.join(RAW, src_name)
        dst = os.path.join(ROOT, dst_rel)
        if not os.path.exists(src):
            skipped.append(src_name + " (no such raw file)")
            continue
        im = load(src)
        src_cell = im.size[0] // COLS if im.size[0] == im.size[1] else 0
        if src_cell not in (48, 64) or im.size != (src_cell * COLS, src_cell * ROWS):
            # the API hands back a square 4x4; anything else is a different
            # style and needs a human look before it lands
            skipped.append("%s (%dx%d)" % (src_name, im.size[0], im.size[1]))
            continue
        # rows: down, left, up, right -> down, left, right, up
        swap = src_cell
        band_a = im.crop((0, swap * 2, im.size[0], swap * 3))
        band_b = im.crop((0, swap * 3, im.size[0], swap * 4))
        im.paste(band_b, (0, swap * 2))
        im.paste(band_a, (0, swap * 3))
        out_cell = cell
        if resize_cell and resize_cell != cell:
            out_cell = resize_cell
            im = im.resize((resize_cell * COLS, resize_cell * ROWS), _resample())
        print("%-26s -> %-44s cell %d" % (src_name, dst_rel, out_cell))
        if args.dry:
            continue
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        im.save(dst)
        meta = {"cell": out_cell, "cols": COLS, "rows": ROWS}
        if "/hero/" in dst_rel.replace("\\", "/"):
            meta["tint"] = "color"
        with open(os.path.splitext(dst)[0] + ".json", "w", encoding="utf-8") as f:
            json.dump(meta, f, indent=1)
        if args.dry is False and os.path.exists(dst + ".import"):
            # godot re-imports on next launch; leave the sidecar alone
            pass
        done += 1

    if skipped:
        print("\nskipped:")
        for s in skipped:
            print("  " + s)
    print("\n%d installed" % done)
    return 0 if done or args.dry else 1


def _resample():
    from PIL import Image
    return Image.LANCZOS


if __name__ == "__main__":
    sys.exit(main())
