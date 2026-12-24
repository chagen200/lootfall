"""Wave-3 asset batch on the free local RD Flow 64 model.

Covers the gaps the engine is still painting as vector silhouettes, plus the loot
side of the mimic ask:

  * 5 wave-2 mobs that have no sheet yet (ghoul, revenant, bat, rat, ogre)
  * a *disguised* mimic chest (closed lid, faint teeth seam) - the shape the
    mimic wears before it aggros
  * a plain treasure chest used for the rarity-tinted loot drops

Same honest intermediate as roster_build.py: front + back views per creature,
mirrored left/right, emitted as a 4-row x 1-col sheet at 64px cells so the engine
reads it with zero code change (SpriteSheets.draw_mob honours <kind>.json).

  python art_probe/wave3_build.py --gen      # only generate raws + review sheet
  python art_probe/wave3_build.py --compose  # only compose sheets from PICKS
  python art_probe/wave3_build.py            # gen missing raws, then compose

Review sheet: art_probe/wave3_review.png (front takes 0-2 then back takes 0-2)
Writes: assets/sprites/enemy/<kind>.png + .json, assets/sprites/props/chest*.png,
        MANIFEST entries
"""
import json, os, sys, hashlib, time

# See roster_build.py: Hermes injects PYTHONPATH entries that shadow this venv's
# Pillow with a broken copy (ImportError: _imaging). Scrub before importing PIL.
os.environ.pop("PYTHONPATH", None)
os.environ["PYTHONNOUSERSITE"] = "1"
# ...but the running interpreter's OWN site-packages also sits under a hermes path
# when Hermes launches us, so keep sys.prefix and drop only foreign entries — a
# blanket scrub deletes the only Pillow and dies with ModuleNotFoundError.
_own = os.path.normcase(os.path.join(sys.prefix, "Lib", "site-packages"))
sys.path[:] = [p for p in sys.path
               if os.path.normcase(p).startswith(_own)
               or not ("hermes" in p.replace("\\", "/").lower() and "site-packages" in p)]
from PIL import Image

BASE = r"C:\Users\chase\lootfall"
RAW = os.path.join(BASE, "art_probe", "wave3_raw")
os.makedirs(RAW, exist_ok=True)

CELL, STEPS, N = 64, 8, 3
STYLE = ("pixel art top-down rpg enemy sprite, {subj}, {view} view, dark fantasy, "
         "hard black outline, flat shading, readable silhouette, transparent background, "
         "no ground shadow, no text, single character centered")

# creatures: need front + back
ROSTER = {
    "ghoul":    "gaunt reanimated ghoul, hunched, long clawed hands, torn burial wraps, ribs showing",
    "revenant": "towering revenant knight, broken black armour plates, hollow eye sockets, dragging a notched cleaver",
    "bat":      "cave bat with wide spread membrane wings, small fanged head, tattered wing edges",
    "rat":      "giant dungeon rat, matted grey fur, long bare tail, bared yellow incisors",
    "ogre":     "bloated ogre brute, tiny head, huge knuckled fists, leather loincloth, warts",
}

# props: front only, the engine paints them flat (no facing)
PROPS = {
    "chest_mimic": "closed wooden treasure chest with iron bands and a gold lock, a row of tiny white teeth showing along the lid seam",
    "chest_loot":  "closed banded wooden treasure chest, iron corners, simple gold lock, plain and readable",
}

PROP_STYLE = ("pixel art top-down rpg prop, {subj}, front view, dark fantasy, hard black outline, "
              "flat shading, transparent background, no ground shadow, no text, centered")

# picked by eye from art_probe/wave3_review.png at 2x
PICKS = {
    "ghoul":    (0, 0),
    "revenant": (0, 2),
    "bat":      (0, 2),
    "rat":      (0, 0),
    "ogre":     (0, 0),
}
PROP_PICKS = {"chest_mimic": 0, "chest_loot": 1}

DO_GEN = "--compose" not in sys.argv
DO_COMPOSE = "--gen" not in sys.argv

pipe = None

def raw_path(tag, view, i):
    return os.path.join(RAW, "%s_%s_%d.png" % (tag, view, i))

def generate(tag, view, subj):
    paths = [raw_path(tag, view, i) for i in range(N)]
    if all(os.path.exists(p) for p in paths):
        return
    global pipe
    if pipe is None:
        sys.path.insert(0, r"C:\Users\chase\ComfyUI\custom_nodes\rd-flow-64")
        from rdflow import Pipeline
        pipe = Pipeline.load(text_device="cuda", model_device="cuda", precision="bf16")
        print("pipeline ready", flush=True)
    cap = (STYLE if tag in ROSTER else PROP_STYLE).format(subj=subj, view=view)
    imgs = pipe(cap, n=N, seed=5150, steps=STEPS)
    if not isinstance(imgs, list):
        imgs = [imgs]
    for i, im in enumerate(imgs[:N]):
        im.convert("RGBA").save(paths[i])
    print("gen", tag, view, flush=True)

def match_palette(src_im, ref_im):
    """Same creature from behind must not drift hue/value."""
    import numpy as np
    a = np.asarray(src_im.convert("RGB"), dtype=np.float32)
    b = np.asarray(ref_im.convert("RGB"), dtype=np.float32)
    ma, mb = np.asarray(src_im.split()[3]) > 8, np.asarray(ref_im.split()[3]) > 8
    if not ma.any() or not mb.any():
        return src_im
    ratio = b[mb].mean(axis=0) / np.maximum(a[ma].mean(axis=0), 1.0)
    rgb = np.clip(a * ratio, 0, 255).astype(np.uint8)
    out = Image.fromarray(rgb, "RGB").convert("RGBA")
    out.putalpha(src_im.split()[3])
    return out

# ---------- generate ----------
if DO_GEN:
    for tag, subj in ROSTER.items():
        generate(tag, "front", subj)
        generate(tag, "back", subj)
    for tag, subj in PROPS.items():
        generate(tag, "front", subj)

    # review contact sheet: rows = prompt, cols = front 0..2 then back 0..2
    tags = list(ROSTER) + list(PROPS)
    Z = 3  # 3x zoom so the pixels are judged at size
    tiles = len(tags)
    sheet = Image.new("RGBA", (CELL * 6 * Z, CELL * tiles * Z), (26, 22, 30, 255))
    for r, tag in enumerate(tags):
        for c in range(6):
            view = "front" if c < 3 else "back"
            i = c if c < 3 else c - 3
            p = raw_path(tag, view, i)
            if not os.path.exists(p):
                continue
            im = Image.open(p).convert("RGBA").resize((CELL * Z, CELL * Z), Image.NEAREST)
            sheet.alpha_composite(im, (c * CELL * Z, r * CELL * Z))
    sheet.save(os.path.join(BASE, "art_probe", "wave3_review.png"))
    print("review sheet done", flush=True)

if not DO_COMPOSE:
    print("gen-only run; review art_probe/wave3_review.png then fill PICKS")
    raise SystemExit(0)

# ---------- compose ----------
MAN = os.path.join(BASE, "assets", "sprites", "MANIFEST.json")
man = json.load(open(MAN, encoding="utf-8"))
man.setdefault("entries", [])
by_name = {e.get("name"): e for e in man["entries"] if isinstance(e, dict)}

def upsert(name, rec):
    if by_name.get(name) is not None:
        by_name[name].update(rec)
    else:
        man["entries"].append(rec)
        by_name[name] = rec

for kind, subj in ROSTER.items():
    fi, bi = PICKS[kind]
    front = Image.open(raw_path(kind, "front", fi)).convert("RGBA").resize((CELL, CELL), Image.LANCZOS)
    back = Image.open(raw_path(kind, "back", bi)).convert("RGBA").resize((CELL, CELL), Image.LANCZOS)
    back = match_palette(back, front)
    left = front.transpose(Image.FLIP_LEFT_RIGHT)

    sheet = Image.new("RGBA", (CELL, CELL * 4), (0, 0, 0, 0))
    for row, im in enumerate([front, left, front, back]):
        sheet.alpha_composite(im, (0, row * CELL))

    out_png = os.path.join(BASE, "assets", "sprites", "enemy", kind + ".png")
    out_json = os.path.join(BASE, "assets", "sprites", "enemy", kind + ".json")
    sheet.save(out_png)
    json.dump({"cell": CELL, "cols": 1, "rows": 4}, open(out_json, "w", encoding="utf-8"), indent=1)

    upsert("enemy/" + kind, {
        "name": "enemy/" + kind,
        "tag": kind,
        "files": [os.path.relpath(out_png, BASE).replace("\\", "/"),
                  os.path.relpath(out_json, BASE).replace("\\", "/")],
        "prompt": STYLE.format(subj=subj, view="front"),
        "prompt_back": STYLE.format(subj=subj, view="back"),
        "model": "rd-flow-64",
        "request_id": ((by_name.get("enemy/" + kind) or {}).get("request_id")
                       or "local-%s-%d" % (kind, int(time.time()))),
        "size": CELL, "rows": 4, "cols": 1, "steps": STEPS, "seed": 5150,
        "picks": {"front": fi, "back": bi},
        "billing": {"source": "local", "cost_usd": 0.0, "plan": "none"},
        "sha256": hashlib.sha256(open(out_png, "rb").read()).hexdigest(),
        "note": "wave3 front/back local gen, left mirrored, no walk frames",
    })
    print("built %-10s front#%d back#%d" % (kind, fi, bi), flush=True)

# props: single cell, 4 identical rows so draw_mob-style readers still work
PROP_DIR = os.path.join(BASE, "assets", "sprites", "props")
os.makedirs(PROP_DIR, exist_ok=True)
for tag, subj in PROPS.items():
    i = PROP_PICKS[tag]
    im = Image.open(raw_path(tag, "front", i)).convert("RGBA").resize((CELL, CELL), Image.LANCZOS)
    out_png = os.path.join(PROP_DIR, tag + ".png")
    im.save(out_png)
    upsert("props/" + tag, {
        "name": "props/" + tag,
        "tag": tag,
        "files": [os.path.relpath(out_png, BASE).replace("\\", "/")],
        "prompt": PROP_STYLE.format(subj=subj, view="front"),
        "model": "rd-flow-64",
        "request_id": ((by_name.get("props/" + tag) or {}).get("request_id")
                       or "local-%s-%d" % (tag, int(time.time()))),
        "size": CELL, "rows": 1, "cols": 1, "steps": STEPS, "seed": 5150,
        "picks": {"front": i},
        "billing": {"source": "local", "cost_usd": 0.0, "plan": "none"},
        "sha256": hashlib.sha256(open(out_png, "rb").read()).hexdigest(),
        "note": "wave3 prop, single cell",
    })
    print("built prop %s #%d" % (tag, i), flush=True)

json.dump(man, open(MAN, "w", encoding="utf-8"), indent=1)
print("MANIFEST entries:", len(man["entries"]))
