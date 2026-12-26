#!/usr/bin/env python3
"""LOOTFALL - showcase shot driver.

Re-renders gallery/shots/*.png straight from the real game binary, one headless
run per card, using the same --shot harness the dev loop uses. Keeps the
showcase honest: every image in the gallery is the build that shipped it.

Usage:
    py -3 scripts/dev/shots.py               # render cards the table knows
    py -3 scripts/dev/shots.py 01_human 21_elites
    py -3 scripts/dev/shots.py --list
"""
from __future__ import annotations

import os
import pathlib
import subprocess
import sys
import threading

ROOT = pathlib.Path(__file__).resolve().parents[2]
SHOTS = ROOT / "gallery" / "shots"
GODOT = ROOT / "tools" / "Godot_v4.8-stable_win64_console.exe"

# stem -> extra CLI args (id is derived from the stem)
SHOT_ARGS = {
    "01_human": "--pick=human,warden --floor=1",
    "02_vampire": "--pick=vampire,warden --floor=1",
    "03_automaton": "--pick=automaton,warden --floor=1",
    "04_fungal": "--pick=fungal,warden --floor=1",
    "05_goblin": "--pick=goblin,warden --floor=1",
    "06_catfolk": "--pick=catfolk,warden --floor=1",
    "31_incubus": "--pick=incubus,warden --floor=1",
    "32_mimic": "--pick=mimic,warden --floor=1",
    "33_crew": "--pick=human,warden --floor=1 --demo=crew",
    "40_arms": "--pick=human,warden --floor=1 --demo=arms",
    "34_house_interior": "--pick=human,warden --floor=1 --house-shot",
    "35_floor_zero": "--pick=human,wretch --surface-shot",
    "07_warden": "--pick=human,warden --floor=2",
    "08_gunner": "--pick=human,gunner --floor=2",
    "09_hexer": "--pick=human,hexer --floor=2",
    "10_ravager": "--pick=human,ravager --floor=2",
    "11_bestiary": "--pick=human,skitter --floor=2 --demo=mobs",
    "12_combat": "--pick=human,warden --floor=2 --demo=combat",
    "13_crossroads": "--pick=human,warden --floor=3 --demo=gate",
    "14_shop": "--pick=human,wretch --floor=1 --shop",
    "15_bounties": "--pick=human,wretch --bounties",
    "16_vault": "--vault",
    "17_muster": "--pick=human,wretch --muster",
    "18_ticker": "--pick=human,warden --ticker",
    "19_party": "--pick=human,wretch --floor=2 --party-demo",
    "20_death": "--pick=human,wretch --floor=4 --autopsy=death",
    "21_elites": "--pick=human,wretch --floor=3 --demo=elites",
    "22_boss": "--pick=human,wretch --floor=4 --demo=charge",
    "23_shop_rich": "--pick=human,wretch --floor=6 --shop --gold=2400",
    "24_firstrun": "--pick=human,warden --floor=1 --demo=firstrun",
    "25_quickstart": "--muster",
    "26_bestiary_full": "--pick=human,warden --floor=4 --demo=bestiary",
    "27_skins": "--pick=human,warden --floor=4 --demo=skins",
    "43_wave3": "--pick=human,warden --floor=4 --demo=wave3",
    "28_contract": "--pick=human,wretch --floor=4 --demo=contract",
    "29_switchboard": "--pick=human,wretch --floor=2 --demo=switchboard",
    "35_jungle": "--pick=human,warden --floor=3",
    "36_desert": "--pick=human,warden --floor=4",
    "39_asylum": "--pick=human,warden --floor=5",
    "40_foundry": "--pick=human,warden --floor=6",
    "47_unlockables": "--pick=vampire,warden --floor=1 --demo=unlockables",
    "30_doors": "--title",
}


def render(stem: str, timeout: int = 60) -> bool:
    out = SHOTS / f"{stem}.png"
    args = [str(GODOT), "--path", str(ROOT), "--", f"--shot={out}", *SHOT_ARGS[stem].split()]
    # Godot 4.8 windowed runs can hang in audio-device teardown AFTER the PNG is
    # saved and SHOT is printed - the capture is done, the process just never
    # exits. Kill it on timeout and judge by the file, not the exit (it eats 3
    # minutes per card otherwise).
    before = out.stat().st_mtime if out.exists() else 0.0
    # Screens play a short slide/fade on open (UIAnim). A shot grabbed on the
    # first frames would catch them mid-fade, so capture passes opt out.
    env = dict(os.environ, LF_NO_UIANIM="1")
    proc = subprocess.Popen(args, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            text=True, errors="replace", bufsize=1, env=env)
    lines: list[str] = []
    hit = threading.Event()

    def _pump() -> None:
        for ln in proc.stdout:  # type: ignore[union-attr]
            lines.append(ln)
            if "SHOT " in ln:
                hit.set()  # saved - the exit hang no longer matters
    th = threading.Thread(target=_pump, daemon=True)
    th.start()
    hit.wait(timeout)
    try:
        proc.wait(timeout=4)
    except subprocess.TimeoutExpired:
        proc.kill()
        proc.wait(timeout=10)
    log = "".join(lines)
    fresh = out.exists() and out.stat().st_mtime > before
    ok = fresh and "SHOT" in log
    print(("  ok  " if ok else " FAIL ") + stem + ("" if ok else f"  {log[-300:]}"))
    return ok


def main(argv: list[str]) -> int:
    if "--list" in argv:
        for k in SHOT_ARGS:
            print(k)
        return 0
    SHOTS.mkdir(parents=True, exist_ok=True)
    todo = [a for a in argv if not a.startswith("-")] or list(SHOT_ARGS)
    bad = [s for s in todo if s not in SHOT_ARGS]
    if bad:
        print("unknown shot id(s): " + ", ".join(bad))
        return 2
    fails = [s for s in todo if not render(s)]
    print(f"\n{len(todo) - len(fails)}/{len(todo)} shots rendered")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
