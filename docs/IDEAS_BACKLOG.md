# LOOTFALL — IDEAS BACKLOG
> Parked, not scheduled. Nothing here blocks the vertical slice. Capture-and-forget so ideas aren't lost and don't yank the build sideways.

## Parked by Chase (2026-12-21)
- **Prestige floors (post-launch).** NG+/endless ladder past Floor 10 — deeper, harder, cosmetic-brag only. Frame as our own content; do NOT market it as "18 floors".
- **Isometric camera skin (maybe-never).** If the grind ever wants the premium Diablo look: an optional view over the *same* sim, not a rebuild. Default stays arcade top-down.

## Design seeds worth keeping
- **Deeper Pact variants.** Multi-party pacts; a betrayal bounty on pact-breakers; seasonal "pact survivor" ladders.
- **Quest-grind systems.** Per-floor bounty boards, XP that scales with depth, quest chains that pop alternate exits (F2 `quest_chain` is the seed).
- **Ranked abilities that level by USE** (HHFWM inspiration) — abilities evolve by doing, not spending.
- **Social/MMO layer.** Open hub, trading, seasonal ladders — the buy-in after the slice proves fun.

## Networking / modes (build-order gated, see DESIGN.md §11)
- 4-player co-op over Tailscale (first networked milestone) → DM crawl → Team DM → matchmaking.
- Host-authoritative ENet recommended (DESIGN.md item 4).

## Parked 2026-12-21 (session 2)
- **Customization depth:** cosmetic sliders per race (palettes, accessories, scars); face/body sculpting only if the slice proves fun.
- **More races/classes** past the launch roster; race-specific questlines.
- **Ability trees:** per-class skill trees layered on top of ranked abilities — cap complexity for non-RPG players.
- **Loot rarity/mod system:** affixes, uniques, silly legendary abilities (LootForge-style).
- **In-floor merchant variety:** gamble merchant, black market, repair stations.

## Parked 2026-12-23 (session 3, Chase's stream-of-consciousness)
- **Shiny-tier loot ("1 in 2000").** Ultra-rare variant drops: shiny palette swap + a signature perk, one-in-two-thousand odds, so a caught one is a story. Brag object + collector hook. Extends the rarity/mod seed above.
- **Pets & familiars.** Open design question, both branches parked: (a) combat help — little ally that fights/covers you; (b) loot collector — vacuum that hauls drops to the strongbox. Possibly a perk-slot or safehouse-station unlock. Decide when the slice proves fun.
- **Hidden rare classes.** Secret unlockable classes with genuinely special, SCALABLE powers (grow with use/depth/rank, HHFWM-style). Discovery should feel like a hunt, not a menu.

## Parked 2026-12-24 (session 4)
- **BUILT this session: FLOOR ZERO** — the surface hub (training yard / loot market / house / perk shrine + the stairs down). See DESIGN.md. Every run now opens on the surface.
- **Town lobby socials (still parked from the floor-clock slice).** Chat, craft, sell, trade in the out-of-dungeon town lobby while the crawl clock runs down. The surface is the natural home for a real *trading* stall (player-to-player) once the slice proves fun — today the market is the same vendor the lobby uses.
- **Race/class locked to the character after its first descent** (race change = a new character; vault/level meta is account-wide so nothing banked is lost). Not built.
- **More surface stations.** A bounty board in town, a cosmetic tailor, a pet kennel — each is one entry in `FloorZero.STATIONS` + one arm in `Game._surface_use`. Cheap to extend.
- **Touch controls on web/Android.** Under investigation (emulator + web build + APK) — see the session notes; the on-screen thumbpad does not yet reach the game reliably on a phone.

## Parked 2026-12-25 (session 5) — the pace / polish gap list (audited)
- **Built:** mob spawn pop (0.20s ease-out-back + fade-up) and a kill beat (a corpse leaves the `enemies` group at once, then swells + fades for 0.20s) — `Enemy.gd` `SPAWN_BEAT`/`DEATH_BEAT`.
- **Body animation (biggest gap):** hero sheets are walk-only (4x4, one row per facing). Attack / cast / hit / death are pose-warp scalars over the walking doll — no strike frames and no weapon art (the weapon is a vector stub). Bosses have no dedicated sheets; they reuse a mob sheet at 1.45x.
- **VFX sheets:** all FX is runtime polygon art in `Juice.gd` / `Cast.gd`. No sprite VFX (impact sparks, ichor, dust puffs, torch flames, spell rings) — `assets/sprites/fx/` holds only `sparkle.png`.
- **Theme props:** `crypt`, `asylum`, `foundry` ship `prop_n: 0` — half the rotation plays on a bare floor. Props art exists only for urban/jungle/desert.
- **Audio:** `assets/audio/music/` and `assets/audio/sfx/` are EMPTY; everything is synthesised at runtime in `Sfx.gd`. A music bed is the cheapest "stylish" win.
- **UI motion:** only `TitleScreen.gd` and `Sfx.gd` use tweens; every screen (Intake, Shop, Vault, Bounty) snaps open with no slide/pop/select pulse.
- **Pace numbers to review:** player base speed 240 px/s, arena half-width 1900 → ~16s to cross; trash arrives in fixed waves. Faster base speed / denser waves is the "quick pace" lever, but it moves balance numbers — decide before tuning.


## Parked 2026-12-25 (session 6) - Chase, stream of consciousness
- **Tower siege floor (design seed, not scheduled):** one floor shaped as a defended tower - waves hold the open courtyard, the stair is at the top, the fight is a siege. Fits the "big open areas for big battles" layout work; needs its own floor script (waves + a hold timer), not just art.
- **Enclosed, maze-like areas next to big open arenas (in flight 2026-12-25):** "more closed-in areas, maze like, and big open areas for big battles". The deck layout moves from scattered blocks toward corridors/pockets plus open plazas.
- **On-screen controls vs touch (done 2026-12-25):** Options > TOUCH CONTROLS (auto / on / off) so a player never gets both when they do not want them.

## Parked 2026-12-26 (session 7) - Ascenfell as a look/feel reference
Chase: "I like the view of this and this game has a lot I like and want to see in lootfall" - Steam app 5539860 (top-down pixel-art co-op dungeon crawler). Read off the store shots:
- **The view:** a calm, square-on top-down room with the whole fight readable at once - squad, monsters, loot and both exits on screen together. NOTE: `Player.CAM_ZOOM` is 1.32 on purpose (12-25: "the view sat too far out" at 1.12), so this is NOT a request to zoom back out; what reads well is the clear room, not the distance.
- **Light:** warm torch pools on sepia brick, dark outside the light, a soft vignette on the edges. The floor is lit where the player is and falls away; ours is a flat, even grey-blue.
- **HUD kept out of the world:** small portrait cards stacked top-left (each ally: face, hearts, life/mana bar), a tiny floor + skull + gold count top-right, two potion slots bottom-centre, one line of loot feed bottom-left. No key-hint list and no objective block on screen during a fight.
- **Feel:** a named companion fighting beside you, chain-and-shield crowd control, bone/coin pickups with a feed line, banners marking the two exits. Much of this maps onto the crew, the gate/exits and the loot feed we already have.
- Candidate work, not scheduled: (1) per-theme light pools at props/braziers + a stronger edge vignette; (2) slim in-run HUD (ally cards top-left, floor/kill/gold top-right, potion belt bottom-centre, hints behind a toggle); (3) exit banners.
