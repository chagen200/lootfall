#!/usr/bin/env python3
"""LOOTFALL - showcase gallery generator.

Scans gallery/shots/*.png and writes a self-contained gallery/index.html.
Captions live here so a shot can never ship without words.

Usage:  py -3 scripts/dev/gallery_gen.py
"""
from __future__ import annotations

import html
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
SHOTS = ROOT / "gallery" / "shots"
OUT = ROOT / "gallery" / "index.html"

# file stem -> (title, tag, blurb). Order here is display order.
CARDS = [
    ("30_doors", "The doors open", "systems",
     "Every run starts above ground: the sword-and-coin mark breathing over a torchlit gate, code-drawn embers rising, one instruction. Press any key and the curtain drops to the muster."),
    ("05_lobby_locked", "The pick shuts behind you", "systems",
     "Race and trade are the character, not the menu. Once a body has gone down the other eight races and eight trades dim under a LOCKED wash - the vault rank, the level and the contracts stay banked, and NEW BODY [N] is the one door to a different crawler."),
    ("38_polish", "Intake, the HUD overhauled", "systems",
     "Nine races down one column, nine trades down the other, and a stat line that tells you exactly what you're walking into. Pick the body, pick the trade, press GO IN - the lift does the rest."),
    ("45_hints_on", "The keys, in one line", "systems",
     "A small card in the corner counts your potions and, under it, spells out every verb in small type: shop, safehouse, descend, extract, forge, pact, party, options, keys, sound. New players get it for their first two dives, so nobody opens a manual to find the stair down."),
    ("47_unlockables", "Earned, never bought", "systems",
     "Four more looks for the dive, and every one of them is unlockable: the Toy Soldier for reaching the eighth floor, the Plague Doctor for scooping two hundred fifty drops, the Jester for opening ten floor shops, and the Fallen for dying fifty times. Each kit comes in both forms. Nothing here is for sale - the dungeon hands them over when you have earned them, and never before."),
    ("46_hints_off", "Then it steps aside", "systems",
     "After the second dive the line goes quiet on its own and the card shrinks back to the potion count. F2 calls the keys back mid-dive, and the options sheet keeps whichever way you left it."),
    ("35_jungle", "The growth", "floors",
     "Floors are not one dungeon recoloured. Six places rotate: an overgrown ruin where the stone lost to roots, a drowned city laid out in blocks, and open sand walled by cliffs. Same rules, different ground to fight on."),
    ("36_desert", "The dry", "floors",
     "Sand over the old works, with wind-cut cliff massifs instead of corridors. Big floors are the point - a way down is something you hunt for, not something the map hands you."),
    ("39_asylum", "The ward", "floors",
     "Floor five is the asylum: wheelchairs left mid-turn, basins still brimming, dust hanging in the green light. Every floor brings its own furniture, its own weather and its own sound."),
    ("40_foundry", "The floor that never cooled", "floors",
     "Floor six is the foundry - anvils on the walk, ingots stacked where the smelter dropped them, embers climbing through the dark."),
    ("01_human", "Floor 1, minute one", "systems",
     "Objective banner, threat radar bottom-right, carried gold, abilities on the left. Nobody has to read a manual."),
    ("37_pack", "Boxes and draughts", "systems",
     "The Gatekeeper leaves a box, and the box is not a slot: it counts itself on its own gold line and waits for a strongbox, because gear never opens mid-fight. The green row above it is the pack - four keys, one draught each, each line its own colour so the readout never lies about what you are carrying."),
    ("42_firstrun", "The first dive", "systems",
     "MOVE, CLEAR 5, DECIDE. The whole loop in three lines of onboarding over your first swarm: swing at whatever crawls, then decide whether to bank it or go one floor deeper. That choice is the game."),
    ("21_elites", "Elites inbound", "combat",
     "Four elite tints ring the player while a summon winds up. Trash is easy on purpose - this is where it gets real."),
    ("22_boss", "Floor 4: the Iron Widow", "combat",
     "IRON WIDOW on the bar and STAND STILL, WIDOWMAKER. on screen. Bosses are the only thing down here that hits back properly."),
    ("12_combat", "Numbers do the talking", "combat",
     "Damage numbers, hit flash, kill pop. Combat reads at a glance so the decision is position, not parsing a tooltip."),
    ("40_arms", "Iron in hand", "combat",
     "Every trade's weapon is drawn in the hero's grip - blade, rounds and arcana rest in hand and swing with the strike. Body and iron are drawn to the same hand, so the doll reads armed the moment the floor drops."),
    ("11_bestiary", "Six species, six silhouettes", "combat",
     "Wretch, skitter, brute and the three deeper species each get their own 4x4 sheet and palette, so a pack reads at a glance. The gold chevron is the aggro tell - it only shows once a mob locks on."),
    ("26_bestiary_full", "The pack, lit", "combat",
     "Floor four, mixed pack, gold chevrons up - every species locked on at once with numbers flying and the radar lighting red. This is the roster when it stops posing and starts hunting you."),
    ("27_skins", "Twelve faces, six stat lines", "combat",
     "Husk, hound, sporeling, wisp, golem, mimic - each rides an existing tier's numbers, so depth gets weirder without a single balance change."),
    ("43_wave3", "Wave three: eight new faces", "combat",
     "Thrall, skeleton, spider, imp, troll, sludge, acolyte, hag - eight all-new 4x4 sheets, each riding an existing tier's numbers like the skins before them. Eight new faces, no balance change; the wave-two line (ghoul, revenant, bat, rat, ogre) is now the last one still drawn as silhouettes. The roster stands at {species} faces."),
    ("13_crossroads", "The crossroads", "economy",
     "Standing on a way down: E banks the 120g you are carrying, Q drops to floor 4 for deeper loot. One bar, one gamble."),
    ("41_descent", "The way down opens", "economy",
     "Every floor is a 20-minute clock and the last 5:00 is the gamble: the stairs unlock, a bell rings the descent, and the collapse at zero takes anything still down there. Bank it or go deeper - the dying is permanent."),
    ("14_shop", "The black market, first floor", "economy",
     "Six rolled items on drawn cards, each with its sprite and price. CARRIED 0g. Everything on the shelf is a reason to go one floor deeper."),
    ("23_shop_rich", "The black market, flush", "economy",
     "Same shelf at depth with gold in pocket. Spend it here and extraction risk resets the math."),
    ("16_vault", "The vault", "economy",
     "Permanent ranks bought with banked credit: vitality, edge, greed. The only progress a death cannot take."),
    ("15_bounties", "The bounty board", "economy",
     "Repeatable contracts that pay XP and gold into the track you were already walking - and not all of them want blood. Courier runs, forage orders and quiet extractions sit on the same board as cull orders."),
    ("28_contract", "Work that is not killing", "economy",
     "Two sealed parcels to haul to a stair pad, three relic caches to forage out of the halls. Carry, sneak, dodge the pack and climb out clean: a no-kill run banks coin and pays its own contract."),
    ("20_death", "Run over: the receipt", "economy",
     "Floor reached, kills, elites, gold lost and gold banked. Every number on this screen is the cost of the gamble."),
    ("17_muster", "The muster", "systems",
     "Four seats, host or join, pick your body, your form and your trade before the lift goes down. You drop alone by default - raise TEAM to fill a squad of up to four, and the host can seat a full 64-crawler floor. Any seat a friend has not claimed is held by an AI crewmate who steps aside the moment a real crawler joins; NPC FILL pads the floor with rivals."),
    ("33_crew", "The crew", "systems",
     "Solo, but never alone - three named crawlers fill the empty seats: they follow, they cover you, they keep their word. Flatten one with your own hand and it remembers your name."),
    ("34_house_interior", "The safehouse", "systems",
     "Home between descents: the hearth burns, the bunk waits, the strongbox keeps the haul, and three veterans keep their own counsel by the forge. Walk up to any station for its panel - the floor outside only gets meaner from here."),
    ("35_floor_zero", "Floor Zero", "systems",
     "The surface - the town every run leaves from. Train at the yard, spend at the market, claim the house, buy a perk at the shrine, then take the stairs down. Nobody starts the crawl cold."),
    ("19_party", "Co-op, four seats", "systems",
     "Two AI crewmates ghosted in beside the player - a filled team, which is opt-in: a crawler drops alone until TEAM is raised, and every seat a friend leaves open is held by an AI crewmate until they join. Those same seats scale: fireteams, squads of eight, lone wolves or a mixed drop seating up to 64 crawlers, host-seated at the lift."),
    ("29_switchboard", "The switchboard", "systems",
     "The host's rule desk, mid-floor [G]. Drop mode, eight event presets and eight mechanic knobs - Blood Moon is applied, so the board reads gold and every crawler down here feels the flip the instant it lands. Campaign mode seats a four-chair co-op crawl; every knob lands mid-floor, no lobby required."),
    ("18_ticker", "The ticker", "systems",
     "{achievements} achievements paying AP, with live progress bars. Depth pays out."),
    ("02_vampire", "Vampire", "races",
     "Blood Pact - every kill feeds you. Fragile flesh, endless hunger."),
    ("03_automaton", "Automaton", "races",
     "Riveted Plate - 15% less damage taken, but the servos are slow."),
    ("04_fungal", "Fungal", "races",
     "Spore Burst - everything you kill pops, scorching whatever stands nearby."),
    ("05_goblin", "Goblin", "races",
     "Scavenger - everything in your pockets is worth half again as much."),
    ("06_catfolk", "Catfolk", "races",
     "Nine Lives - one free death per run, back on your feet at 45% HP. Quick paws."),
    ("31_incubus", "Incubus", "races",
     "Feeder demon - Drain Life saps a target and feeds you, and Deep Drain banks +2 HP per kill. Walk as incubus or succubus: the form is cosmetic, the hunger is not."),
    ("32_mimic", "Mimic", "races",
     "Chest in the dark - kill something and wear its shape, striking exactly how it strikes. When the form digests, the maw opens: GNAW, one colossal bite to finish."),
    ("07_warden", "Warden", "classes",
     "Sword and shield-wall. Heavy steel, heavy swing."),
    ("08_gunner", "Gunner", "classes",
     "Rounds downrange. Keep them at arm's length and they never touch you."),
    ("09_hexer", "Hexer", "classes",
     "Magic answers louder than steel. You are not built to take hits."),
    ("10_ravager", "Ravager", "classes",
     "All offense, no apologies. Fast, vicious, and made of paper."),
]

TAGS = [("all", "Everything"), ("combat", "Combat"), ("economy", "Risk and reward"), ("systems", "Systems"), ("races", "Races"), ("classes", "Classes")]


def game_stats() -> dict:
    """Pull the live numbers straight out of the GDScript source so the page
    can never quote a stat older than the code. Falls back to the last
    verified counts if a regex stops matching."""
    fallback = {"races": 9, "classes": 9, "floors": 18, "species": 25,
                "presets": 8, "achievements": 48, "sfx": 61, "music": 11, "fx": 12}

    def keys(path: str, const: str, exclude_prefix: str = "") -> int:
        """Count top-level `"key":` entries of a GDScript dict, ignoring
        anything nested inside values (brace-depth scan, string-aware). Keys
        beginning with `exclude_prefix` are skipped -- used to collapse the
        mimic's cosmetic disguises back to one face."""
        src = (ROOT / path).read_text(encoding="utf-8")
        m = re.search(rf"const {const} := \{{", src)
        if not m:
            return 0
        depth, count, i, n = 1, 0, m.end(), len(src)
        while i < n and depth > 0:
            c = src[i]
            if c == '"':
                j = i + 1
                while j < n:
                    if src[j] == '\\':
                        j += 2
                        continue
                    if src[j] == '"':
                        break
                    j += 1
                name = src[i + 1:j]
                k = j + 1
                while k < n and src[k] in " \t":
                    k += 1
                if depth == 1 and k < n and src[k] == ":" and not name.startswith(exclude_prefix):
                    count += 1
                i = j + 1
                continue
            if c == "{":
                depth += 1
            elif c == "}":
                depth -= 1
            i += 1
        return count

    st = {
        "races": keys("scripts/Defs.gd", "RACE_ORDER"),
        "classes": keys("scripts/Defs.gd", "CLASS_ORDER"),
        # mimic_gold/iron/cursed are disguises of the one mimic face, not new species
        "species": keys("scripts/Enemy.gd", "MOB_SCALE", exclude_prefix="mimic_"),
        "presets": keys("scripts/Rules.gd", "EVENT_ORDER"),
        "achievements": keys("scripts/Achievements.gd", "DEFS"),
    }
    # audio + vfx: count what actually ships in the tree, never a stale number
    def _audio(sub: str) -> int:
        d = ROOT / "assets" / "audio" / sub
        return len([f for f in d.iterdir() if f.suffix in (".wav", ".ogg")]) if d.exists() else 0
    fx_d = ROOT / "assets" / "sprites" / "fx"
    st["sfx"] = _audio("sfx")
    st["music"] = _audio("music")
    st["fx"] = len(list(fx_d.glob("*.png"))) if fx_d.exists() else 0
    fm = (ROOT / "scripts" / "FloorManager.gd").read_text(encoding="utf-8")
    m = re.search(r"PRESTIGE_MAX\s*:=\s*(\d+)", fm)
    if m:
        st["floors"] = int(m.group(1))
    return {k: (st.get(k) or fallback[k]) for k in fallback}


def card_html(stem: str, title: str, tag: str, blurb: str, idx: int, wide: bool) -> str:
    src = f"shots/{stem}.png"
    return f"""      <article class="card{ ' wide' if wide else '' }" data-tag="{tag}">
        <a class="shot" href="{src}" data-full="{src}" data-title="{html.escape(title)}" data-blurb="{html.escape(blurb)}">
          <img src="{src}" alt="{html.escape(title)}" loading="lazy">
          <span class="idx">{idx:02d}</span>
          <span class="zoom">expand</span>
        </a>
        <div class="meta">
          <span class="tag {tag}">{html.escape(dict(TAGS).get(tag, tag))}</span>
          <h2>{html.escape(title)}</h2>
          <p>{html.escape(blurb)}</p>
        </div>
      </article>"""


CSS = """
:root{--bg:#07070a;--ink:#f3efe9;--dim:#948d99;--line:#1d1b24;--red:#e2483d;--amber:#f0a13c;--teal:#4fd8c4;--mono:ui-monospace,"JetBrains Mono",Consolas,monospace}
*{box-sizing:border-box}
html,body{margin:0;background:var(--bg);color:var(--ink);font-family:-apple-system,Segoe UI,Roboto,Helvetica,Arial,sans-serif}
body{background-image:linear-gradient(rgba(255,255,255,.022) 1px,transparent 1px),linear-gradient(90deg,rgba(255,255,255,.022) 1px,transparent 1px);background-size:44px 44px}
body:before{content:"";position:fixed;inset:0;pointer-events:none;background:radial-gradient(ellipse at 50% -10%,rgba(226,72,61,.18),transparent 55%),radial-gradient(ellipse at 50% 120%,rgba(79,216,196,.07),transparent 60%)}
.wrap{max-width:1180px;margin:0 auto;padding:56px 28px 90px;position:relative}
header{border-bottom:1px solid var(--line);padding-bottom:26px;margin-bottom:34px}
.kicker{font:600 12px/1 var(--mono);letter-spacing:.34em;color:var(--red);text-transform:uppercase}
h1{font:900 clamp(44px,9vw,104px)/.86 var(--mono);letter-spacing:-.03em;margin:16px 0 10px;text-shadow:0 0 44px rgba(226,72,61,.35)}
h1 span{color:var(--red)}
.tagline{color:var(--dim);max-width:62ch;font-size:17px;line-height:1.55;margin:0}
.stats{display:flex;flex-wrap:wrap;gap:10px;margin:26px 0 0}
.stat{border:1px solid var(--line);border-radius:3px;padding:9px 13px;font:600 12px/1 var(--mono);color:var(--dim);letter-spacing:.06em;background:#0b0b10}
.stat b{color:var(--ink);font-weight:800}
.stat.green b{color:var(--teal)}
.filters{display:flex;gap:8px;flex-wrap:wrap;margin:0 0 26px}
.chip{font:600 12px/1 var(--mono);letter-spacing:.1em;text-transform:uppercase;color:var(--dim);background:transparent;border:1px solid var(--line);border-radius:99px;padding:10px 16px;cursor:pointer;transition:.18s}
.chip:hover{color:var(--ink);border-color:#3a3547}
.chip.on{color:#0a0a0d;background:var(--amber);border-color:var(--amber)}
.grid{display:grid;grid-template-columns:repeat(2,1fr);gap:26px}
.card{border:1px solid var(--line);background:#0a0a0f;border-radius:5px;overflow:hidden;transition:.2s;scroll-margin-top:24px}
.card:hover{border-color:#3b3548;transform:translateY(-2px)}
.card.wide{grid-column:1/-1}
.card.wide .shot img{aspect-ratio:16/9}
.shot{position:relative;display:block;background:#050508}
.shot img{display:block;width:100%;aspect-ratio:16/9;object-fit:cover;filter:saturate(1.02)}
.idx{position:absolute;top:12px;left:12px;font:700 12px/1 var(--mono);color:var(--ink);background:rgba(7,7,10,.82);border:1px solid var(--line);padding:7px 9px;border-radius:3px}
.zoom{position:absolute;right:12px;bottom:12px;font:600 11px/1 var(--mono);letter-spacing:.14em;text-transform:uppercase;color:var(--ink);background:rgba(7,7,10,.82);border:1px solid var(--line);padding:8px 11px;border-radius:3px;opacity:0;transition:.18s}
.card:hover .zoom{opacity:1}
.meta{padding:18px 20px 22px}
.meta h2{margin:10px 0 8px;font-size:21px;letter-spacing:-.01em}
.meta p{margin:0;color:var(--dim);font-size:14.5px;line-height:1.6}
.tag{font:700 10px/1 var(--mono);letter-spacing:.18em;text-transform:uppercase;padding:6px 8px;border-radius:2px;border:1px solid}
.tag.combat{color:#ff8a7f;border-color:rgba(226,72,61,.45)}
.tag.economy{color:#ffc46b;border-color:rgba(240,161,60,.45)}
.tag.systems{color:#7ee6d6;border-color:rgba(79,216,196,.45)}
footer{margin-top:44px;border-top:1px solid var(--line);padding-top:22px;color:var(--dim);font:500 12.5px/1.7 var(--mono)}
footer b{color:var(--ink)}
#lightbox{position:fixed;inset:0;background:rgba(4,4,7,.96);display:none;place-items:center;z-index:40;padding:24px}
#lightbox.on{display:grid}
#lightbox img{max-width:96vw;max-height:82vh;border:1px solid #2a2634;box-shadow:0 30px 90px rgba(0,0,0,.8)}
#lightbox .cap{max-width:900px;margin:16px auto 0;text-align:center;color:var(--dim);font-size:14px}
#lightbox .cap b{display:block;color:var(--ink);font-size:17px;margin-bottom:6px}
#lightbox .x{position:fixed;top:18px;right:22px;font:700 13px/1 var(--mono);color:var(--ink);background:#12121a;border:1px solid #2a2634;padding:10px 13px;border-radius:3px;cursor:pointer}
@media(max-width:760px){.grid{grid-template-columns:1fr}.wrap{padding:34px 18px 70px}}
"""

JS = """
const chips=[...document.querySelectorAll('.chip')],cards=[...document.querySelectorAll('.card')];
chips.forEach(c=>c.addEventListener('click',()=>{chips.forEach(x=>x.classList.toggle('on',x===c));
const t=c.dataset.tag;cards.forEach(k=>k.style.display=(t==='all'||k.dataset.tag===t)?'':'none')}));
const lb=document.getElementById('lightbox'),im=lb.querySelector('img'),cap=lb.querySelector('.cap');
document.querySelectorAll('.shot').forEach(a=>a.addEventListener('click',e=>{e.preventDefault();
im.src=a.dataset.full;im.alt=a.dataset.title;cap.innerHTML='<b>'+a.dataset.title+'</b>'+a.dataset.blurb;
lb.classList.add('on')}));
function close(){lb.classList.remove('on');im.src=''}
lb.addEventListener('click',e=>{if(e.target===lb||e.target.classList.contains('x'))close()});
addEventListener('keydown',e=>{if(e.key==='Escape')close()});
"""


def main() -> int:
    missing = [s for s, *_ in CARDS if not (SHOTS / f"{s}.png").exists()]
    if missing:
        print("missing shots:", ", ".join(missing), file=sys.stderr)
        return 1
    st = game_stats()
    cards = "\n".join(
        card_html(stem, title, tag, blurb.format(**st), i + 1, wide=(i == 0))
        for i, (stem, title, tag, blurb) in enumerate(CARDS)
    )
    chips = "\n".join(
        f'      <button class="chip{" on" if t == "all" else ""}" data-tag="{t}">{html.escape(label)}</button>'
        for t, label in TAGS
    )
    page = f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>LOOTFALL - play in your browser</title>
<style>{CSS}</style>
</head>
<body>
<div class="wrap">
  <header>
    <div class="kicker">capture wall &middot; in development</div>
    <h1>LOOT<span>FALL</span></h1>
    <p style="margin:20px 0 4px"><a href="https://chagen200.github.io/lootfall-play/" target="_blank" rel="noopener" style="display:inline-block;padding:12px 28px;border:2px solid #e8c05a;border-radius:8px;color:#ffe08a;font-weight:800;letter-spacing:.14em;text-decoration:none;font-size:18px;background:rgba(232,192,90,.08)">PLAY IN BROWSER &rarr;</a></p>
    <p class="tagline">A cooperative arcade dungeon crawl — you drop alone or at the head of a team of friends and AI crewmates, and the drop also seats squads and lone crawlers on floors of up to sixty-four. Clear the floor, kill the Gatekeeper, then choose: bank what you carry, or go deeper where the loot multiplies and the dying is permanent. Every floor is a 20-minute clock — the way down opens in the last five minutes, and the collapse at zero takes anything still down there. Clearing floor 10 wins the run and opens the prestige dive: 18 floors total. The host can flip the whole night with one click: nine event presets, from classic to horde night to hunter games.</p>
    <div class="stats">
      <span class="stat"><b>{st['races']}</b> races</span>
      <span class="stat"><b>{st['classes']}</b> classes</span>
      <span class="stat"><b>{st['floors']}</b> floors, no filler</span>
      <span class="stat"><b>4</b>-seat campaign co-op</span>
      <span class="stat"><b>64</b>-crawler floors, four drop modes</span>
      <span class="stat green"><b>{st['species']}</b> enemy species</span>
      <span class="stat green"><b>{st['presets']}</b> live event presets</span>
      <span class="stat green"><b>{st['achievements']}</b> achievements</span>
      <span class="stat"><b>{st['sfx']}</b> sound drops &middot; <b>{st['music']}</b> music cues</span>
      <span class="stat"><b>{st['fx']}</b> animated VFX strips</span>
    </div>
  </header>
  <nav class="filters">
{chips}
  </nav>
  <section class="grid">
{cards}
  </section>
  <footer>
    Every frame captured in-engine at 1280&times;720 &mdash; no mockups, no compositing.<br>
    Godot 4.8 &middot; original sprite art, {st['fx']} sprite VFX strips, {st['sfx']} sound drops + {st['music']} music cues &middot; original IP, built from scratch.
  </footer>
</div>
<div id="lightbox"><span class="x">CLOSE &times;</span><img src="" alt=""><div class="cap"></div></div>
<script>{JS}</script>
</body>
</html>
"""
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(page, encoding="utf-8")
    print(f"wrote {OUT} ({len(page):,} bytes, {len(CARDS)} cards)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
