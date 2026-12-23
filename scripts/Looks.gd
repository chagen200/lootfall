extends RefCounted
## The Look - cosmetic customization.
##
## Pure data, no state: four paintable slots, a fixed palette per slot, and a
## cycle/sanitize pair so a saved look can always be read back even if the
## catalogue changes. Nothing here touches damage, speed or gold - cosmetics
## never pay for power, that is the rule the whole shop hangs on.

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

## A fresh look: neutral body, oxblood cloak, gold trim, white steel.
static func default() -> Dictionary:
	return {"body": 0, "cloak": 0, "accent": 0, "glow": 0}

## Palette length for a slot, 0 for anything unknown.
static func count(slot: String) -> int:
	return (PALETTE[slot] as Array).size() if PALETTE.has(slot) else 0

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

## One step around a slot's palette, wrapping both ways.
static func cycle(look: Dictionary, slot: String, dir: int) -> Dictionary:
	var out: Dictionary = look.duplicate()
	if not PALETTE.has(slot):
		return out
	var n: int = count(slot)
	var i: int = int(out.get(slot, 0))
	out[slot] = posmod(i + dir, n)
	return out

## Coerce anything (old save, network dictionary, junk) into a valid look.
static func sanitize(raw) -> Dictionary:
	var out: Dictionary = default()
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	for slot in SLOTS:
		var n: int = count(slot)
		var v = raw.get(slot, 0)
		if typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT:
			out[slot] = 0
		else:
			out[slot] = clampi(int(v), 0, n - 1)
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

## Paint a hero at `at`, scaled by `s`. Both the live player and the preview
## sheet call this, so the sheet can never lie about what you get.
static func draw_hero(ci: CanvasItem, at: Vector2, s: float, look: Dictionary, facing: Vector2, race: String = "", phase: float = 0.0, gender: String = "male", decor := true) -> void:
	var c: Dictionary = resolve(look)
	# real art wins over the vector doll: layered greyscale masks tinted per slot
	if race != "":
		var layers: Dictionary = SpriteSheets.hero_layers(race, gender)
		if not layers.is_empty():
			SpriteSheets.draw_hero_sheet(ci, at, s, c, facing, layers, phase, decor)
			return
	var side: Vector2 = facing.orthogonal()
	# ground cue: a soft shadow plus a thin footing ring so the hero never gets lost
	if decor and s >= 0.9:
		ci.draw_set_transform(at + facing * 1.2 * s, 0.0, Vector2(1.0, 0.52))
		ci.draw_circle(Vector2.ZERO, 12.4 * s, Color(0.0, 0.0, 0.0, 0.34))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		ci.draw_arc(at, 15.2 * s, 0.0, TAU, 36, Color(0.45, 0.85, 1.0, 0.42), 1.6)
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
