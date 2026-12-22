"""Step ladder v2: 2/4/8/16 steps at one seed, saved incrementally so a wedge costs one row.

ComfyUI must be flushed first (POST /free) or the card wedges with two CUDA jobs on 12 GB.
"""
import sys, time, json, os
sys.path.insert(0, r"C:\Users\chase\ComfyUI\custom_nodes\rd-flow-64")
from PIL import Image
from rdflow import Pipeline

OUT = r"C:\Users\chase\lootfall\art_probe"
CAPTION = ("A skeletal archer with a bare skull face and burning red eye sockets stands in a front view, "
           "holding a short bone bow in one hand. Its ribs are exposed above a tattered leather wrap around "
           "the waist, and a quiver of arrows rides on its back. The figure is a full body view, centred, "
           "nothing cut off, standing on flat ground with a small shadow under the feet. The background is "
           "transparent. It is drawn in crisp limited-palette pixel art: hard dark outline, flat shading, "
           "pale bone whites against brown leather.")

t0 = time.time()
pipe = Pipeline.load(text_device="cuda", model_device="cuda", precision="bf16")
print("load %.1fs" % (time.time() - t0), flush=True)

pipe(CAPTION, n=1, seed=7, steps=2)          # warm-up, keeps step timings honest
print("warm done %.1fs" % (time.time() - t0), flush=True)

STEPS = (2, 4, 8, 16)
timings, imgs_by_step = {}, {}
for steps in STEPS:
    t = time.time()
    imgs = pipe(CAPTION, n=4, seed=101, steps=steps)
    dt = round(time.time() - t, 2)
    timings[steps] = dt
    imgs_by_step[steps] = imgs
    json.dump(timings, open(os.path.join(OUT, "step_ladder.json"), "w"), indent=1)

    S, pad = 64, 4
    done = [s for s in STEPS if s in imgs_by_step]
    W, H = 4 * (S + pad) + pad, len(done) * (S + pad) + pad
    sheet = Image.new("RGBA", (W, H), (28, 24, 34, 255))
    for r, s in enumerate(done):
        for c, im in enumerate(imgs_by_step[s]):
            sheet.alpha_composite(im.convert("RGBA"), (pad + c * (S + pad), pad + r * (S + pad)))
    sheet.resize((W * 4, H * 4), Image.NEAREST).save(os.path.join(OUT, "step_ladder.png"))
    print(f"steps={steps:2d}  {dt:6.2f}s  ({dt/4:.2f}s per image)", flush=True)

print("timings", json.dumps(timings))
print("DONE")
