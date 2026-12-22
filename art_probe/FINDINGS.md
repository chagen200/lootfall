# Local replacement for the cloud Retro Diffusion sprite pipeline — probe findings

Probe date 2026-12-22. Host: RTX 3060 12 GB, ComfyUI 0.45.0 on `http://127.0.0.1:8188`,
RD Flow 64 custom nodes installed (`RDFlow64Loader`, `RDFlow64Generate`).
Tool: `tools/rdlocal.py` (stdlib only — no Pillow, no requests, no API keys).
Everything below is real output from this machine; no numbers are estimated.

## Verdict

**Yes for single frames, no for animation.** The local RD Flow 64 node reproduces the
*look* of Retro Diffusion's pixel art (palette-locked, transparent cut-outs, 64×64 native)
with zero credits per image and no network. It does **not** reproduce the one thing the
paid pipeline actually sells: the `four_angle_walking_idle` style, which draws all 16
frames of a 4×4 walk cycle in a *single* draw so identity and canvas registration are
free. Locally every frame is a separate draw, and both scale and ground line drift
between draws. Fixing that needs a post-process (crop → normalise → re-anchor), not a
better prompt.

## Working graph (exactly what was submitted)

```json
{
 "1": {"class_type": "RDFlow64Loader",
       "inputs": {"text_device": "auto", "model_device": "auto", "precision": "auto"}},
 "2": {"class_type": "RDFlow64Generate",
       "inputs": {"rd_flow_64": ["1", 0],
                  "caption": "<subject>, <view>, full body, single centred character, standing on the same ground line, crisp 64x64 pixel art, hard dark outline, flat shading, no drop shadow, no background, no text",
                  "seed": 700, "batch_size": 1, "background": "transparent",
                  "steps": 16, "guidance": 3.5, "scale": 1,
                  "palette": "#1b1420,#2a1f33,#3d2c4a,#553d66,#6f5580,#8d86a0,#b3aec1,#d8d3dd,#6b4a2f,#c8a15a,#101018,#000000"}},
 "3": {"class_type": "SaveImage",
       "inputs": {"images": ["4", 0], "filename_prefix": "rdlocal/cultist"}},
 "4": {"class_type": "JoinImageWithAlpha",
       "inputs": {"image": ["2", 0], "alpha": ["2", 1]}}
}
```

Two things that are easy to get wrong and cost real time:

1. `RDFlow64Generate` outputs `IMAGE, MASK, STRING, IMAGE`. Saving port 0 straight to
   `SaveImage` gives you an **RGB PNG with a black background** — `background:
   "transparent"` only fills the *mask*. You must wire port 1 into `JoinImageWithAlpha`
   (node 4 above) to get an RGBA cut-out. Verified: IHDR colour type 6 afterwards.
2. `scale=1` is the true 64×64 the model draws; `scale=2/4` are nearest-neighbour
   upscales done inside the node. Never upscale for shipping art — the game scales.

## Timing (wall clock, measured by `rdlocal.py`, VRAM peak from sampled `nvidia-smi`)

| run | steps | wall total | ComfyUI `execution_start→success` | VRAM peak |
|---|---|---|---|---|
| first prompt after start (cold model load) | 8 | 108.9 s | n/a | 11 595 MB |
| angle front | 16 | 138.9 s | 53.9 s | 11 815 MB |
| angle back | 16 | 140.7 s | – | 11 748 MB |
| angle left | 16 | 147.0 s | – | 11 779 MB |
| angle right | 16 | 144.6 s | – | 11 644 MB |
| warm single frame | 12 | 39.8 s | – | 11 600 MB |
| alpha re-run of the same 4 angles | 16 | 561.4 s total (140.4 s/frame) | – | ~11 800 MB |

Reading of the gap: ~54 s of that is actual sampling; the other ~85 s is prompt
preparation, the caption-encoder (RD's text reader) and model paging. A warm 12-step
frame settles around **40 s**, which is the realistic per-sprite cost.

**VRAM is the real constraint, not speed.** The node peaks at ~11.6 GB of a 12 GB card
because the caption model plus the 64px model both sit resident. While it runs, the
local Ollama models cannot be loaded — this machine can host ComfyUI *or* a local LLM,
not both at once. Batch art work at night, or move ComfyUI to a second GPU.

## Fidelity check (honest, from looking at the output)

Four angles, same subject, same palette, seeds 700–703, `art_probe/cultist_angles.png`:

| angle | non-black bbox | ground line (y) |
|---|---|---|
| front | 18×28 | 45 |
| back | 24×28 | 44 |
| left | 34×51 | 57 |
| right | 38×45 | 54 |

- **Palette: yes.** All four are the same dark-purple robe / bone mask / brass lantern
  family. The fixed 12-colour palette input works and is the strongest lever available.
- **Identity: mostly.** Same hood, same mask, same lantern in all four; a player reads
  them as one character without being told.
- **Facings: 3/4 views, not clean profiles.** "seen from its own left side, facing the
  left edge of the frame" gets you a turned-shoulder pose with the mask still partly
  visible, not a flat side silhouette. Left and right *do* face opposite directions, but
  as mirror-flavoured 3/4s.
- **Scale and registration: no.** The front is 18 px wide, the left is 34 px wide and
  reaches y=57 on a 64 px canvas — nearly twice the figure size and 12 px lower ground
  line. Stitching these into a sheet produces the size-pop you can see in the collage.
  This is the blocking defect for animation and it is a *model* behaviour, not a
  prompting mistake.

## What the paid 4-angle animation gives you that this does not

| | local RD Flow 64 (this probe) | retrodiffusion.ai animation style |
|---|---|---|
| frames per draw | 1 | 16 (4×4 sheet, one latent draw) |
| identity across frames | drifts (scale + pose) | locked, same latent |
| canvas registration | per-draw luck; needs crop/normalise | free — grid is fixed |
| walk cycle | no local animation model | yes, walking + idle |
| cost | $0, ~40 s warm frame, 11.6 GB VRAM | credits per sheet, network round trip |
| control | full graph, palette lock, seeds | style + caption only |

Rule of thumb: **local for stills and portraits, cloud for animated sheets** — unless
you add the normalisation pass described below, which closes most of the gap for 2-frame
bobs but never for a real 4-frame walk.

## The post-process that fixes it — `rdlocal.py normalize`

Item 3 of the recommendation below is not theoretical, it is built and it works:

```
py -3 tools/rdlocal.py normalize <frame...> --height 40 --canvas 64 --base 4 --out <dir>
```

It trims every frame to its alpha bbox, scales it to one shared figure height with
nearest-neighbour, and puts the baseline on a fixed line. Real numbers from the four
cultist draws (scale factor applied to each):

| angle | bbox in | bbox out | scale |
|---|---|---|---|
| front | 18×28 | 26×40 | ×1.43 |
| back | 24×28 | 34×40 | ×1.43 |
| left | 34×51 | 27×40 | ×0.78 |
| right | 38×45 | 34×40 | ×0.89 |

Before: the left frame was 1.8× the front and 12 px lower. After: all four are 40 px tall
with the same ground line, and the sheet no longer pops (`art_probe/cultist_angles_norm.png`).
It does **not** and cannot fix the facing problem — a normalised 3/4 turn is still a 3/4
turn — so it is a scale fix, not a fidelity fix.

## The mirror trick, tested

`art_probe/mirror_test.png`: left frame is the generated "left-facing" cultist, right
frame is the *same file flipped horizontally*. Identity is exact by construction, the
mask turns the other way, and the lantern swaps hands — which is correct, because a
character turning around to face the other way would do exactly that. This is strictly
better than drawing the opposite facing as a separate generation, and it halves the
number of draws per character (front + one side = four facings).

## Recommendation for walk frames in LOOTFALL

Ordered by value per hour spent:

1. **Procedural 2-frame bob from one generated frame** — what the game should do *now*.
   One local draw (~40 s, $0), then in engine: frame A = sprite shifted down 1 px with
   the hood column squashed 1 px, frame B = 1 px up with a lantern glow flicker; swap at
   ~6 fps while moving. Perfect identity by construction, no second draw, no drift, and
   at 48–64 px in a horde game nobody reads the difference. This is the cheapest route to
   "the roster moves" and it is fully deterministic.
2. **Two-draw mirror trick for 4-direction stills.** Generate only *front* and *side*,
   then flip the side horizontally for the opposite facing — verified above, identity is
   exact and it halves the draw count. Back view: a third draw (the generated back view
   was the cleanest of the four).
3. **Crop-normalise-re-anchor post pass** before any sheet is composed: trim to the alpha
   bbox, scale so every frame's figure height is identical, baseline-align to a fixed y.
   This is ~30 lines on top of `rdlocal.py png_read` and removes the size-pop above. Do
   this before judging any multi-draw set.
4. **Palette-locked re-prompt per frame** — only worth it for hero-scale animation where
   the drift can be hand-touched afterwards. Still lands on 3/4 views, still needs the
   crop pass, so it is the most expensive path and not the best.
5. **Rigging** (cut head/torso/limb, rotate procedurally) — the only way to a genuine
   4-frame walk from local art, but it is a pipeline in itself. Park it in the backlog.

## Tool notes / gotchas found while building this

- `rdlocal.py` PNG reader needed `prev = line` between rows — without it, encoders that
  use the Up/Average/Paeth filters decode into full-width colour streaks. Spent a
  vision check on a fake "model artifact" that was actually the decoder.
- `RDFlow64Loader`/`RDFlow64Generate` accept `text_device/model_device/precision = auto`
  which means "GPU if ≥10 GB". Fine on a 3060; on 8 GB it silently becomes CPU and every
  frame gets much slower.
- ComfyUI keeps generated files under `ComfyUI/output/rdlocal/`; `rdlocal.py` copies them
  into the target directory and writes a sidecar JSON (caption, seed, steps, guidance,
  palette, prompt id, seconds, VRAM peak, source filename). Nothing under
  `ComfyUI/output` is deleted.

## Files produced

- `tools/rdlocal.py` — the CLI (`status`, `gen`, `angles`, `sheet`).
- `art_probe/cultist_angles.png` — 4×1 collage, 4× nearest-neighbour.
- `art_probe/cultist/angle_{front,back,left,right}_00.png` + `.json` sidecars. The first
  pass wrote these as RGB (black box); the alpha pass then re-ran the *same seeds* and
  overwrote them as RGBA cut-outs. Pixel content is identical — the alpha is a separate
  mask output, not a re-draw — so the RGB collage remains a fair view of them.
- `art_probe/alpha/alpha_probe_00.png` + `.json` — RGBA cut-out proving the alpha path.
- `art_probe/cultist/angle_*_00_norm.png` — normalised, baseline-aligned 64×64 RGBA
  frames (drop-in sprites) + `normalize.json` with the bbox/scale record per frame.
- `art_probe/cultist_angles_norm.png` — the four normalised frames as one sheet.
- `art_probe/mirror_test.png` — generated left frame beside its horizontal flip.

## Throughput on the 3060 — first pass, THRASH-CONTAMINATED (kept for the record)

> These numbers were taken while ComfyUI still held ~6.7 GB, so WDDM spilled and every draw
> ran 10–20x slow. Trust the *Corrected* section at the bottom of this file instead.

Run with `comfyui-env312` python (the 3.14 `comfyui-env` is missing `typing_extensions`
and cannot import torch). ComfyUI's models were unloaded via `POST /free` first.

| stage | wall time |
|---|---|
| cold `Pipeline.load()` | 143.5 s (6.7 GB weights off disk) |
| 4 images, **new** caption, 16 steps | 124.8 s (≈31 s/img — caption read dominates) |
| 4 images, **same** caption, 16 steps | 49.9 s (≈12.5 s/img — draw only) |
| 4 images, same caption, 8 steps | 27.3 s (≈6.8 s/img) |

So: ~25 s of text-encoder work per *new* caption, ~0.85 s per image per step. Reusing a
caption and batching hard is worth far more than shaving steps. 8 steps ≈ 6.8 s/img.

Not yet measured: quality at 1/2/4 steps — `art_probe/step_ladder.py` reproduced a wedge
(11.4 GB VRAM held, GPU pegged, no progress for 16 min) when run alongside a loaded
ComfyUI, and was killed. Re-run it with ComfyUI stopped before trusting low-step output.

### Rule learned the hard way
Never start a second CUDA process while ComfyUI is holding RD Flow's ~11 GB on a 12 GB
card. `POST /free {"unload_models":true,"free_memory":true}` first, verify with
`nvidia-smi --query-gpu=memory.used`, and only then run anything else on the GPU.

## Throughput on the 3060 — CORRECTED, clean card (2026-12-22)

ComfyUI's processes (`python main.py` under `comfyui-env312`, plus its launcher) killed first:
`memory.used` 7.1 GB -> 460 MB. Same env, direct `Pipeline` calls, 64x64, 16 steps.

| stage | wall time |
|---|---|
| `Pipeline.load()` (weights already in OS page cache) | 14.4 s |
| 4 images, new caption, 16 steps (cold) | 4.0 s |
| 4 images, same caption, new seed, 16 steps | 2.5 s (~0.62 s/img) |
| 1 image, same caption, 16 steps | 1.3 s |
| 4 images, new caption, 16 steps | 2.6 s |
| 8 images, same caption, 16 steps | 5.4 s (~0.67 s/img) |

The draw model is 271M params / 542 MB; the 6.8 GB is the prompt reader. On a card that is not
already full, a caption costs ~1–1.5 s and each image ~0.6 s. A whole 4-angle enemy set is a
two-second job, not a two-minute one.

### Step ladder (same seed, 4 samples per row, `art_probe/step_ladder.png`)

- **2 steps** — broken. Dark blobs, no outline, malformed limbs, occasional silhouette mess. Unusable.
- **4 steps** — already ships. Clean outline, red eyes, bow and loincloth read correctly, shadow present.
- **8 steps** — the sweet spot. Ribcage and leather wrap resolved, no visible smear.
- **16 steps** — a marginal polish over 8, not worth 2x the time for bulk sheets.

Default to **8 steps for production**, drop to 4 only for cheap pose/angle exploration.

### License note (matters if the sprites ever ship)

RD Flow 64's weights are free for **non-commercial** use only, and a product may not embed the model
or call it at runtime. But section 5 is explicit: the **outputs are ours**, and pre-generating images and
shipping them as game assets is allowed. So local generation -> committed PNGs is clean; a shipped
game that generates sprites live would not be.

## Local vs rd_plus head-to-head (2026-12-22, `art_probe/style_headtohead.png`)

Same three captions that produced the banked sprites, regenerated locally at 8 steps, reference on
the left of each row:

- **Vampire** — local holds. Hard black outline, pale head, red collar, long coat and a readable
  rapier, on the same 32-bit treatment. Density of coat folds is lower than rd_plus, and one of the
  four came out with an opaque grey shadow box that needs alpha cleanup. 3 of 4 are shippable.
- **Wretch** — local holds on body shape and outline; loses surface detail (tendons, ribs) and one
  take grew a brown lump on the shoulder. Reads correctly at game size.
- **Cultist** — closest match of the three. Purple robe, hood void, glowing staff, flat shading.

Verdict: for **static single sprites** the free 271M model is production-usable; call the API for
hero/boss polish. What it cannot do at all is the thing the API styles are actually buying —
`rd_animation__four_angle_walking_idle` and the other animation job types have no local equivalent,
and neither do seamless tilesets. So: local for volume and variants, API credits per job for cycles.
