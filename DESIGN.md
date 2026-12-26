# LOOTFALL
*(name locked 2026-12-22 — Steam search clear; DCC-inspired roguelite crawl, ORIGINAL IP — no Dungeon Crawler Carl branding, ever, anywhere)*

**One-liner:** A comedic roguelite dungeon crawl. You and a personality-forward companion descend a 10-floor mega-dungeon against a per-floor clock. Every run you come back a little tougher; every floor the dungeon comes back a little bigger. Outlandish achievements are the real loot.

**Pitch in one breath:** Hades' itch-to-rerun, DCC's tone and timetable, achievements as currency instead of a checklist.

**Licensing reality (Chase keeps circling this — worth stating once, flat):** a finished, genuinely-fun game is the *only* thing that opens that door. DCC screen rights are locked with Universal/NBCU (2023), with a MacFarlane series and a Waititi movie in flight — so a licensing conversation is an **agent / business-channel** talk, never a cold DM to the author. The May-2026 "trademark infringement notices" thread is the cautionary tale: **never ship DCC branding**. Build the unbranded killer version first — if it pops, the pitch writes itself; if it doesn't, you still own a game.

---

## 1. Core loop (locked from Chase's spec)
- **10-floor descent.** Reaching Floor 10 = the campaign win.
- **Floor count is 10 — deliberately (Chase, 2026-12-21).** Ten is the campaign, full stop. Shipping **18 would be a straight rip-off** of the DCC number, so we don't. **Prestige floors** — an endless / NG+ ladder *past* Floor 10, deeper and harder, bragging-rights only — are a strong **post-launch** addition, framed as our own thing (banner content), never the marketing hook.
- **Per-floor timer: 20–30 min** (the "collapse clock"). Timer is the design engine — it forces decisions and makes every second a resource.
- **Floors grow with depth.** Floor 1 is a tutorial-sized taste; Floor 10 is a sprawl.
- **Outlandish achievements.** Named, snarky, collectible. NOT a side menu — a core system.
- **Meta-progression.** You start each descent a little tougher than the last, so Floor 10 becomes reachable through play, not luck.
- **The exit is earned.** Reaching the stairs isn't enough — a floor's descent stays **locked until you defeat the floor boss (the gatekeeper)** OR satisfy a **special condition** that pops an alternate way down (secret exit, quest chain, no-hit boss, speedrun gate). No boss kill, no stairs — unless you find the back door.
- **Extraction is a choice.** At a floor boundary you **bank your loot and bail** — spoils go to your permanent stash and strengthen future crawls, but you don't win — or you **descend**, risking it all toward Floor 10. *Keep-or-push is the tension spine.* Solo it's pure risk/reward; in multiplayer it's the drama of who extracts and who gambles.
- **Keepability rule (Chase, 2026-12-21):** loot **and gold** you carry are permanent **only once you extract**. Bank them and they're yours forever; die or time-out while still carrying them and they're gone (meta-progression survives — the backpack doesn't). This is what makes "keep stuff between runs" a *choice*, not a freebie.
- **Modes (Chase's pivot, 2026-12-21):** 4-player co-op crawl, large-lobby **Deathmatch** crawl, or **Team DM** crawl. **Floor 10 crowns exactly one winner or one winning team.** (See §11.)

## Intake — where race & class are chosen (Chase's call-out)
Yes — and here's the cleanest way to do it:
- **Intake is a pre-run lobby, not a numbered floor.** You keep 10 real crawl floors ("reach Floor 10" stays clean), and Intake is the ritual *before every descent*: pick **race + class**, spend meta-currency, grab a starting kit, then step onto Floor 1.
- Why a lobby and not Floor 1: character choice is the **build-variety engine** — you re-pick each descent, exactly like Hades' weapon pick. Locking it to a one-time Floor 1 kills replay identity.
- Presentation: Intake should feel like a grim-comedy **processing / briefing room** at the top of the dungeon. This is where the AAA-onboarding bar lives — make it *feel* great, not a menu.
- Alternative, if you want the ritual to literally read as the first stop: label it **Floor 1: Intake** (short, no clock), which pushes the fight-floors to 2–10. Either works. **Recommendation: the un-numbered lobby** — clean count, clean onboarding.

## 2. Session structure — the fix (Chase, read this one)
10 floors × ~25 min = a **4–5 hour gauntlet**. That is a *campaign*, not a "one more run" — and it's exactly the thing that bounces non-RPG players. So:

**A floor = a session. The descent = the campaign.**
- Each floor is a discrete, timed challenge you can enter, clear, and quit after.
- Between floors: a safe room + shop (spend, upgrade, save, exit).
- You save at floor boundaries. "Run" = one floor. "Descent to Floor 10" = the long game that meta-progression makes easier.

This keeps 20–30 min floor timers (correct pacing) WITHOUT a 5-hour commitment per sitting. It also makes Chase's "start a little tougher so you can reach floor 10" literally the meta-arc.

## 3. The collapse clock (design philosophy)
- **Soft pressure, not a guillotine.** Time is a *budget*.
  - Clearing rooms fast, killing streaks, completing quests, and certain achievements **add seconds**.
  - Wasting time (backtracking, dithering, tanking hits) drains it.
- Hitting zero: forced emergency-evac (lose floor loot, keep meta) — not instant death. Punishing, not rage-quitting.
- Ballpark: floor budget = 60–90s per room cleared + a 3–5 min banked cushion. Tune later.

## 4. Floor scaling (proposed curve)
- Room count: `rooms(N) ≈ 6 + round(1.4 * (N-1))` → F1 ≈ 6 rooms, F10 ≈ 19 rooms.
- New per floor: 1 theme biome, 1 gatekeeper/boss (**guards the descent**), 1–3 side quests, 2–4 new enemy types.
- **Descent gate:** the exit opens ONLY on boss defeat or a floor-specific special condition. Some floors hand you a harder alternate route for better rewards — risk the back door, or earn the front.
- Themes escalate in absurdity, not just HP bars.

## 5. Meta-progression (the "a little tougher" curve)
- Two currencies:
  - **Credits** — earned from kills/objectives/selling junk → permanent stat bumps.
  - **Achievement Points** — earned from the outlandish achievements → unlocks (races, classes, starting kits).
- A **power budget** grows ~8–10% per completed-floor milestone. Fresh player: realistic ceiling ~Floor 3–4. ~10–15 descents in: Floor 10 is in reach. Cap the ceiling so it stays a fight.
- Guiding rule: difficulty rides **new content**, not just bigger numbers.

**Economy & shops (Chase, 2026-12-21).** Gold is one currency with two storefronts:
- **In-floor merchants** — spend mid-run on gear, heals, repairs, a carry upgrade. Roguelite staple; the tension is *spend it now to survive* vs *carry it out to keep it*.
- **Lobby (between descents)** — permanent upgrades and unlocking new gear into the loot pool; Achievement Points buy races/classes/kits.
- Same gold, two purposes: the in-floor shop buys *this run*, the lobby buys *every future run*.

## 6. Content pillars (the "tons of")
- **Races (Chase, 2026-12-21):** start **7**, unlock to ~12. Weird and personality-forward — **Undead, Vampire, Cat-folk** set the vibe, not elf/dwarf/orc. Each = a passive + a starting ability, and race traits **change how systems behave**, not just numbers (Undead ignore bleed/poison but burn vs holy; Vampire lifesteals on kills yet takes damage in sanctified light; Cat-folk gets a one-per-run revive — nine lives — but is fragile; Incubus, added 2026-12-23, is the feeder demon — Drain Life feeds you, Deep Drain banks HP per kill — and the one race whose body reads differently by gender, incubus / succubus). **Customization "like no other":** cosmetic sliders (skin, palette, accessories) over mechanically-distinct races — the difference you *feel* is how it plays.
- **Classes:** start 3–4, unlock to ~10. Distinct verbs, not stat skins.
- **Shipped roster (2026-12-23):** 9 races (Mimic now live -- chest-in-the-dark build, GNAW maw race active, Prey's Gold: teeth-finished kills cough an extra loot roll), 8 prior races incl Undead — corpse-pain resist, richer coins, Dead Ringer spite-buff), 9 classes (Peddler / Chanter / Hexblade join Wretch, Warden, Gunner, Hexer, Ravager, Mimic), 25 mob faces. Wave 2 (ghoul, revenant, bat, rat, ogre) wear their tier's stats exactly and still render as procedural silhouettes; **wave 3 (thrall, skeleton, spider, imp, troll, sludge, acolyte, hag) now ship real generated sprite sheets** (local rd-flow-64, 64px cells x 4 facings) drawn over the same tier stats — mob-sheet pass 2026-12-24.
- **Spells / Abilities:** on **two axes — race signature + class signature** (Chase, 2026-12-21). Every ability is **ranked and levels through USE** (HHFWM inspiration): it evolves by doing, gains better passives/stats each rank (**1→5**), and the growth is legible — you *see* it get stronger. Data-driven (usage XP → tier upgrades), never a spreadsheet.
- **Quests:** per-floor objectives that also feed the timer and achievements.
- **Achievements:** outlandish, named, collectible. Some grant currency/meta, some are pure bragging. First ~40 written in plain English before a line of code.

## 7. "Hooks a non-RPG player" (the make-or-break bar)
- **Readable combat:** ~4 buttons, juicy feedback, zero proc-percentage spreadsheets.
- Runs short enough that a bad one costs 20 min, not an evening.
- The **comedy and the companion** carry the tone — tone is the product.
- First 20 minutes must feel AAA and be fun before any breadth.
- **Difficulty is a gradient by ROLE, not a dial (Chase, 2026-12-21).** **Base mobs are easy on purpose** — a relaxing, mow-them-down grind you clear on reflex alone, so the crawl feels good even when you're just farming. The *only* real threats are **elites, floor bosses, and other players.** Trash never suddenly spikes; danger has a face you can see coming. Easy to learn, sharp exactly where it counts.

## 8. Art & pipeline (all local)
- **2D top-down**, one unified look, sprites generated on-machine:
  - PixelLab CLI (sprites, tiles, UI, icons)
  - ComfyUI (portraits, splash, texture)
  - Local Qwen (race/class/spell/achievement text)
  - ElevenLabs (companion barks, optional)
- One seamless floor kit per biome; no mixed tilesets (per standing art rules).

## 9. OPEN FORKS (decide before deep build)
1. **Combat model + perspective — DECIDED (Chase, 2026-12-21): (A) Top-down action, arcade co-op.** Reference is **couch-co-op TMNT / X-Men arcade** — four players, explosive readable combat, drop-in energy — crossed with Hades' reflex punch. Rejected: (B) isometric tactical, (C) turn-based/card. **Loadout families: guns + swords + magic** (Chase's call) — three weapon families to mix, distinct verbs, not stat skins.
   - **Isometric re-check (Chase asked again, 2026-12-21) — stays top-down.** Chase's own references answer it: *Hades* and *TMNT: Splintered Fate* are **both top-down 3/4 arcade action** (Splintered Fate is co-op Hades with a TMNT skin). True isometric (Diablo / Grim Dawn) reads more 'loot-MMO', but it fights every goal here: reflex brawling, 4-player screen readability, and PvP aiming — a sword arc or gun line goes mushy when projected onto a fixed iso plane — and it roughly doubles art cost (iso-projected sprites + iso tiles). **Decision: arcade top-down is the model.** If the grind later wants the premium look, iso becomes an optional **camera-view skin over the same sim** — never a rebuild.
2. Engine: **Godot 4** (chosen — free, solo-fast, exports everywhere).
3. Mascot/companion identity. **Tone DECIDED (Chase, 2026-12-21): R-rated by default, with a content toggle** — a **"Clean / Family mode"** switch that mutes profanity and tones down gore so younger players can join the same build. Implementation rule: author *every* companion/narrator line as a **tagged pair** (R variant + clean variant) so the toggle is a data flag, never a rewrite. Companion identity itself still open.
4. **Netcode authority** (only matters once we go networked): server-authoritative vs peer-host. Recommend a host-authoritative model on Godot's built-in **ENet high-level multiplayer** for co-op; decide before any networked build starts.

## 10. Status
- [x] Combat fork decided — **top-down arcade action co-op; guns/swords/magic loadouts** (2026-12-21)
- [x] Godot project scaffolded (spine: timed floor loop + achievement system + meta save) — **Godot 4.8 staged, self-test green**
- [x] Isometric re-checked → stays **arcade top-down**, iso deferred to an optional view skin (2026-12-21)
- [x] Difficulty gradient locked (easy trash; elites/bosses/players are the only threats) + **The Pact** (temp co-op for bosses = bonus XP/loot) (2026-12-21)
- [x] **All ten floors playable** - Gatekeepers on every floor, ten attack patterns, extraction at each boundary (`575d1d1`)
- [x] Floor count pinned at **10**; 18 demoted to post-launch **prestige floors** (not a DCC copy) (2026-12-21)
- [x] Races locked: weird roster (Undead/Vampire/Cat-folk…), race+class signature abilities that rank up by use, cosmetic-slider customization (2026-12-21)
- [x] Economy: gold + two shops (in-floor merchants / lobby); keepable loot+gold gated by extraction (2026-12-21)
- [x] **45 achievements** written, hooking every system (The Ticker, `T`); 121 headless assertions green

## 11. Multiplayer & the extraction loop (Chase's pivot — 2026-12-21)
**The idea, cleaned up:** this becomes a **PvPvE magic extraction crawl** — "CoD + magic + dungeon crawl." Game-type is chosen at Intake:
- **4-player co-op crawl** — a squad descends together; loot shared or split.
- **Deathmatch crawl (large lobby)** — free-for-all; everyone races, gates become chokepoints you fight over.
- **Team DM crawl** — squads; one winning team.

**Floor 10 is the only win.** Everything before it is a qualifier: exactly one winner, or one winning team.

**The extraction loop (the good part):**
- At each floor boundary you choose: **bank the spoils and extract** (loot → permanent stash, beefs up future crawls — but you get no win) **or descend** (risk everything for Floor 10).
- This is the **Tarkov/CoD tension** grafted onto the collapse clock: the clock pushes you *down*, the loot pulls you *out*. Every floor boundary is a real decision, not a walk.
- **Deeper = richer (Chase's rule).** Every floor you survive adds to what you can haul out — extraction value scales with depth (F9 spoils dwarf F2's). This gradient is what makes "one more floor" irresistible and the bail-or-descend call genuinely agonizing.
- **The "MMO" spine:** the persistent stash + long-term power budget *is* the MMO layer — a hub you return to between crawls, not a separate mode. Optional later: open social hub, trading, seasonal ladders.
- **PvEvP, three factions (Chase, 2026-12-21).** It's not just PvP — the *environment* is the third faction and it kills for free: the collapse clock kills the slow, the boss kills the under-geared, greed kills the pacted. Design enemy AI and the clock as *forces that punish bad players*, not just obstacles.

**The Pact — friend-or-foe on a timer (Chase, 2026-12-21).** The best tension in a PvEvP crawl isn't the fight, it's the *doorway*: do you need a second pair of hands for the boss — and do you trust them the second it drops?
- Near another crawler you can form a **temporary Pact** — friendly-fire off, shared boss health bar, shared kill credit.
- **A shared boss kill pays bonus XP and splits the loot** — teaming is genuinely rewarding, not bait.
- The Pact **expires the instant the boss dies** (or if either player breaks range) — then the loot is contested and the collapse clock decides the rest. *One rule, infinite emergent drama.*
- Opt-in only, never forced: solo players and hostile players keep the pure free-for-all.
- Achievement hook: **extract while still pacted** for a rare 'partners in crime' unlock.

**The Party - co-op spine (built 2026-12-21).** `scripts/Net.gd` is one autoload owning a single ENet peer with three modes: `solo` (no peer - how the tests run), `host` (authoritative: owns the floor number and the peer table) and `client` (pushes its own state 20x/s, draws everyone else from the relayed table). Launch with `--host` or `--join=<ip>` - port **7777**, cap **4**. `scripts/RemoteHero.gd` draws a party member from wire state alone and reuses `Looks.draw_hero()`, so nobody can look different on your screen than on theirs. Descent relays the new floor to the whole party. Verified with two headless processes: host `peers=2 remotes=1`, client `peers=2 remotes=1`, host prunes the leaver (`FINAL peers=1 remotes=0`).

**The Party - combat replication and shared credit (built 2026-12-21).** Enemies are host-authoritative: every `Enemy` the host spawns registers with `Net` and gets a stable `net_id`; the host publishes the whole population at 10 Hz (`wire()` -> `{x,y,hp,mhp,boss,elite,mod,tint,slam,slamr,name,r}`) and clients reconcile mirrors from that table - spawn, lerp, flash on damaged, prune on death. A client never simulates a monster (`ghost = true`, physics off, no touch damage, waves and bosses gated off locally); its attacks call `Net.report_hit(net_id, dmg, from)`, so hp lives in exactly one place. Gatekeeper kills pay the whole party: the host announces `boss_down(floor, xp, gold)`, and every teammate's own exit opens for **+120 xp and a 35% gold cut of the boss drop** - teaming up is strictly better than solo. Proven with two processes: 4 host enemies -> 4 client mirrors, a client hit landed host-side (`78 -> 73 hp`), and a host kill credited the client (`+120xp +40g`, exit open). 128 headless assertions.

**Build order (do NOT invert this):**
1. [x] **Solo/co-op-capable vertical slice FIRST** - done, extraction ships — Floor 1–2, the extraction choice, achievements, meta save. Build the extraction mechanic *now*: it works solo and scales to MP for free.
2. [x] **Then 4-player co-op over Tailscale** - the party spine is live (state relay + remote heroes); next: shared enemies and boss credit — Godot ENet high-level multiplayer. This is the first *networked* milestone, and the first real scope cliff. **Scaling path to 32-64 crawls is specified in "Crawls of 32 to 64" below — AOI, packed frames, delta, dedicated server, then zone-sharded floors, in that order.**
3. **Then DM modes + matchmaking** — only if it earns its keep.

**Why not multiplayer first:** netcode, matchmaking, lobby/session hosting, and anti-cheat are a live-service problem, not a slice. It multiplies the build ~5–10×. Design the state model to be serializable and authority-friendly *now* (cheap), build the network layer *later* (expensive). Flagging honestly: you're a solo dev with a second engine on the other burner.

**Tension to keep in view:** "Hades-like short run, non-RPG-friendly" (single-player) vs "large-lobby deathmatch" (competitive) pull different ways. The **extraction choice unifies them** — short risk sessions that feed one long meta. Keep that as the through-line and both audiences are served.

## The Look - cosmetics (built 2026-12-21)

Four slots - **body, cloak, accent (eyes/sigils), weapon glow** - eight colours each, cycled with A/D on the intake sheet (C). Every choice is pure paint: `scripts/Looks.gd` holds the palettes and one shared painter, `draw_hero()`, that both the live player and the preview call, so the sheet cannot lie about what you get. Cosmetics never pay for power; the shop hangs on that rule. The sheet also shows the hero at 1:1 on a tile grid so nobody mistakes the blown-up preview for in-world size.

**Unlockable looks (built 2026-12-26).** The wardrobe is not all on the counter at the start. `scripts/SkinRegistry.gd` lists **58 looks - 9 free, 49 earned**, and every earned one is tied to an achievement in `scripts/Achievements.gd`, so a look opens the moment its feat is recorded and never before: a kill count, a floor reached, a boss felled, a purse emptied. Nothing is bought - a look is the dungeon's receipt for something you did. Each look ships in **both forms** (male and female sheets), and the gallery card *Earned, never bought* shows the second wave - **Fallen** (vampire, die fifty times), **Toy Soldier** (automaton, reach floor 8), **Plague Doctor** (fungal, scoop 250 drops), **Jester** (goblin, open ten floor shops) - each worn by both forms. Race-locked looks hang on their own race only, so a look reads as that race's story, not a costume swapped onto anyone.

## The Muster (P)

The party sheet. Press **P** anywhere in a run and a layer-27 overlay lists every crawler
down here with you: row one is you, the rest are the remote heroes the wire is
replicating, each with race/class, floor, and a colour-coded health bar. The fourth
chair is drawn as **open slot — a friend can join here** so a co-op cap of four reads
as capacity instead of an empty panel.

It also prints the invite line (`lootfall.exe --join=<tailnet ip>`), preferring a
`100.x` Tailscale address so a friend can join from outside the house, falling back to
LAN `192.168./10./172.`, never `127.0.0.1`.

**Read-only by design.** The host is authoritative in netcode; this sheet draws what the
wire says and never edits it. That keeps the display from ever disagreeing with the
simulation — the failure mode that makes party UIs lie to players.

The HUD carries a one-line pointer (`[P] party N crawlers`) so the key is discoverable
without a tutorial. Demo/screenshot runs force the sheet open with `--muster`.

## The Door (co-op at intake)

Co-op should never require a command line. The intake screen carries a strip in the
top-right: **HOST A PARTY**, an ip field, and **JOIN**. Pick a race and class as usual,
then descend.

- **HOST** flips the real net flag and prints the address to hand out — the tailnet
  `100.x` when there is one, so a friend can join from another town.
- **JOIN** takes the typed address. An empty field is refused with a sentence instead of
  silently doing nothing.
- The status line always says what will happen on descend: solo, hosting on port, or
  joining a specific address.
- `H` toggles hosting from the keyboard. `--host` / `--join=<ip>` remain for scripts.

The IP picker lives in `Net.local_ip()` so the intake strip and The Muster hand out the
same address; loopback and link-local are never offered.

## The Sound

The game ships no audio files. `scripts/Sfx.gd` synthesises the whole bank from
oscillators and filtered noise at boot (22 kHz, 16-bit, mono), so there is nothing to
license, nothing to download, and nothing to lose track of.

| cue | shape |
|---|---|
| swing | noise sweep with a short saw drop — air, not impact |
| hit | 150→60 Hz square plus noise — a body thud |
| crit | brighter, higher, with a shimmer ping on top |
| hurt | vibrato saw with a noise edge |
| kill | descending triangle with a stone-room echo tail |
| coin / pickup | two- and three-note triangle blips |
| level | rising four-note triangle arpeggio |
| windup | rising saw — the telegraph you can hear |
| slam | 90→34 Hz sine plus low noise, echoed |
| extract | slow-attack four-note chord shimmer |
| death | long fall to 40 Hz with a heavy echo |

Rules that keep it from sounding like a toy:

- **A voice pool of 14** so a pack dying at once never cuts itself off.
- **Pitch wobble of ±6%** on every play, so repeated swings are not one flat tone.
- **Random seed fixed at boot** — the bank is identical every run, but each swing differs.
- **Band-smoothed noise** instead of raw white noise; raw 22 kHz hiss reads as a shriek.
- **`M` mutes** and the preference is saved in `GameState.sound_off`.

No music yet: a dungeon should breathe before it sings.

### The Hum

Each floor owns a **seamless eight-second bed** (`Sfx._bed(n)`): detuned sines an octave
apart plus a low-passed noise floor, folded so head and tail crossfade into each other —
the loop point measures a 0.003 amplitude step against a 0.002 typical, i.e. inaudible.

Depth is audible: the fundamental descends from **55 Hz on floor 1 to ~36 Hz on floor
10**, and a flat second layer fades in past floor 3. The deeper you are, the closer the
room sounds. The bed is cached per floor and only rebuilt on descent.

## The Kick

Numbers do not carry impact. Three cheap lies do:

- **Hitstop** — the world runs at 10% speed for 32 ms on a normal hit, 70 ms on a crit,
  110 ms when a boss slam connects. Real-world milliseconds, so a freeze always ends.
- **Trauma shake** — a 0..1 value that decays on a curve and offsets the camera by its
  square, so small hits barely register and a slam rattles the frame.
- **Floating numbers** — the damage you dealt, in the air, rising and fading. White for
  chip damage, gold and larger for a crit, red for damage taken.

`Juice` is one autoload. `Juice.enabled = false` turns all of it off so the headless
selftest keeps honest timings.

## The Radar

The arena is open, so a wall map would be a lie. The radar is a **threat map** in the
bottom-right: white is you (with a facing tick), cyan is your party, red is trash,
gold with a pulsing ring is the floor's Gatekeeper, amber crumbs are unclaimed loot.

The rim is the descent gate: dim teal while the floor is sealed, breathing green once
the Gatekeeper is down and `Q` will take you deeper. That turns "is it time to leave"
into a glance instead of a menu.

## Real assets (drop-in, no code changes)

The game still runs with an empty `assets/` tree — everything below is an **override**.
Drop a file in, restart, done. This is the pipeline Chase's libraries plug into.

### Audio

Sound effects: `assets/audio/sfx/<key>.wav` or `.ogg`, filename == the bank key.
Any of these keys can be replaced (the rest stay synthesised):

`coin` `confirm` `crit` `death` `extract` `hit` `hurt` `kill` `level` `pickup`
`slam` `swing` `tick` `windup`

Music: `assets/audio/music/floor_01.ogg` … `floor_10.ogg` (`.wav` works too).
A dropped track replaces the synth bed for that floor and loops automatically.
Real music plays at −12 dB, the synth bed at −18 dB, so masters don't bury the SFX.

### Sprites

Hero art is **layered greyscale masks**, one PNG per cosmetic slot, because the
colour a player picks in the Look screen has to survive into the art:

```
assets/sprites/hero/<race>/body.png     silhouette, mid grey
assets/sprites/hero/<race>/cloak.png
assets/sprites/hero/<race>/accent.png   eyes / trim
assets/sprites/hero/<race>/glow.png     weapon glow
assets/sprites/hero/<race>/sheet.json   {"cell":32,"cols":4,"rows":4}   (optional)
```

Each layer is the **same grid**: rows are `down, left, right, up`, columns are walk
frames, cells square. Default 32 px cell, 4×4. The engine tints every layer with the
slot colour, so one bought sprite set gives every player their own palette. Missing
race or missing file = the vector doll draws instead, so a half-finished set never
breaks the game.

`assets/sprites/hero/_template/` holds a working 4-layer placeholder set to copy.
Any other sheet can live at `assets/sprites/<key>.png` and be read through
`SpriteSheets.sheet(key)` for monsters, props and FX.

**Buy 4-direction top-down sheets, not isometric** — the camera is arcade top-down.

After adding art, run the import pass once so Godot generates `.import` files:

```
./tools/Godot_v4.8-stable_win64_console.exe --headless --path . --editor --quit
```

## Floors & ways down (built 2026-12-22)

Ten floors, not eighteen. Eighteen is the *prestige* length and it unlocks later —
Chase's words on an 18-floor run: "18 is a straight rip off." So:

- **Floors 1–10 are the run.** Clearing floor 10 ends the run *and* opens prestige.
- **Floor 10 has three ways down** (main stair + two bonus routes), never a single
  funnel — but every one of them is sealed until floor 10's elites and Gatekeeper
  are dead, so the last floor reads as a lock, not a corridor.
- **Floor 11+ only exists once prestige is open** (`floor_cap()` = 10 or 18), and
  nothing generates past 18.

**Early floors are generous, deep floors are stingy** — both in *finding* and in
*unlocking*:

| floor | routes | what a route wants |
|---|---|---|
| 1 | five | free — walk on it |
| 2–3 | three-ish | a 45g toll on floor 3 |
| 4–7 | two–three | elites broken on this floor (2+), pads only render inside a reveal radius |
| 10 | three | 3 elites + Gatekeeper, all three sealed |

Two rules keep it from becoming a scavenger hunt:

1. **The banner tells you the score** — `FLOOR n - K ways down (M open)` on every
   floor, so you always know how many routes exist and how many you can take.
2. **Last-quarter warning** — on any floor, once 75% of the collapse clock is gone,
   the HUD says `the collapse is coming - anything still down here rides the bell`.
   The routes stay **dark**: there is no mercy reveal any more (Chase, 2026-12-23).
   The bell takes whoever is still down there, so a lost crawler is evicted, not
   stranded.

**Finding the way down is the dungeon's main verb** (Chase, 2026-12-23). Every exit
starts hidden on every floor, and the radius that reveals one is short: 420px on
floors 1–2, 300 on 3–5, 210 on 6–8, 150 on 9+. `Exits.reveal_scale()` is what
stretches that radius, and the sources are the whole point of the systems around it:

| source | multiplier | why |
|---|---|---|
| house **Lantern** fitting | ×3.5 | 200g, permanent, party-wide — the upgrade that turns the deep floors back into a game |
| **Grave Lantern** trinket | ×2.5 | a drop/black-market trinket for a crawler who has not built a house |
| **Goblin** sense | ×1.8 | `Defs.SENSE` — a race whose nose is the closest thing to a map |
| everything else | ×1.0 | plain eyes: you walk the deck and you find it or you don't |

**Safehouse doors are hidden the same way** — `Safehouse.revealed` is false until the
crawler comes within `DISCOVER` (240px) × their reveal scale (×1.4 for a house they
own). An unfound door draws nothing at all: no beacon, no outline.

**Getting out is the same deal as getting down**: you must physically stand on a pad
you have found and satisfy its unlock. No free bail-outs from floor 8 — extraction
failure messages are `No way up here - find a pad (n of m found)` and
`This way up is locked - <reason>`.

QA: `--exitplay` walks the whole ladder headless and asserts the 18 above
(`EXITPLAY ALL CHECKS PASSED (18)`), including the toll (100 -> 55), the elite gate
(shut at 0, open at 2), the floor-10 win, prestige unlock and the 18 cap.

## Parties, shared spoils & housing (built 2026-12-22)

**Party first, and party is strictly richer.** Three separate levers, none of them
"tolerated co-op":

1. **One pot, everybody's pot.** Every pickup, every boss purse, every shop purchase
   and every stair toll comes out of the same `carried` gold — `_purse_gain()` on the
   way in, `_purse_take()` on the way out. Anybody can pay a toll or buy the upgrade;
   nobody has to be the designated wallet.
2. **More delvers, more gold per drop.** `Purse.pickup()` pays `base + 15% * (n-1)`:
   solo 100 -> 100, two 100 -> 115, four 100 -> 145. The *same* coin pickup is worth
   45% more with a full team.
3. **Death is a tithe, not a wipe.** Solo death still loses everything carried
   (`10% * 1` is rounded to the whole pot — `Purse.death_cost()` keeps solo brutal).
   A four-stack loses only 10% and keeps the rest in the pot. Casual players get
   carried through floors 8-10 instead of losing a night's gold at the Gatekeeper.

Difficulty pays for it honestly — `wave_size_for()` adds 2 bodies per extra delver
and `enemy_hp_scale()` adds 35% HP each — so a four-stack fights a real crowd, but
each member is worth more than a solo's floor.

**Solo drop-in is the default.** `party_size()` returns 1 with no network; the same
code path, same pot, same rules. A host can be joined at intake (The Door) and
`PURSE.MAX_MEMBERS` = 4 is the hard cap. `Net` carries `purse_changed` and
`bank_received`; banking splits with `Purse.shares()` which is **lossless** —
`sum(shares) == total`, biggest share first, remainder to the front — so a party
extracting 1001g banks 1001g, not 1000g.

**Prestige is a co-op ladder, not a solo flex.** Floor 10's clear sets
`prestige_unlocked` and the host broadcasts `Net.push_prestige()`; because the death
tithe and the +45% pot make a four-stack materially richer per hour than a solo, a
casual group reaches floor 10 in a night. Asserted headless: a 4-player party clears
floor 10 and `floor_cap()` becomes 18 (`--partyplay`, 20 checks).

### The Safehouse (H)

Player housing that is *found*, not bought in a menu. Every floor spawns exactly one
door at a deterministic spot for that floor seed (`Safehouse.spot(floor, seed)`,
always >= 210 units off spawn) and it renders lit when you own it, dark when you
don't.

- **Claim once, permanent, party-wide**: 300g of run gold (`Safehouse.CLAIM_PRICE`).
  Stored in `GameState.safehouse_owned` / `safehouse_addons` / `safehouse_depth`, so
  it survives death, extraction and reload — every future dive, every floor.
- **A doorway is a doorway.** `Safehouse.shelter(inside)` — nothing lands a hit on
  you while you stand in any house, claimed or not. A found house is therefore an
  easy place to breathe on a floor that is currently above your pay grade.
- **Your own house is a sanctuary.** `Safehouse.sanctuary(inside, owned)` adds three
  things on top of the shelter: the collapse clock stops, you regenerate
  `Safehouse.REST_HP` (4 hp/s, fractions banked by `Player.rest_tick`), and monsters
  are thrown back off a `Safehouse.WARD` (96u) ring by `Enemy._physics_process`, so
  they mill at the boundary instead of fighting you at the doorstep. The ward ring
  pulses faintly around the art so the boundary is readable.
- **The collapse clock stops inside.** `Safehouse.clock_paused(inside, owned)` gates
  the per-frame tick — a real breather room, not a cosmetic door.
- **Add-ons, also permanent**: Hearth (150g, heals to full and burns curses on entry),
  Strongbox (250g, banks carried gold from inside the house, no stair needed),
  Lantern (200g, lights every way down), plus two more fittings. Buying is
  `Safehouse.can_buy(addons, id, gold, owned)` — refuses to rebuy own fittings and
  refuses what you cannot afford.
- **Why it exists**: a permanent foothold per floor is the casual co-op answer to
  prestige. Solo players sprint; a group that owns houses on floors 4-8 has an
  actual base of operations to regroup, bank and push from.

QA: `--houseplay` asserts 38 checks headless — determinism, the off-spawn rule,
claim price, buy rules, clock gating, live claim/fit/heal, the save round-trip, and
the sanctuary rules (shelter without ownership, ward only with it, a 50-damage hit
blocked inside vs landed outside, regen tick, ward dropping when you leave).

## The Mimic (built 2026-12-22, reworked 2026-12-23) — the class that eats what kills you

Chase's ask, verbatim shape: *a mimic that copies enemies, or a very vicious bite,
and gets better loot and gold from enemies — passive.* The 12-23 follow-up sharpened
it: *the mimic actually mimics a hero, ally or foe and copies the attack it mimics
for a certain amount of time, then transforms back and has to remimic something new —
plus a bite that, no matter what form it holds, opens a giant mouth: tons of damage
on a long recharge, used as a finisher.*

It is the first class whose identity is in the **economy** rather than the weapon
triangle, and both of its halves fire **without a keypress**:

1. **Devour (passive, on kill).** Any kill while you are the Mimic calls
   `Player.mimic_copy(e.kind)`: you wear that corpse for `MIMIC_FORM_TIME` (12s) --
   the sprite becomes the mob's sheet at 1.22 scale with a gold devour-ring, and
   `mimic_dmg` (+12% at rank 1, +15% per rank after) rides on top of `dmg_mult` in
   `_apply_ranks()`. The copy is not just shape: `mimic_attack = _strike_profile(kind)`
   lends the corpse's **way of striking** — flurry (skitterers, hounds, bats, wisps),
   slam (brutes, golems, ogres, revenants) or bolt (cultists, husks, even other
   mimics) — and `attack()` / `attack_hits()` route through it while the form is worn,
   so a worn brute swings like a brute. The timer refreshes on **every** kill, so a
   chain-eater never drops the form; stop killing for 12s and you snap back to your
   own body — and then `mimic_lock = MIMIC_SATIETY` (2.5s) of **digestion** refuses a
   fresh form, so the Mimic must hunt a new target instead of camping one corpse.
   Rank 1 of the class line is the shape, rank 5 is 1.66x worth of bite.
2. **Devourer's Toll (passive, on kill).** `gold_mult` 1.35 and `extra_drop` 0.35 --
   every corpse has a 35% chance to cough a second loot roll at its own feet
   (`Game._on_enemy_died` -> `_drop_loot`). Rank perk line adds +12% gold / +8%
   extra-drop / +6 HP each rank, with `extra_drop` clamped at 0.95 so it can never
   read as "always."
3. **Vicious Bite (F).** A `bite` cast kind, new to `Cast.gd`: an 82u forward arc
   of 100 degrees that resolves instantly, hits everything in the wedge, and
   **heals you for 50% of everything it tears** (`leech`). 30 damage on a 2.2s
   cooldown, rank-scaled by the normal spell curve. It also lunges the caster 20u
   forward with 0.15s of iframes -- commit to the bite and you commit position.
4. **GNAW (race active, [C]) — the finisher.** `Spells.RACE_ACTIVES["mimic"]` is a
   `maw` cast kind: a 150u, 140-degree arc that resolves instantly for 90 damage
   (rank-scaled by the normal spell curve), drinks **30% of everything it tears**,
   marks the bitten dead (`bite_mark` — teeth-finished kills cough an extra loot
   roll), and grants 0.3s of iframes. On a **16s recharge** it is the closer, and
   it opens in *any* worn shape: the maw is the one part of the Mimic that is
   always its own.

Cost is paid up front: `hp -10` (the frailest class), `sword 1.2 / gun 0.95 /
magic 0.9`. It reads as a scavenger that grows into whatever it last ate -- which
is exactly the fantasy, and it is the first class that makes the *floor's* monster
mix matter to your build.

Asserted headless: base line `hp=90 gold=1.35 drop=0.35`; `mimic_copy("brute")` sets
form/time/`dmgmult 1.12` **and copies the brute's slam strike**; a fresh build sheds
all mimic state; the digestion lock refuses a fresh form; expiry restores base
exactly; GNAW reads `kind=maw dmg=90 cd=16`; and a non-Mimic refuses the copy
outright.

## Crawls of 32 to 64 (the scaling plan)

Also Chase's ask: *eventually this is 32 to 64 player crawls, right?* Yes -- and the
honest answer is that the current netcode is a **4-player relay**, not a scalable
one. It is fine for what it is, but it will not survive 3-4x more bodies without
these five changes, in this order.

**What it costs today.** `Net` is host-authoritative and correct: clients push their
own state at 20 Hz, the host rebroadcasts a full table at 20 Hz, and the host
publishes the whole enemy table at 10 Hz (`_publish_enemies` -> `push_enemies`).
Every player entry goes to every client, so player traffic is **O(N^2)**, and every
enemy entry goes to every client regardless of distance. Measured by field count, an
`Enemy.wire()` dict is ~12 keys / ~140 bytes on the wire. A four-stack on a crowded
floor (~60 alive) is already ~84 KB/s per client just for enemies, ~340 KB/s of host
upload. At 64 on a 120-body floor that is ~1.7 MB/s per client and ~110 MB/s of
upload. Not a tuning problem -- a "you cannot send everyone everything" problem.

1. **Interest management first, everything else second.** Bucket the floor into
   ~256u cells (`AOI.cell_of(pos)`), keep a host-side index of who and what is in
   each cell, and send each client only entities within ~1.5 screens plus the
   Gatekeeper. This is the single change that turns O(N^2) into O(N) and it is also
   a *design* win: a 64-player crawl should not render 64 heroes on one screen.
2. **Pack, do not dict.** One `PackedByteArray` per client per tick, built by hand:
   entity id as u16, positions quantized to 0.5u as u16 pairs (16-bit is 65536 units
   = 4x the arena), hp as u8 percent, flags byte. ~9 bytes per entity instead of
   ~140. Send it as a single `unreliable` RPC -- Godot emits one packet per `rpc()`
   call, so N RPCs is N packets, and coalescing by hand is mandatory at this scale.
3. **Delta against the last acked frame.** Track per-client which ids they already
   know; send a "new" list, a "gone" list, and only entities whose packed bytes
   changed. Idle crowds go nearly free.
4. **Dedicated headless server.** `godot --headless` as the authority, so no player's
   machine is also simulating 120 enemies and 64 clients. Keep the player-host path
   for friends-on-Tailscale; add the dedicated path for real crawls.
   **Saves belong to the server (decided 2026-12-26).** As in most online games, a player's
   save is held by the server that hosts the crawl, not only by their own install. The host
   keeps one ledger row per player (`user://server_saves.json`), keyed by each install's
   permanent player id (`user://player_id.json`, which a wipe never resets); the newest
   stamp wins. On joining, a player's save is reconciled against that row (a newer server
   copy restores the crawl, an older one never rolls it back), and a client's later saves
   are pushed to the host. A dedicated server is the same host code with no local player,
   so it inherits the ledger unchanged. Leaning, not yet final: official servers only, with
   no promise of player-hosted games.
5. **Simulation budget, not just bandwidth.** Enemy AI is per-frame today. At 120+
   bodies, run AI on a fixed 10-20 Hz tick with LOD (far/out-of-AOI enemies tick at
   5 Hz and do not path at all), and keep hit resolution on the host only. Profile
   before optimizing -- the 3060 box is the budget machine, not a datacenter.

**Phase gates (do not skip ahead).** 8 players on the current relay with AOI + packing
must hold 60 Hz client-side and <1 MB/s host upload before 16 is attempted; 16 -> 32
needs delta + dedicated server; 32 -> 64 needs zone-sharded enemy spawns (`wave_size_for`
already scales bodies and HP, but 64 players on one floor also needs the floor to be
*zoned*, with the collapse clock per zone). `Purse.MAX_MEMBERS` and `Net.MAX_PEERS` are
the two knobs to raise at each gate, and the pot math is already n-aware, so scaling
the party size does not require re-designing the economy -- `base + 15% * (n-1)` just
keeps giving, and per-group difficulty scaling is already honest.

## The Switchboard, campaign chairs & breathing floors (built 2026-12-22)

Chase's ask, verbatim shape: *more graphics and effects, a server GUI and quick
switches to change game mechanics for events and fun, keep a 4-player longer campaign
co-op crawl, bigger floors that get smaller the deeper, more items, and all the menus
more graphical.*

**The Switchboard [G]** - the server GUI, mid-floor. `Rules.gd` (autoload) owns one
table of mechanic knobs: hero damage, taken damage, horde hp, mob speed, wave size,
gold value, kill xp, collapse rate - plus the `pvp_on` flag. Seven event presets
(gold rush, blood moon, speed demons, horde night, glass cannon, snail weekend,
truce) apply over classic defaults in one click; manual knob nudges clamp 0..4x.
The host's edits push to every client over the wire the instant they land
(`recv_rules`); clients get a read-only mirror and a polite denial flash; a solo
crawler owns its own board. Every gameplay system reads through chokepoints
(`Enemy.take_damage`, `Player.take_damage`/`take_pvp_damage`, `wave_size_for`,
`enemy_hp_scale`, `_purse_gain`, `_award_xp`, `CollapseClock.rate`, `Net.vet_pvp`),
so neutral-by-default means shipped behavior exactly. Adding a switch is data:
append to `KNOBS`/`FLAGS` + a `KNOB_LABELS` entry and the screen builds its row.

**Campaign drop mode** - the classic four-chair co-op crawl stays, now named:
`campaign` seats exactly four (`Net.seat_cap()`; the ENet server is born with its
real capacity), `Teams.assign_party` puts everyone on one team, so nobody can hunt
anybody even before the truce flag. Mixed/teams/solo still open the full
sixty-four-crawl PvPvE floor.

**The default drop is LONE CRAWLERS, and team attack is OFF** (Chase, 2026-12-25:
"team attack shouldn't be on by default and team size should be 1 unless they want
to fill team"). `Net.drop_mode` ships as `teams` with `Net.fire_team = 1`, so a fresh
lobby seats every crawler alone; the host raises the **TEAM** chip on the intake board
to 2-4 to fill fireteams. `Rules.FLAGS.pvp_on` ships **false** - the host opts into
hunts with the `hunter_games` event on the switchboard (`truce` is the shipped
default). Offline the same TEAM chip (and Options > TEAM SIZE) sets `GameState.crew_size`
(0 by default, max 3 AI crewmates). Friendly fire can never be on inside a squad — `Teams.can_hurt` refuses same-team
damage at the *model* level, not in a menu. `mixed` and `solo` remain one button away
on the intake chip for a deliberate deathmatch.

**Online, an open seat is held by an AI crewmate** (Chase, 2026-12-26: "when forming
team ask how many in party then fill up with npc unless players join"). When the host raises
TEAM above the number of humans seated, the empty seats of the host's team are filled with
allied AI crewmates at the lift (`Net.party_fill`, `Net.party_plan`). A real player who joins
takes a seat back from the crew, and the crewmate steps aside; a fallen crewmate's seat gets a
fresh body on the next floor. This is the SAME rule offline and online - raise TEAM and the crew
fills what friends have not claimed - so the only difference between a solo host and a
four-chair party is who holds the other three seats. **NPC FILL is a different switch**: it pads
the floor with RIVALS toward the 64-crawler cap, never allies.

**Breathing floors** - `FloorManager.arena_extent(floor)`: 2400 half-width on floor
1, tightening 80px per floor to 1600 at floor 11 (prestige holds there). A floor
is a place to search, not a room to cross (Chase, 2026-12-23: big floors; 2026-12-25:
bigger still, "exits shouldn't be so close to find and floors should be larger"). FloorArt
(tiles/rubble/blocks/wall band/vignette), `Exits.plan(..., scale)`, `Safehouse.spot(...,
scale)`, the wave spawn ring (`ring_k`) and the radar rim all scale off that one number;
FloorArt's theme counts scale with deck area (`_density`, tuned on the old 1225).

**The stairs are a hunt (2026-12-25).** The main stair is never nearer than ~half the
deck (`Exits.plan` r_min 520+ layout units, i.e. ~1130 px on floor 1) and bonus routes
ring the rim; the base reveal radius is 300 / 220 / 170 / 130 px by depth (was
420 / 300 / 210 / 150), the safehouse door is drawn only within `Safehouse.DISCOVER`
170 px (was 240) and never lands nearer the drop than 300 x scale. The Lantern, the
Grave Lantern and a goblin's nose are what find the stairs; the camera sits closer
(`Player.CAM_ZOOM` 1.32, was 1.12).
The pure functions keep their historical defaults, so seeded layouts outside the game
are byte-identical.

**Floor themes (built 2026-12-23)** - `scripts/Themes.gd` + `docs/THEMES.md`: six places
(crypt, urban ruin, jungle, desert with cliff massifs, asylum, foundry) rotate every
floor, six floors without a repeat. A theme is palette + block profile + 64px prop set
only - it never touches a stat, a drop or a rule. FloorArt reads the dictionary, so a new
place is one entry in `ORDER`/`THEMES`.

**Chrome** - `Chrome.gd` is the shared menu language: dark panels, thin bright
borders, header rules, accent buttons/fields and flat code-drawn glyphs
(blade/diamond/coin/chevron/house/spark). Intake, Muster, Shop and the Switchboard
speak it; the remaining sheets (vault, look, bounties, ticker, autopsy) adopt it
piecemeal.

**Juice v2** - `Juice.burst()` / `Juice.ring()`: tweened shard bursts and expanding
shockwave rings on hits, crits, deaths, elite pops, dashes, loot pickups, rank-ups
and boss falls. No particle systems, no assets, self-freeing, silent when
`Juice.enabled == false` (which is how the selftest stays honest).

**Arsenal** - catalog grew 15 -> 23 across every slot and tier band (Toothpicker,
Grave Morse, World Breaker, Jinx Plate, Void Aegis, Hair Trigger, Grave Lantern,
Midas Core), all riding existing stat keys.

QA: the gate now prints **262 ok-lines** (switchboard/campaign/floor/juice/chrome
assertions included), and an aborted `_selftest` can no longer read as a pass
(`_selftest_complete` guard - a runtime error mid-test exits 1, loudly).

## The Crew (built 2026-12-22) — solo crawlers who fill the empty chairs

Offline, the dungeon never feels empty: three NPC crawlers spawn beside you and
crawl with you. They are **real players** — the same `Player.gd`, the same
loot/pack/damage code paths — flagged `is_bot` so the roster, save and netcode
never confuse them for humans.

- **Crew of zero to three** - zero by default (a crawler drops alone; the player fills
  the team with `GameState.crew_size` via the TEAM chip / Options > TEAM SIZE), named
  from `Defs.CREW_NAMES`, random race/class/look so the party reads as a party, not
  mannequins.
- **Brains** (`scripts/Crew.gd`, one Node per crawler): follow-the-leader
  drift, opportunistic attacks on whatever the leader is shooting, pact
  discipline (they never hit you, they honour sworn pacts), and a **grudge
  memory** — if you flatten one with your own hand, it remembers your name.
- **Outlaw floors**: a grudge-bearing crawler comes back next floor hostile —
  it hunts you instead of following you. One floor of hostility, then the
  grudge is spent. Friendly fire between crawlers stays off; the dungeon is
  still the enemy.
- **The fallen rise**: crew members who die wait one floor and respawn at the
  stair with full bars — no permadeath griefing a solo run.
- **Online, the crew never spawns** — real crawlers fill the roster; the feature
  is strictly additive and touches nothing in the net path.

QA: five new selftest assertions (roster size, names+bars, floor-rise revival,
grudge memory, outlaw enforcement) — gate now **294 ok-lines, ALL CHECKS PASSED**.

## Floor art kit + item icons (built 2026-12-23)

The flat grey floor is gone. `assets/art/floor/` now holds a Retro Diffusion kit that
`FloorArt.gd` and `Dressing.gd` draw over the old procedural floor:

- `floor_kit.png` — 4 flagstone variants, 32 px each side by side (drawn 2x nearest into
  64 px tiles, hashed variant pick + hashed brightness jitter, tint `FLOOR_TINT`).
- `block_top.png` — one 64 px cut-stone slab, tiled inside each raised block's top face
  (`BLOCK_TOP_TINT`); the lift/side face/highlight stay code-drawn.
- `props/*.png` — 64 px sprites for barrel, bones, crystal, grate, rack, skull, drawn at
  `Dressing.PROP_SCALE[kind]` with a contact shadow. `puddle` has no sprite (stays drawn).

Every art path has a null-texture fallback: a checkout with no art still draws the old
procedural floor, and the headless gate never depends on an asset existing.

`assets/art/icons/` — 29 icons at 64 px: one per `Items.ITEMS` entry plus one per
`Vault.LIST` upgrade (vitality/edge/greed/hide/tempo/headstart). Shop rows and vault rows
load `<id>.png` through a small cached `_icon()`; a missing file just leaves the gap.

Generation tooling (`scripts/dev/`): `rd_mcp.py` (stdlib MCP-over-HTTP client for the
Hermes OAuth identity), `rd_batch.py` (multi-key batch spec -> async jobs, 2 at a time,
outputs to disk, resumable via `batch_manifest.json`), `rd_specs_icons.json`,
`rd_specs_vault_icons.json`. `rd_fetch.py` is the REST/API-key equivalent.

Shot args: `16_vault` is `--vault` only — adding `--pick=` starts a run, which closes the
vault, and the card silently showed gameplay instead.

## Shipping: browser build + Christmas playtest release (2026-12-23)

`export_presets.cfg` (gitignored) now carries two more presets next to the Android pair:

- **Web** — `--export-release "Web" build/web/index.html`, `variant/thread_support=false`
  so GitHub Pages needs no COOP/COEP headers. Output: index.html/js/wasm/pck.
  Public play URL: https://chagen200.github.io/lootfall-play/ (repo
  `chagen200/lootfall-play`, Pages from main root). Verify live by loading it in a
  browser and pressing Enter through title -> intake -> run.
- **Windows Desktop** — `--export-release "Windows Desktop" build/win/LOOTFALL.exe`
  (embedded pck, ~121 MB; the exported exe passes `--headless -- --selftest`).
  Zipped as `build/LOOTFALL-windows-x64.zip`.

Release: https://github.com/chagen200/lootfall/releases/tag/christmas-2026 (assets:
Windows zip + the re-signed `lootfall.apk`). The trailer's header has a PLAY IN BROWSER
button (template string in `scripts/dev/gallery_gen.py`).

Android export now stops at "Could not find release keystore" AFTER writing the APK —
sign it by hand as the skill describes (`zipalign -p -f 4` then `apksigner sign` with the
debug keystore, then `apksigner verify`). Web and Android are solo+crew only (no ENet
multiplayer); Windows hosts and joins.

## The floor clock, stasis and the gear rule (2026-12-23)

- **Descent window**: every exit is shut until the last 5 real minutes of the floor
  (`DESCENT_WINDOW = 300`, measured in real seconds via `clock.time_left / rate`).
  `exit_ready` / `exit_block_reason` carry the gate; the banner names the time left.
- **Stasis + the bell**: stepping on a ready exit in the window parks the crawler
  (`_stasis`, player hidden + `Player.stasis` so nothing lands). At 0:00 `_bell()` drops
  everyone parked - or home inside their own safehouse - to the next floor together via
  `_advance_floor()`; anyone still out in the hall is taken by the collapse. The
  safehouse only pauses the clock until the window opens (`_house_tick`, `_enter_house`).
- **Gear rule**: gear only fits in your safehouse room or the lobby. Black Market
  purchases mid-floor are STOWED (`_stowed[slot]`), never equipped; `_enter_house` calls
  `_fit_stowed()`. No swapping in the middle of a boss fight.
- **Next slice (Chase's design, not built yet)**: the wait happens in a shared
  out-of-dungeon player-house/town lobby queue - chat, craft, sell, trade while the
  crawl clock runs down, then everyone teleports to race/class selection together.
  Race/class locked to the character after its first descent; a race change is a new
  character (vault/level meta is account-wide so nothing banked is lost).
- **Lobby queue (built 2026-12-23)**: `Intake.gd` counts a 90s crawl clock down
  (`CRAWL_WAIT`); when it hits zero `_start()` drops the lobby to race/class selection
  for everyone at once, and ENTER/GO IN drops immediately. A shop/vault/bounty/look
  sheet being open pauses the lobby clock. Still to build from Chase's lobby design:
  chat/craft/sell/trade in the shared player-house town lobby, and race/class locked to
  the character after its first descent (race change = new character).

## Boss loot boxes + the pact's shared loot (Chase's design, 2026-12-23 — BUILT)

The floor boss drops a **LOOT BOX**, not just gold. A box holds *anything*: healing
potions, scrolls, armor, weapons, trinkets — the same "open it and see" feel as other
ARPGs. And when a **pact** is formed, the boss loot is **shared**: every sworn crawler
gets the box auto-placed into their pack (no grab race), and the gold pot splits.

As built:

- `Items.CONSUMABLES` (heal / greater / speed / reveal / ward) + `Items.roll_box(floor, seed)`,
  pure per seed: ~60% goods, ~35% floor-band gear, ~5% rare. `_pack_test()` in the selftest
  covers purity, the goods/gear mix, top-band-only metal on deep boxes, slot names, and
  "a first-floor box never out-punches its floor".
- `run_pack` (id → count, dies with the run) and `run_boxes` live on Game; the HUD shows the
  box count and four consumable slots keyed 1-4 (`_sync_pack`, `_use_consumable`).
- `Pickup.gd` kind `"box"` is the Gatekeeper's corpse drop (`magnet_range = 40` — heavy, you
  walk to it); `_on_box_taken` → `grant_box(floor)`.
- Pact share: `_on_boss_died` reads the live pacts **before** `expire_pacts`, RPCs
  `_on_box_granted` to every sworn partner and splits the gold pot.
- Opening obeys the gear rule: `_open_box()` only fires at a strongbox / house / lobby
  (`_gear_fits_here()`), never mid-fight.
- The corpse also drops loose draughts (`Items.roll_draught`) so a run can refill its pack
  between stalls, and the lobby stall banks pre-bought draughts into `GameState.stash`
  (loaded once at the start of the next dive).

## FLOOR ZERO - the surface hub (BUILT 2026-12-24)

Chase's ask, verbatim shape: *the game's menus and a tutorial mode to show people how to
play - maybe Floor Zero: tutorials and loot market and housing and perks purchases. Floor
Zero is the surface, and then you take the stairs to the crawl.*

Built as a playable **surface**, not a pile of menus: **every run now opens on Floor Zero.**
After the lobby (Intake) picks a race and trade, `Game._enter_surface()` builds the town
instead of dropping straight to floor 1, and the **stairs are the only way in** - so a
first-timer learns the verbs somewhere that cannot kill them.

- **`scripts/FloorZero.gd`** - the walkable plaza, code-drawn (night sky, moon, ruin skyline,
  flagstone plaza). It answers the SAME two questions the house interior does: `room_rect_global()`
  (the player clamps to the plaza) and `hotspot_at()` (what you are standing at). Nine stations:
  TRAINING YARD, LOOT MARKET, BOUNTY BOARD, YOUR HOUSE, THE TAILOR, PERK SHRINE, THE KENNEL,
  THE SCRAPYARD and THE STAIRS DOWN. A smoothed **follower** `SurfaceCam`
  (zoom 1.2, lead -46 on Y, centred on the player and easing behind them) keeps the hub
  framed as close as the crawl - the player reads bigger than the stalls, while the
  station labels stay legible around them.
- **The stations are the systems that already existed** - Floor Zero is a *hub*, not a second
  implementation: the market opens `Shop.gd` in lobby mode (banked credits), the shrine opens the
  Vault, and the house opens a new **`scripts/HousingScreen.gd`** desk that claims and fits the
  house with banked credits (writing the same `GameState.safehouse_owned` / `safehouse_addons`
  the floor door obeys - one house, two ways to buy it).
- **Training yard.** `E` arms three straw dummies; `tick_train()` counts a real swing through
  `Player.attack_hits()`, the same facing-arc query live combat uses, so a swing that would miss a
  monster misses straw too. A downed dummy feeds the board's TRAIN counter.
- **Who steers the aim.** The pointer aims while it is being moved or clicked. A key or pad push
  takes the aim over once the pointer has sat idle for 1.5 s (`Player.POINTER_IDLE_SEC`), and the
  next pointer move takes it straight back. A hero who walks and attacks on keys or a pad thus
  swings where they walk, not toward wherever the mouse was last parked; the thumbpad owns the
  aim outright while touch is live. Classifier `Player.aim_source_of`, state `aim_by_mouse`.
- **The tutorial is the board, reused.** `Tutorial.gd` gained a `surface` mode - the same five-step
  board (move / train / look around / find the stairs / descend) with surface copy, so there is one
  onboarding UI, not two.
- **The descent.** `E` on the stairs steps the board and calls `_leave_surface()`, which tears the
  hub down and builds the real crawl (`_build_scene()`): floor 1 is the first floor the crawler has
  ever stood on.
- **Bounty board and tailor (2026-12-24).** `Bounty.gd` posts contracts that pay banked credits for the
  kinds you have already proven you can kill; the tailor re-dyes your rig (cosmetic only, no stats).
  Both hang off the plaza as standing verbs, so a first-timer reads them on the surface, not mid-fight.
- **The scrapyard is the craft (2026-12-24).** `Scrapyard.gd` smelts a slot down to bare stock or
  reforges it - the take and the forge cost both scale with the depth you have earned. Every reforge is
  recorded once in the monotonic `GameState.reforges` counter (like `descents`, a reload cannot replay a
  pull), and a reforge never destroys what you are wearing. QA: `-- --craftplay` drives the furnace headless.
- **Race and trade lock after the first descent.** `GameState.identity_locked()` gates the Intake lobby
  on `descents > 0 and char_race != ""`: a crawler *is* what they became on floor 1, so once a run has
  committed the lobby stops renting a second identity (the queue row reads `your crawler, straight back in`).

QA: `-- --surfaceplay` asserts the hub headless (19 checks - stations, hotspot mapping, spawning on
clear ground, the dummies, a landed swing, and that the surface carries no floor manager and no
collapse clock). The kennel is its own gate: `-- --kennelplay` asserts the companion rules headless
(21 checks - every body named/costed/stat-free, the sheet's rows, adopting charging the purse, free
send-home and swap, the adoption counter and its bell, the GO ALONE row, a refused thin purse, and a
save naming a retired body scrubbing clean). Shot: `-- --pick=human,wretch --surface-shot
--shot=shots/35_floor_zero.png` (screenshot-verified).

## Menus go graphical (Chase's call, 2026-12-25)

Chase, verbatim: *we have tons of new graphics, what about menus and such? I like
graphical menus and shops and trading.*

**State at the call (screenshot-checked).** The art was ahead of the chrome. The Shop was a
flat list: six full-width text rows, each with one small icon at the left, on a black panel.
The Options sheet is plain text rows with no art. The sheets for the safehouse, vault, forge,
bounty board, tailor, kennel and looks are drawn the same way. Intake, the Muster and the
Switchboard were already graphical.

**Direction.**

- **A shop is a stall, not a list.** Wares sit in a grid of item cards: a large icon, the
  name, a price chip, a tier and slot tag, and an OWNED or EQUIPPED stamp. The highlighted
  card gets a detail strip under the grid. The purse is a coin count in the header.
- **Both sides of a trade look the same.** Buying shows the stall's cards; selling shows your
  own pack as the same cards with SPARE prices, so the comparison is a glance.
- **One shared card piece.** A card grid lives once in `Chrome.gd`. Every sheet reuses it,
  with toggle rows that show a visible switch, so all menus speak one language.
- **No blank gaps.** An item without an icon gets a drawn glyph from `Chrome.gd` until
  real art lands for it.
- **Nothing is lost in the swap.** Keyboard, gamepad and touch navigation keep working:
  direction keys move the highlight, ENTER buys or flips a switch, TAB changes page.

**Order.** Shop first, because that is where trading happens. Then the Options sheet.
Then the remaining sheets as the shared card piece proves out.

### Built so far (2026-12-26)

- **Shop: done.** `Shop.gd` draws the stall: a header with the coin purse, tab buttons
  (WARES, DRAUGHTS, SELL, MYSTERY - only the pages a given stall has), a grid of item
  cards with the item's 64 px icon, a detail strip, and a hint line that names the tabs
  the stall actually shows. The SELL page shows your pack as the same cards, and an empty
  pack shows a line saying so instead of a blank panel.
- **Shared pieces live in `Chrome.gd`:** `card_paint` (card by state: plain, picked, owned,
  locked), `tab_paint`, `chip` (price and stamp chips) and `glyph_for` (the fallback shape
  for an item with no icon file).
- **Gate:** `--shopgate` in headless console, 26 checks over the stall's pages, card
  selection, buying and the purse. `--selftest` and `--stashgate` stay green.
- **Not yet checked:** a finger tap on every card on the Android build. The gate is
  headless and reads the stall's state, not touch input.
- **Art gap:** the draughts have no icon files in `assets/art/icons/`, so they show the
  drawn glyph. Every ware shown in the gallery's shop cards has its own icon.

**Next.** The Options sheet, then the remaining sheets on the shared card piece.
