"""Build new enemy archetype sheets on the free local RD Flow 64 model.

The engine wants one sheet per kind: 4 rows (down, left, right, up) x N walk frames, square cells
(see SpriteSheets.draw_mob). A 271M model cannot draw a coherent 4x4 walk grid, so this builds the
honest intermediate: front and back views generated per kind, mirrored into the left/right rows,
emitted as a 4-row x 1-col sheet at 64px cells. The engine already reads cell/cols/rows from a
sibling <kind>.json, so cols=1 sheets play today with zero code change.

Walk cycles still have to come from the API (rd_animation__four_angle_walking_idle).

Raw takes are kept in art_probe/roster_raw/ so a sheet can be recomposed without regenerating.
PICKS chooses one front take and one back take per kind.

  python art_probe/roster_build.py            # generate missing raws, then compose
  python art_probe/roster_build.py --compose  # re-compose from existing raws using PICKS

Writes: assets/sprites/enemy/<kind>.png + .json, MANIFEST entries
"""
import json, os, sys, hashlib, time

# Hermes injects PYTHONPATH entries that shadow this venv's Pillow with a broken
# copy (ImportError: _imaging). Scrub them before importing PIL so a plain
# `python art_probe/roster_build.py` works in any shell.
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
RAW = os.path.join(BASE, "art_probe", "roster_raw")

CELL, STEPS, N = 64, 8, 3
STYLE = ("pixel art top-down rpg enemy sprite, {subj}, {view} view, dark fantasy, "
         "hard black outline, flat shading, readable silhouette, transparent background, "
         "no ground shadow, no text, single character centered")

ROSTER = {
    "husk":     "armored undead soldier with a rusted sword and cracked helm",
    "sporeling": "small fungal creature with a bulbous glowing spore cap",
    "wisp":     "floating spell-orb spirit with trailing tattered robes",
    "hound":    "lean two-headed dungeon hound with matted fur",
    "golem":    "hulking stone construct with glowing rune seams",
    "mimic":    "loot chest mimic with teeth in the lid and a long tongue",
}

# (front take, back take) picked by eye from art_probe/roster_review.png at 2x
# indices are per-view takes (0..N-1). Columns 3-6 of roster_review.png are back takes 0-2.
PICKS = {
    "husk":      (1, 1),
    "sporeling": (0, 2),
    "wisp":      (2, 1),
    "hound":     (0, 2),
    "golem":     (0, 1),
    "mimic":     (2, 2),
}

COMPOSE_ONLY = "--compose" in sys.argv
os.makedirs(RAW, exist_ok=True)

def raw_path(kind, view, i):
    return os.path.join(RAW, "%s_%s_%d.png" % (kind, view, i))

pipe = None

def generate(kind, view, subj):
    paths = [raw_path(kind, view, i) for i in range(N)]
    if all(os.path.exists(p) for p in paths):
        return
    if COMPOSE_ONLY:
        raise SystemExit("missing raws for %s %s" % (kind, view))
    global pipe
    if pipe is None:
        sys.path.insert(0, r"C:\Users\chase\ComfyUI\custom_nodes\rd-flow-64")
        from rdflow import Pipeline
        pipe = Pipeline.load(text_device="cuda", model_device="cuda", precision="bf16")
        print("pipeline ready", flush=True)
    cap = STYLE.format(subj=subj, view=view)
    imgs = pipe(cap, n=N, seed=4242, steps=STEPS)
    if not isinstance(imgs, list):
        imgs = [imgs]
    for i, im in enumerate(imgs[:N]):
        im.convert("RGBA").save(paths[i])
    print("gen", kind, view, flush=True)

def match_palette(src_im, ref_im):
    """Same creature from behind must not drift hue/value. Scale src's mean RGB onto ref's mean."""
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

MAN = os.path.join(BASE, "assets", "sprites", "MANIFEST.json")
man = json.load(open(MAN, encoding="utf-8"))
man.setdefault("entries", [])

by_name = {e.get("name"): e for e in man["entries"] if isinstance(e, dict)}

for kind, subj in ROSTER.items():
    for view in ("front", "back"):
        generate(kind, view, subj)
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

    rec = {
        "name": "enemy/" + kind,
        "tag": kind,
        "files": [os.path.relpath(out_png, BASE).replace("\\", "/"),
                  os.path.relpath(out_json, BASE).replace("\\", "/")],
        "prompt": STYLE.format(subj=subj, view="front"),
        "prompt_back": STYLE.format(subj=subj, view="back"),
        "model": "rd-flow-64",
        # recomposing reuses the original take id; a fresh id only when the sheet is new
        "request_id": ((by_name.get("enemy/" + kind) or {}).get("request_id")
                       or "local-%s-%d" % (kind, int(time.time()))),
        "size": CELL, "rows": 4, "cols": 1, "steps": STEPS, "seed": 4242,
        "picks": {"front": fi, "back": bi},
        "billing": {"source": "local", "cost_usd": 0.0, "plan": "none"},
        "sha256": hashlib.sha256(open(out_png, "rb").read()).hexdigest(),
        "note": "front/back local gen, left mirrored, no walk frames",
    }
    if by_name.get("enemy/" + kind) is not None:
        by_name["enemy/" + kind].update(rec)
    else:
        man["entries"].append(rec)
        by_name["enemy/" + kind] = rec
    print("built %-10s front#%d back#%d" % (kind, fi, bi), flush=True)

json.dump(man, open(MAN, "w", encoding="utf-8"), indent=1)
print("MANIFEST entries:", len(man["entries"]))

