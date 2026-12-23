# Floor themes

`scripts/Themes.gd` is the data of record. A floor is a **place**, not a recolor:
`FloorManager.generate_floor()` sets `theme = Themes.for_floor(n)`, `Game.gd` hands it
to `FloorArt`, and the renderer reads the palette, the block profile and the prop set
straight off the dictionary. One renderer, six places, no per-theme code.

Rotation is `ORDER[(n - 1) % 6]`, so six floors never repeat a place and the whole set
is seen by floor 6. Prestige floors (11-18) keep rotating.

| id | look | block profile | props |
|---|---|---|---|
| `crypt` | laid stone, cold air (the original look) | 52 blocks, 44-104 x 44-96, even scatter | none |
| `urban` | drowned city, cool concrete, sodium grit in the rubble | 64 blocks, 48-132 x 44-112, **grid-aligned** (align 0.8), clustered half the time | `concrete_pile`, `barricade` x30 |
| `jungle` | overgrown ruin, mossy edge light, leaf-fall everywhere | 76 blocks, 30-112, dense and clustered (0.7) | `fern_clump`, `fallen_log` x48 |
| `desert` | open sand over the old works, **wind-cut cliff massifs** | 30 blocks, 110-250 x 90-190, fully clustered (1.0) - a few huge walls, never pebbles | `rock_spire`, `skull_ribs` x24 |
| `asylum` | clinical tile, pale green, wrong | 52 blocks, grid-leaning (align 0.6) | none |
| `foundry` | dead iron, hot rim light, slag | 58 blocks, 70-160, heavy clusters | none |

**Rule: themes are cosmetic + layout only.** They never touch a stat, a drop table, a
clock, a rule or a switch. A floor's numbers stay with `FloorManager` / `Rules`; the
theme only decides what it looks like and how the cover is scattered. Anything that
would change play goes through the Switchboard, not through a theme.

**Prop art** lives at `assets/sprites/props/<theme>/<name>.png` - 64 png RGBA,
transparent, cut with Retro Diffusion `rd_tile__tile_object`. Missing art is not fatal:
`FloorArt._draw_prop` skips a prop it cannot load, so a theme can ship before its art
does.

**Determinism:** `FloorArt.roll(seed)` consumes the RNG in a fixed order and `crypt`'s
numbers reproduce the pre-theme layout, so seeded floors outside the game stay stable.
Adding a new theme means appending to `ORDER` + `THEMES` and nothing else.
