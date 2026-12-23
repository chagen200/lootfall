#!/usr/bin/env python3
"""Tiny stdlib MCP-over-HTTP client for the Retro Diffusion MCP server.

Why: jobs started through the MCP tools belong to the OAuth identity, which is NOT
visible in the REST API's task list when you authenticate with the rdpk- key.
This client talks JSON-RPC straight to https://mcp.retrodiffusion.ai/mcp with the
Hermes OAuth token (~/AppData/Local/hermes/mcp-tokens/retrodiffusion.json), so
results can be fetched and written to disk without URLs round-tripping through chat.

Usage:
    python tools/rd_mcp.py call <tool_name> '<json args>'      # print result (trimmed)
    python tools/rd_mcp.py pull <request_id> <out_dir> [prefix] # save get_inference_result images
    python tools/rd_mcp.py tools                               # list tool names
"""
import base64
import json
import os
import sys
import urllib.request

URL = "https://mcp.retrodiffusion.ai/mcp"


def _oauth():
    p = os.path.expanduser("~/AppData/Local/hermes/mcp-tokens/retrodiffusion.json")
    d = json.load(open(p))
    return d["access_token"]


class Mcp:
    def __init__(self):
        self.token = _oauth()
        self.session = None
        self.n = 0

    def _post(self, body, extra=None, want_headers=False):
        h = {"Content-Type": "application/json", "Accept": "application/json, text/event-stream",
             "Authorization": "Bearer " + self.token}
        if self.session:
            h["Mcp-Session-Id"] = self.session
        if extra:
            h.update(extra)
        req = urllib.request.Request(URL, data=json.dumps(body).encode(), headers=h, method="POST")
        with urllib.request.urlopen(req, timeout=300) as r:
            raw = r.read().decode("utf-8", "replace")
            if r.headers.get("Mcp-Session-Id"):
                self.session = r.headers.get("Mcp-Session-Id")
            if want_headers:
                return raw, dict(r.headers)
            return raw

    @staticmethod
    def _parse(raw):
        raw = raw.strip()
        if not raw:
            return None
        if raw.startswith("event:") or raw.startswith("data:"):
            for line in raw.splitlines():
                if line.startswith("data:"):
                    return json.loads(line[5:].strip())
            return None
        return json.loads(raw)

    def init(self):
        raw, _ = self._post({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {
            "protocolVersion": "2025-06-18", "capabilities": {},
            "clientInfo": {"name": "lootfall-rd", "version": "1.0"}}}, want_headers=True)
        self._post({"jsonrpc": "2.0", "method": "notifications/initialized"})
        return self._parse(raw)

    def call(self, name, args=None):
        self.n += 1
        raw = self._post({"jsonrpc": "2.0", "id": self.n, "method": "tools/call",
                          "params": {"name": name, "arguments": args or {}}})
        d = self._parse(raw)
        if d is None:
            raise SystemExit("empty MCP response")
        if "error" in d:
            raise SystemExit(f"MCP error: {d['error']}")
        return d.get("result", {})

    def list_tools(self):
        self.n += 1
        raw = self._post({"jsonrpc": "2.0", "id": self.n, "method": "tools/list"})
        return self._parse(raw).get("result", {}).get("tools", [])


def text_of(result):
    """MCP tools return content:[{type:text,text:'<json string>'}]. Flatten to a dict."""
    for c in result.get("content", []):
        if c.get("type") == "text":
            try:
                return json.loads(c["text"])
            except Exception:
                return {"text": c["text"]}
    return result


def pull(client, request_id, out_dir, prefix="img"):
    data = text_of(client.call("get_inference_result", {"request_id": request_id}))
    urls = []
    b64s = []
    def walk(o):
        if isinstance(o, dict):
            if isinstance(o.get("output_urls"), list):
                urls.extend(o["output_urls"])
            if isinstance(o.get("base64_images"), list):
                b64s.extend(o["base64_images"])
            for v in o.values():
                walk(v)
        elif isinstance(o, list):
            for v in o:
                walk(v)
    walk(data)
    os.makedirs(out_dir, exist_ok=True)
    files = []
    if urls:
        for i, u in enumerate(urls):
            dst = os.path.join(out_dir, f"{prefix}_{i:02d}.png")
            with urllib.request.urlopen(u, timeout=120) as r, open(dst, "wb") as f:
                f.write(r.read())
            files.append(dst)
    elif b64s:
        for i, s in enumerate(b64s):
            dst = os.path.join(out_dir, f"{prefix}_{i:02d}.png")
            with open(dst, "wb") as f:
                f.write(base64.b64decode(s))
            files.append(dst)
    if not files:
        raise SystemExit(f"no images in get_inference_result: keys={list(data) if isinstance(data, dict) else type(data)}")
    meta = {"request_id": request_id, "prefix": prefix, "count": len(files),
            "files": [os.path.basename(x) for x in files]}
    json.dump(meta, open(os.path.join(out_dir, f"{prefix}_meta.json"), "w"), indent=1)
    print(f"saved {len(files)} -> {out_dir} ({prefix})")


def main():
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    c = Mcp()
    c.init()
    cmd = sys.argv[1]
    if cmd == "tools":
        for t in c.list_tools():
            print(t["name"])
    elif cmd == "call":
        args = json.loads(sys.argv[3]) if len(sys.argv) > 3 else {}
        res = text_of(c.call(sys.argv[2], args))
        s = json.dumps(res)
        print(s[:3000] + ("...[trimmed]" if len(s) > 3000 else ""))
    elif cmd == "pull":
        prefix = sys.argv[4] if len(sys.argv) > 4 else "img"
        pull(c, sys.argv[2], sys.argv[3], prefix)
    elif cmd == "wait":
        import time
        tid, out_dir = sys.argv[2], sys.argv[3]
        prefix = sys.argv[4] if len(sys.argv) > 4 else "img"
        for _ in range(120):
            st = text_of(c.call("get_inference_job", {"task_id": tid}))
            s = st.get("status") if isinstance(st, dict) else None
            if s == "succeeded":
                print("succeeded", tid)
                pull(c, tid, out_dir, prefix)
                break
            if s == "failed":
                raise SystemExit(f"job failed: {json.dumps(st)[:400]}")
            time.sleep(3)
        else:
            raise SystemExit("timeout waiting for job")
    else:
        raise SystemExit(f"unknown command {cmd}")


if __name__ == "__main__":
    main()
