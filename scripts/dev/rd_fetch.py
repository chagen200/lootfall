#!/usr/bin/env python3
"""Fetch Retro Diffusion job outputs to disk without round-tripping URLs through chat.

Usage:
    python tools/rd_fetch.py <request_id> <out_dir> [--prefix p]
    python tools/rd_fetch.py <request_id> --json        # dump raw record only

Auth: reads the Hermes MCP OAuth token at
    ~/AppData/Local/hermes/mcp-tokens/retrodiffusion.json
and calls the public API (GET https://api.retrodiffusion.ai/v2/inferences/<id>).
Falls back to RD_API_KEY env / ~/.hermes/credentials/retrodiffusion.env (rdpk-...).
"""
import json
import os
import sys
import urllib.request

API = "https://api.retrodiffusion.ai/v2"


def _headers():
    """REST API wants X-RD-Token: rdpk-... (the OAuth MCP token does NOT work on REST)."""
    k = os.environ.get("RD_API_KEY", "")
    envp = os.path.expanduser("~/.hermes/credentials/retrodiffusion.env")
    if not k and os.path.exists(envp):
        for line in open(envp):
            if line.startswith("RD_API_KEY="):
                k = line.split("=", 1)[1].strip()
    if k:
        return {"X-RD-Token": k}
    p = os.path.expanduser("~/AppData/Local/hermes/mcp-tokens/retrodiffusion.json")
    if os.path.exists(p):
        d = json.load(open(p))
        if d.get("access_token"):
            return {"Authorization": "Bearer " + d["access_token"]}
    raise SystemExit("no Retro Diffusion credential found")


def fetch(request_id: str) -> dict:
    """There is no per-task GET on the REST API; scan GET /inferences/tasks for the id."""
    req = urllib.request.Request(f"{API}/inferences/tasks?limit=100", headers=_headers())
    with urllib.request.urlopen(req, timeout=60) as r:
        page = json.load(r)
    for t in page.get("tasks", []):
        if t.get("task_id") == request_id:
            out = dict(t)
            res = t.get("result") or {}
            out.update({k: res.get(k) for k in ("output_urls", "model", "credit_cost", "request_id") if res.get(k) is not None})
            out["_result"] = res
            return out
    raise SystemExit(f"task {request_id} not in the last 100 tasks")


def main():
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    rid = sys.argv[1]
    rec = fetch(rid)
    if "--json" in sys.argv:
        print(json.dumps(rec, indent=1)[:4000])
        return
    out = sys.argv[2]
    prefix = "img"
    if "--prefix" in sys.argv:
        prefix = sys.argv[sys.argv.index("--prefix") + 1]
    import base64
    res = rec.get("_result") or {}
    urls = rec.get("output_urls") or res.get("output_urls") or []
    b64s = [] if urls else (res.get("base64_images") or [])
    if not urls and not b64s:
        raise SystemExit(f"no outputs in record keys={list(res) or list(rec)}")
    os.makedirs(out, exist_ok=True)
    saved = []
    for i in range(len(urls) or len(b64s)):
        dst = os.path.join(out, f"{prefix}_{i:02d}.png")
        if urls:
            with urllib.request.urlopen(urls[i], timeout=120) as r, open(dst, "wb") as f:
                f.write(r.read())
        else:
            with open(dst, "wb") as f:
                f.write(base64.b64decode(b64s[i]))
        saved.append(dst)
    meta = {"request_id": rid, "count": len(saved),
            "model": rec.get("model"), "credit_cost": rec.get("credit_cost"),
            "files": [os.path.basename(s) for s in saved]}
    mpath = os.path.join(out, f"{prefix}_meta.json")
    if os.path.exists(mpath):
        try:
            old = json.load(open(mpath))
            old["batches"] = old.get("batches", []) + [meta]
            meta = old
        except Exception:
            pass
    else:
        meta["batches"] = [meta]
    json.dump(meta, open(mpath, "w"), indent=1)
    print(f"saved {len(saved)} -> {out} ({prefix})")


if __name__ == "__main__":
    main()
