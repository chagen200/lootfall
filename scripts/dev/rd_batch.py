#!/usr/bin/env python3
"""Batch-generate Retro Diffusion assets through the Hermes MCP OAuth identity.

    python scripts/dev/rd_batch.py <spec.json> <out_dir> [--slots 2]

spec.json = [{"key": "scrap_blade", "prompt": "...", "style": "rd_plus__topdown_item",
              "w": 64, "h": 64, "n": 2, "remove_bg": true}, ...]

Runs up to --slots (default 2 — the Starter plan's API job limit) async jobs at once,
polls get_inference_job, then pulls the finished images with get_inference_result into
<out_dir>/<key>_NN.png. Prints one line per finished key. Job ids go to
<out_dir>/batch_manifest.json so a re-run can resume without re-billing.
"""
import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rd_mcp  # noqa: E402


def main():
    spec_path, out_dir = sys.argv[1], sys.argv[2]
    slots = 2
    if "--slots" in sys.argv:
        slots = int(sys.argv[sys.argv.index("--slots") + 1])
    spec = json.load(open(spec_path))
    os.makedirs(out_dir, exist_ok=True)
    mpath = os.path.join(out_dir, "batch_manifest.json")
    man = json.load(open(mpath)) if os.path.exists(mpath) else {}
    client = rd_mcp.Mcp()
    client.init()

    todo = [s for s in spec if s["key"] not in man]
    running = {}  # task_id -> spec entry
    while todo or running:
        while todo and len(running) < slots:
            s = todo.pop(0)
            args = {"prompt": s["prompt"], "prompt_style": s["style"],
                    "width": s.get("w", 64), "height": s.get("h", 64),
                    "num_images": s.get("n", 2), "remove_bg": s.get("remove_bg", True)}
            res = rd_mcp.text_of(client.call("start_inference_job", args))
            tid = res.get("task_id") if isinstance(res, dict) else None
            if not tid:
                print("SUBMIT FAILED", s["key"], str(res)[:200], flush=True)
                continue
            running[tid] = s
            print("submitted", s["key"], tid, flush=True)
        time.sleep(4)
        for tid in list(running):
            st = rd_mcp.text_of(client.call("get_inference_job", {"task_id": tid}))
            status = st.get("status") if isinstance(st, dict) else None
            if status == "succeeded":
                s = running.pop(tid)
                rd_mcp.pull(client, tid, out_dir, s["key"])
                man[s["key"]] = {"task_id": tid, "prompt": s["prompt"], "style": s["style"],
                                 "w": s.get("w", 64), "h": s.get("h", 64), "n": s.get("n", 2)}
                json.dump(man, open(mpath, "w"), indent=1)
                print("done", s["key"], flush=True)
            elif status == "failed":
                s = running.pop(tid)
                print("FAILED", s["key"], str(st)[:300], flush=True)
    print("batch complete:", len(man), "keys", flush=True)


if __name__ == "__main__":
    main()
