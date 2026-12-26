extends RefCounted
## The Look - cosmetic customization.
##
## Pure data, no state: four paintable slots, a fixed palette per slot, and a
## cycle/sanitize pair so a saved look can always be read back even if the
## catalogue changes. Nothing here touches damage, speed or gold - cosmetics
## never pay for power, that is the rule the whole shop hangs on.

const HERO_POSE := preload("res://scripts/HeroPose.gd")
const SLOTS := ["body", "cloak", "accent", "glow"]

const SLOT_NAMES := {
	"body": "BODY",
	"cloak": "CLOAK",
	"accent": "ACCENT",
	"glow": "WEAPON GLOW",
}

const SLOT_HINT := {
	"body": "The corpse you are wearing.",
	"cloak": "The thing the dungeon sees first.",
	"accent": "Eyes, sigils, the little bit of trim.",
	"glow": "What your blade leaves in the air.",
}

## Named palettes. Eight entries each so every slot cycles in one lap.
const PALETTE := {
	"body": [
		["Ash", Color(0.62, 0.62, 0.66)],
		["Pale", Color(0.92, 0.86, 0.78)],
		["Umber", Color(0.55, 0.38, 0.27)],
		["Moss", Color(0.42, 0.58, 0.36)],
		["Cobalt", Color(0.34, 0.52, 0.82)],
		["Ember", Color(0.82, 0.38, 0.24)],
		["Orchid", Color(0.72, 0.44, 0.74)],
		["Void", Color(0.20, 0.19, 0.26)],
	],
	"cloak": [
		["Oxblood", Color(0.52, 0.13, 0.16)],
		["Pine", Color(0.15, 0.34, 0.25)],
		["Slate", Color(0.28, 0.32, 0.38)],
		["Sand", Color(0.70, 0.63, 0.46)],
		["Plum", Color(0.38, 0.20, 0.42)],
		["Rust", Color(0.58, 0.32, 0.16)],
		["Ink", Color(0.12, 0.12, 0.17)],
		["Bone", Color(0.84, 0.81, 0.72)],
	],
	"accent": [
		["Gold", Color(0.95, 0.83, 0.35)],
		["Silver", Color(0.80, 0.84, 0.90)],
		["Toxic", Color(0.62, 0.92, 0.30)],
		["Blood", Color(0.85, 0.20, 0.22)],
		["Ice", Color(0.55, 0.85, 0.95)],
		["Amber", Color(0.95, 0.62, 0.22)],
		["Violet", Color(0.68, 0.42, 0.92)],
		["Pitch", Color(0.10, 0.10, 0.12)],
	],
	"glow": [
		["White", Color(1.0, 1.0, 1.0)],
		["Sun", Color(1.0, 0.90, 0.55)],
		["Cyan", Color(0.45, 0.92, 1.0)],
		["Magenta", Color(1.0, 0.42, 0.85)],
		["Lime", Color(0.70, 1.0, 0.40)],
		["Red", Color(1.0, 0.30, 0.28)],
		["Blue", Color(0.40, 0.62, 1.0)],
		["Dim", Color(0.55, 0.55, 0.60)],
	],
}

## Locked colours: palette index -> the achievement id that hands it over.
## Every slot keeps six free entries, so a first-timer still owns a full brush;
## the loud end of each palette is EARNED, never sold. Checked against a passed-in
## list of achievement ids so this file stays pure data (no autoload dependency).
const LOCKS := {
	"body": {5: "kills_250", 7: "floor_10"},
	"cloak": {6: "no_blood", 7: "death50"},
	"accent": {6: "spells_100", 7: "pacifist"},
	"glow": {3: "bosses_10", 4: "race_acts_50"},
}

## The indicator ring under the hero's feet - the ONE colour that is purely about
## "which one is me". It never tints the art; it is the marker you stand on, so a
## full-colour skin stays exactly as it was painted. [label, colour, gate (""=free)]
const RING := [
	["Azure", Color(0.45, 0.85, 1.0), ""],
	["Ember", Color(1.0, 0.55, 0.20), "kills_100"],
	["Verdant", Color(0.40, 0.92, 0.50), "extracts_10"],
	["Violet", Color(0.68, 0.42, 0.92), "spells_100"],
	["Gold", Color(0.95, 0.83, 0.35), "bosses_3"],
	["Blood", Color(0.95, 0.25, 0.28), "no_blood"],
	["Frost", Color(0.70, 0.92, 1.0), "depth_8"],
	["Void", Color(0.34, 0.24, 0.52), "floor_10"],
]

## Alternate silhouettes. Each id (after the first) is a folder under
## assets/sprites/hero/<id>/ with its own body sheet; "" means "wear the body
## your race gave you". A style changes the shape on screen, never a stat, and
## the colours you painted stay on top of it - the palette travels with you.
## [id, label, achievement that hands it over ("" = yours from the start)]
const STYLES := [
	["", "RACE BODY", ""],
	["ashen", "ASHEN", ""],
	["duelist", "DUELIST", "kills_250"],
	["ranger", "RANGER", "floor_10"],
	["warden", "WARDEN", "bosses_3"],
	["revenant", "REVENANT", "death50"],
	["cultist", "CULTIST", "spells_100"],
	# forged silhouettes: same rig, same 4x4 walk, a different material read so an
	# unlock is visible at a glance without breaking the party's one-art-family rule
	["gilded", "GILDED", "bosses_10"],
	["spectral", "SPECTRAL", "race_acts_50"],
	["ashenblack", "SMOKE", "no_blood"],
	["ember", "EMBER", "kills_100"],
	["rimeglass", "RIMEGLASS", "depth_8"],
	["bonewrought", "OSSUARY", "loot_250"],
	["colossus", "COLOSSUS", "kills_250"],
	["ooze", "OOZE", "extracts_10"],
	["tinkerer", "TINKERER", "shops_10"],
	["nutcracker", "TOY SOLDIER", "depth_8"],
	["jester", "JESTER", "shops_10"],
	["plague", "PLAGUE DOCTOR", "loot_250"],
	["fallen", "FALLEN", "death50"],
	# wave 2 (12-26): four more unlockables, one per race in SkinRegistry.RACE_SKINS.
]

## A fresh look: neutral body, oxblood cloak, gold trim, white steel.
static func default() -> Dictionary:
	return {"body": 0, "cloak": 0, "accent": 0, "glow": 0, "style": "", "ring": 0}

## Every silhouette id, in catalogue order.
static func style_ids() -> Array:
	var out: Array = []
	for row in STYLES:
		out.append(String(row[0]))
	return out

## The silhouette this look wears ("" = the race body).
static func style_of(look: Dictionary) -> String:
	return String(look.get("style", ""))

## Achievement that gates `id`, or "" when it is free.
static func style_lock(id: String) -> String:
	for row in STYLES:
		if String(row[0]) == id:
			return String(row[2])
	return ""

## May this silhouette be worn right now?
static func style_open(id: String, unlocked = null) -> bool:
	var lid: String = style_lock(id)
	if lid == "" or unlocked == null:
		return true
	return (unlocked as Array).has(lid)

## Human-readable label for a silhouette id.
static func style_name(id: String) -> String:
	for row in STYLES:
		if String(row[0]) == id:
			return String(row[1])
	return "RACE BODY"

## One step around the silhouette list, skipping anything still locked.
static func cycle_style(look: Dictionary, dir: int, unlocked = null) -> Dictionary:
	var out: Dictionary = look.duplicate()
	var ids: Array = style_ids()
	var n: int = ids.size()
	var step: int = -1 if dir < 0 else 1
	var i: int = maxi(0, ids.find(style_of(look)))
	for _k in n:
		i = posmod(i + step, n)
		if style_open(String(ids[i]), unlocked):
			out["style"] = String(ids[i])
			return out
	out["style"] = ""
	return out


## Palette length for a slot, 0 for anything unknown.
static func count(slot: String) -> int:
	return (PALETTE[slot] as Array).size() if PALETTE.has(slot) else 0

## The achievement that unlocks `slot`'s entry `i`, or "" when it is free.
static func lock_of(slot: String, i: int) -> String:
	if not LOCKS.has(slot):
		return ""
	var m: Dictionary = LOCKS[slot]
	return String(m.get(i, ""))

## May this entry be worn? `unlocked` = the achievement ids the save owns.
## Pass null when the gate should be ignored (dev shots, data-level tools).
static func is_open(slot: String, i: int, unlocked = null) -> bool:
	var lid: String = lock_of(slot, i)
	if lid == "":
		return true
	if unlocked == null:
		return true
	return (unlocked as Array).has(lid)

## How many entries of `slot` are wearable right now.
static func open_count(slot: String, unlocked = null) -> int:
	var n := 0
	for i in count(slot):
		if is_open(slot, i, unlocked):
			n += 1
	return n

## Lowest wearable index of `slot` - the fallback when a save points at a lock.
static func first_open(slot: String, unlocked = null) -> int:
	for i in count(slot):
		if is_open(slot, i, unlocked):
			return i
	return 0

## Entries of `slot` still under lock, as [index, colour name, achievement id].
static func locked_in(slot: String, unlocked = null) -> Array:
	var out: Array = []
	if not PALETTE.has(slot):
		return out
	var pal: Array = PALETTE[slot]
	for i in pal.size():
		if not is_open(slot, i, unlocked):
			out.append([i, String(pal[i][0]), lock_of(slot, i)])
	return out

## Colour of `slot` in `look`, falling back to the slot's first entry.
static func color_of(look: Dictionary, slot: String) -> Color:
	if not PALETTE.has(slot):
		return Color(1, 1, 1)
	var pal: Array = PALETTE[slot]
	var i: int = int(look.get(slot, 0))
	return pal[clampi(i, 0, pal.size() - 1)][1]

## Human-readable name of the picked entry, e.g. "Oxblood".
static func name_of(look: Dictionary, slot: String) -> String:
	if not PALETTE.has(slot):
		return "?"
	var pal: Array = PALETTE[slot]
	var i: int = int(look.get(slot, 0))
	return String(pal[clampi(i, 0, pal.size() - 1)][0])

## One step around a slot's palette, wrapping both ways. Locked entries are
## stepped over, so a keypress never lands you on a colour you haven't earned.
static func cycle(look: Dictionary, slot: String, dir: int, unlocked = null) -> Dictionary:
	var out: Dictionary = look.duplicate()
	if not PALETTE.has(slot):
		return out
	var n: int = count(slot)
	var step: int = -1 if dir < 0 else 1
	var i: int = int(out.get(slot, 0))
	for _k in n:
		i = posmod(i + step, n)
		if is_open(slot, i, unlocked):
			out[slot] = i
			return out
	out[slot] = first_open(slot, unlocked)
	return out

## Coerce anything (old save, network dictionary, junk) into a valid look.
## A save pointing at a still-locked colour falls back to that slot's first
## open entry - never to a colour the player hasn't earned.
static func sanitize(raw, unlocked = null) -> Dictionary:
	var out: Dictionary = default()
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	for slot in SLOTS:
		var n: int = count(slot)
		var v = raw.get(slot, 0)
		if typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT:
			out[slot] = first_open(slot, unlocked)
		else:
			var i: int = clampi(int(v), 0, n - 1)
			out[slot] = i if is_open(slot, i, unlocked) else first_open(slot, unlocked)
	var st: String = String(raw.get("style", ""))
	out["style"] = st if (st != "" and style_open(st, unlocked)) else ""
	var rr = raw.get("ring", 0)
	out["ring"] = clampi(int(rr), 0, RING.size() - 1) if (typeof(rr) == TYPE_INT or typeof(rr) == TYPE_FLOAT) else 0
	return out

## Everything a renderer needs, resolved to colours in one call.
static func resolve(look: Dictionary) -> Dictionary:
	var l: Dictionary = sanitize(look)
	return {
		"body": color_of(l, "body"),
		"cloak": color_of(l, "cloak"),
		"accent": color_of(l, "accent"),
		"glow": color_of(l, "glow"),
	}

## ---- indicator ring (the "that's me" marker) ----
static func ring_count() -> int:
	return RING.size()
static func ring_name(i: int) -> String:
	return String(RING[clampi(i, 0, RING.size() - 1)][0])
static func ring_color(i: int) -> Color:
	return RING[clampi(i, 0, RING.size() - 1)][1]
static func ring_lock(i: int) -> String:
	return String(RING[clampi(i, 0, RING.size() - 1)][2])
static func ring_open(i: int, unlocked = null) -> bool:
	var lid: String = ring_lock(i)
	if lid == "" or unlocked == null:
		return true
	return (unlocked as Array).has(lid)
static func ring_of(look: Dictionary) -> int:
	return clampi(int(look.get("ring", 0)), 0, RING.size() - 1)
static func ring_at(look: Dictionary) -> Color:
	return ring_color(ring_of(look))
static func first_ring_open(unlocked = null) -> int:
	for i in RING.size():
		if ring_open(i, unlocked):
			return i
	return 0
static func open_ring_count(unlocked = null) -> int:
	var n := 0
	for i in RING.size():
		if ring_open(i, unlocked):
			n += 1
	return n
static func ring_locked_in(unlocked = null) -> Array:
	var out: Array = []
	for i in RING.size():
		if not ring_open(i, unlocked):
			out.append([ring_name(i), ring_lock(i)])
	return out
static func cycle_ring(look: Dictionary, dir: int, unlocked = null) -> Dictionary:
	var out: Dictionary = look.duplicate()
	var n: int = RING.size()
	var step: int = -1 if dir < 0 else 1
	var i: int = ring_of(out)
	for _k in n:
		i = posmod(i + step, n)
		if ring_open(i, unlocked):
			out["ring"] = i
			return out
	out["ring"] = first_ring_open(unlocked)
	return out

## Paint a hero at `at`, scaled by `s`. Both the live player and the preview
## sheet call this, so the sheet can never lie about what you get.
static func draw_hero(ci: CanvasItem, at: Vector2, s: float, look: Dictionary, facing: Vector2, race: String = "", phase: float = 0.0, gender: String = "male", decor := true, pose_state: String = "", pose_prog: float = 0.0, weapon: String = "",
			hit_dir: Vector2 = Vector2.ZERO) -> void:
	var c: Dictionary = resolve(look)
	var rc: Color = ring_color(ring_of(look))
	# real art wins over the vector doll: layered greyscale masks tinted per slot.
	# a worn silhouette replaces the race body outright; the palette still tints it
	var st: String = style_of(look)
	var art: String = st if st != "" else race
	if art != "":
		var layers: Dictionary = SpriteSheets.hero_layers(art, gender)
		if not layers.is_empty():
			var pose_row: int = SpriteSheets.row_for(facing)
			var pose_cell: Dictionary = layers.values()[0]
			var behind: bool = HERO_POSE.build(pose_state, pose_prog, facing, weapon, phase, hit_dir,
					float(pose_cell.cell), SpriteSheets._foot_for(pose_cell, pose_row), pose_row)
			if behind:
				# facing away: the weapon hangs on the far side of the body
				HERO_POSE.draw_weapon(ci, at, s)
			SpriteSheets.draw_hero_sheet(ci, at, s, c, facing, layers, phase, decor, rc, HERO_POSE.body_rot(), Vector2(HERO_POSE.body_scale_x(), HERO_POSE.body_scale_y()),
			HERO_POSE.body_alpha(), HERO_POSE.body_flash())
			if not behind:
				HERO_POSE.draw_weapon(ci, at, s)
			return
	var side: Vector2 = facing.orthogonal()
	# ground cue: a soft shadow plus a thin footing ring so the hero never gets lost
	if decor and s >= 0.9:
		ci.draw_set_transform(at + facing * 1.2 * s, 0.0, Vector2(1.0, 0.52))
		ci.draw_circle(Vector2.ZERO, 12.4 * s, Color(0.0, 0.0, 0.0, 0.34))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		ci.draw_arc(at, 15.2 * s, 0.0, TAU, 36, Color(rc.r, rc.g, rc.b, 0.42), 1.6)
	# cloak: an ellipse of cloth trailing behind the shoulders
	var back: Vector2 = at - facing * 2.6 * s
	ci.draw_set_transform(back, 0.0, Vector2(1.0, 1.25))
	ci.draw_circle(Vector2.ZERO, 12.0 * s, c.cloak.darkened(0.58))
	ci.draw_circle(Vector2.ZERO, 10.6 * s, c.cloak.darkened(0.18))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# body: shoulders, dark rim then colour
	ci.draw_circle(at, 8.4 * s, c.body.darkened(0.42))
	ci.draw_circle(at, 7.8 * s, c.body)
	# head, sitting forward of the shoulders on the facing axis
	var head: Vector2 = at + facing * 3.2 * s
	ci.draw_circle(head, 4.6 * s, c.body.lightened(0.10))
	# eyes on the head
	var fwd: Vector2 = at + facing * 6.6 * s
	ci.draw_circle(fwd + side * 2.2 * s, 1.35 * s, c.accent)
	ci.draw_circle(fwd - side * 2.2 * s, 1.35 * s, c.accent)
	# blade and its glow: in-world only, so a menu portrait is a body not a stub
	if decor:
		var tip: Vector2 = at + facing * 21.0 * s
		ci.draw_line(at + facing * 7.0 * s, tip, c.glow, maxf(1.0, 2.4 * s))
		ci.draw_circle(tip, 2.2 * s, c.glow.lerp(Color.WHITE, 0.45))
