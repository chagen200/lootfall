"""Time RD Flow 64 end to end on this box: load, prompt read, draw.

Run with the CUDA torch env, not the cpu one:
  C:/Users/chase/ComfyUI/comfyui-env/Scripts/python.exe art_probe/bench_rdflow.py
"""
import sys, time, json
sys.path.insert(0, r"C:\Users\chase\ComfyUI\custom_nodes\rd-flow-64")

import torch
print("torch", torch.__version__, "cuda", torch.cuda.is_available())
if torch.cuda.is_available():
    print("device", torch.cuda.get_device_name(0))
    free, total = torch.cuda.mem_get_info()
    print("vram free %.1f / %.1f GB" % (free / 1e9, total / 1e9))

CAPTION = ("A single green slime blob with two round black eyes sits in the centre of the frame. "
           "The body is a rounded dome of bright lime green, wider at the base, with a darker green "
           "shadow along its bottom edge and a small pale green highlight on the upper left of the "
           "dome. Two round black eyes with single white pixels of shine sit side by side in the "
           "middle of the body, and a thin dark mouth curves underneath them. The blob rests flat on "
           "the ground with a slightly flattened base. It is drawn as a full-body front view, centred, "
           "filling most of the height with clear space around it, nothing cut off. The background is "
           "transparent. The art uses dark outlines, flat shading and a limited green palette.")

from rdflow import Pipeline

out = {}
for prec in ("bf16",):
    t0 = time.time()
    pipe = Pipeline.load(text_device="cuda", model_device="cuda", precision=prec)
    out["load_s"] = round(time.time() - t0, 2)
    print("load %.2fs" % out["load_s"])

    t0 = time.time()
    imgs = pipe(CAPTION, n=4, seed=11)          # includes the prompt read
    out["first_4_s"] = round(time.time() - t0, 2)
    print("first 4 images %.2fs" % out["first_4_s"])

    t0 = time.time()
    imgs = pipe(CAPTION, n=4, seed=12)          # same caption re-read (should hit any caption cache)
    out["second_4_s"] = round(time.time() - t0, 2)
    print("second 4 images %.2fs" % out["second_4_s"])

    t0 = time.time()
    imgs = pipe(CAPTION, n=4, seed=13, steps=8)
    out["4_at_8steps_s"] = round(time.time() - t0, 2)
    print("4 images @8 steps %.2fs" % out["4_at_8steps_s"])

    print("sizes", [im.size for im in imgs], imgs[0].mode)
    imgs[0].save(r"C:\Users\chase\lootfall\art_probe\bench_slime.png")

json.dump(out, open(r"C:\Users\chase\lootfall\art_probe\bench_rdflow.json", "w"), indent=1)
print("RESULT", json.dumps(out))
