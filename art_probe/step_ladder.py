"""Same seed at 1/2/4/8/16 steps: how low can we go before the drawing breaks up?

Writes art_probe/step_ladder.png (one row per step count, 4 samples each) and
art_probe/step_ladder.json with timings.
"""
import sys, time, json
sys.path.insert(0, r"C:\Users\chase\ComfyUI\custom_nodes\rd-flow-64")
from PIL import Image
from rdflow import Pipeline

CAPTION = ("A skeletal archer with a bare skull face and burning red eye sockets stands in a front view, "
           "holding a short bone bow in one hand. Its ribs are exposed above a tattered leather wrap around "
           "the waist, and a quiver of arrows rides on its back. The figure is a full body view, centred, "
           "nothing cut off, standing on flat ground with a small shadow under the feet. The background is "
           "transparent. It is drawn in crisp limited-palette pixel art: hard dark outline, flat shading, "
           "pale bone whites against brown leather.")

pipe = Pipeline.load(text_device="cuda", model_device="cuda", precision="bf16")
rows, timings = [], {}
for steps in (1, 2, 4, 8, 16):
    t0 = time.time()
    imgs = pipe(CAPTION, n=4, seed=101, steps=steps)
    dt = round(time.time() - t0, 2)
    timings[steps] = dt
    rows.append((steps, imgs))
    print(f"steps={steps:2d}  {dt:6.2f}s  ({dt/4:.2f}s per image)", flush=True)

S, pad = 64, 4
W = 4 * (S + pad) + pad
H = len(rows) * (S + pad) + pad
sheet = Image.new("RGBA", (W, H), (28, 24, 34, 255))
for r, (steps, imgs) in enumerate(rows):
    for c, im in enumerate(imgs):
        sheet.alpha_composite(im.convert("RGBA"), (pad + c * (S + pad), pad + r * (S + pad)))
sheet = sheet.resize((W * 4, H * 4), Image.NEAREST)
sheet.save(r"C:\Users\chase\lootfall\art_probe\step_ladder.png")
json.dump(timings, open(r"C:\Users\chase\lootfall\art_probe\step_ladder.json", "w"), indent=1)
print("timings", json.dumps(timings))
print("DONE")
