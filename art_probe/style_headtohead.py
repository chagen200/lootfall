"""Head-to-head: local RD Flow 64 (free weights, ~0.6s/img) vs the rd_plus API output already
banked in assets/sprites/MANIFEST.json.

For three archetypes that already have an approved rd_plus sprite, regenerate the same caption
locally at 8 steps and stack row-by-row: reference on the left, four local takes to the right.
Output: art_probe/style_headtohead.png
"""
import json, os, sys
from PIL import Image

BASE = r"C:\Users\chase\lootfall"
sys.path.insert(0, r"C:\Users\chase\ComfyUI\custom_nodes\rd-flow-64")
from rdflow import Pipeline

WANT = ["race_vampire", "enemy_wretch", "cultist"]

entries = json.load(open(os.path.join(BASE, "assets", "sprites", "MANIFEST.json"), encoding="utf-8"))["entries"]
picked = []
for tag in WANT:
    for e in entries:
        if e.get("tag") == tag or e.get("name", "").endswith(tag):
            files = [f for f in e.get("files", []) if os.path.exists(os.path.join(BASE, f))]
            if files and e.get("prompt"):
                picked.append((tag, e["prompt"], files[0]))
                break
print("picked:", [(p[0], p[2]) for p in picked], flush=True)

STEPS, N, CELL = 8, 4, 192
pipe = Pipeline.load(text_device="cuda", model_device="cuda", precision="bf16")

rows = []
for tag, prompt, ref in picked:
    imgs = pipe(prompt, n=N, seed=1234, steps=STEPS)
    if not isinstance(imgs, list):
        imgs = [imgs]
    refim = Image.open(os.path.join(BASE, ref)).convert("RGBA")
    refim.thumbnail((CELL, CELL), Image.NEAREST)
    row = [refim]
    for im in imgs[:N]:
        im = im.convert("RGBA")
        im.thumbnail((CELL, CELL), Image.NEAREST)
        row.append(im)
    rows.append((tag, row))
    print("done", tag, flush=True)

cols = 1 + N
sheet = Image.new("RGBA", (CELL * cols, CELL * len(rows)), (26, 22, 28, 255))
for r, (tag, row) in enumerate(rows):
    for c, im in enumerate(row):
        x = c * CELL + (CELL - im.width) // 2
        y = r * CELL + (CELL - im.height) // 2
        sheet.alpha_composite(im, (x, y))
out = os.path.join(BASE, "art_probe", "style_headtohead.png")
sheet.save(out)
print("WROTE", out)
print("ROWS(left=rd_plus reference, right=local rd-flow-64 @8 steps):", [t for t, _ in rows])
