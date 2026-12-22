"""Clean-card verification: is RD Flow really sub-second per image, or was the slow number a
VRAM-thrash artifact of running next to ComfyUI?

Times: new caption vs cached caption, batch 4 vs batch 1, 16 steps.
"""
import sys, time, json
sys.path.insert(0, r"C:\Users\chase\ComfyUI\custom_nodes\rd-flow-64")
from rdflow import Pipeline

CAP_A = ("A plague rat the size of a dog crouches in a three quarter view, matted grey fur patchy over "
         "swollen ribs, one milky blind eye and a torn ear. Its tail drags behind it and its front claws "
         "are splayed on flat ground with a small shadow beneath. Full body, centred, nothing cut off, "
         "transparent background. Crisp limited-palette pixel art: hard dark outline, flat shading.")
CAP_B = ("A kobold spearman in a front view holds a crooked wooden spear in both hands, wearing a rusted "
         "iron cap and a strip of hide as a loincloth, scaled green skin and a long snout. Full body, "
         "centred, nothing cut off, standing on flat ground with a small shadow under the feet, "
         "transparent background. Crisp limited-palette pixel art: hard dark outline, flat shading.")

res, t0 = {}, time.time()
pipe = Pipeline.load(text_device="cuda", model_device="cuda", precision="bf16")
res["load_s"] = round(time.time() - t0, 2)

def timed(label, fn):
    t = time.time()
    fn()
    res[label] = round(time.time() - t, 3)
    print(label, res[label], flush=True)

timed("cold_first_batch4_16s", lambda: pipe(CAP_A, n=4, seed=555, steps=16))
timed("same_caption_new_seed_batch4_16s", lambda: pipe(CAP_A, n=4, seed=556, steps=16))
timed("same_caption_batch1_16s", lambda: pipe(CAP_A, n=1, seed=557, steps=16))
timed("new_caption_batch4_16s", lambda: pipe(CAP_B, n=4, seed=558, steps=16))
timed("new_caption_batch8_16s", lambda: pipe(CAP_B, n=8, seed=559, steps=16))
json.dump(res, open(r"C:\Users\chase\lootfall\art_probe\verify_speed.json", "w"), indent=1)
print(json.dumps(res))
print("DONE")
