extends RefCounted
class_name SpriteSheets
## Optional real art. Drop PNGs into assets/sprites/ and the engine paints them
## instead of the procedural shapes; missing files fall back to the vector look
## so the repo plays with zero assets.
##
## Hero sheets are LAYERED GREYSCALE MASKS - one PNG per cosmetic slot - because
## the colour you pick in the Look screen has to survive into the art. The engine
## tints each layer with the slot colour (grayscale x colour = slot colour), so a
## single bought sprite set still gives every player their own palette.
##
##   assets/sprites/hero/<race>/body.png      <- silhouette, mid grey
##   assets/sprites/hero/<race>/cloak.png
##   assets/sprites/hero/<race>/accent.png     <- eyes / trim
##   assets/sprites/hero/<race>/glow.png       <- weapon glow, drawn additively-ish
##   assets/sprites/hero/<race>/sheet.json     <- optional {"cell":32,"cols":4,"rows":4}
##
## Grid: 4 rows (down, left, right, up) x N columns (walk frames), 32px cells
## unless sheet.json says otherwise. One sheet file = one animation grid.

const HERO_DIR := "res://assets/sprites/hero/"
const SLOTS := ["body", "cloak", "accent", "glow"]
const DEFAULT_CELL := 32
const DEFAULT_COLS := 4
const DEFAULT_ROWS := 4
## where the feet sit inside the cell: 0.92 = 8% of the cell dips below the
## ground anchor, the way hand-drawn top-down sheets are usually framed
const FOOT_FRAC := 0.92

static var _cache: Dictionary = {}

static func _read_spec(dir: String) -> Dictionary:
	var spec := {"cell": DEFAULT_CELL, "cols": DEFAULT_COLS, "rows": DEFAULT_ROWS}
	var path: String = dir + "sheet.json"
	if not FileAccess.file_exists(path):
		return spec
	var raw := FileAccess.get_file_as_string(path)
	var data = JSON.parse_string(raw)
	if data is Dictionary:
		for k in ["cell", "cols", "rows"]:
			if data.has(k) and int(data[k]) > 0:
				spec[k] = int(data[k])
	return spec

## One layered hero: { "slot": {tex, cell, cols, rows} }, empty when no art.
static func hero_layers(race: String) -> Dictionary:
	if race == "" or race == "none":
		return {}
	if _cache.has(race):
		return _cache[race]
	var dir: String = HERO_DIR + race + "/"
	var spec := _read_spec(dir)
	var layers := {}
	for slot in SLOTS:
		for ext in [".png", ".webp"]:
			var path: String = dir + slot + ext
			if not ResourceLoader.exists(path):
				continue
			var tex = load(path)
			if tex is Texture2D:
				layers[slot] = {
					"tex": tex,
					"cell": spec.cell,
					"cols": spec.cols,
					"rows": spec.rows,
				}
			break
	_cache[race] = layers
	return layers

## Any single-file sheet outside the hero grid: assets/sprites/<key>.png
static func sheet(key: String) -> Dictionary:
	var cache_key: String = "*" + key
	if _cache.has(cache_key):
		return _cache[cache_key]
	var spec := {"cell": DEFAULT_CELL, "cols": DEFAULT_COLS, "rows": DEFAULT_ROWS}
	var got := {}
	for ext in [".png", ".webp"]:
		var path: String = "res://assets/sprites/" + key + ext
		if not ResourceLoader.exists(path):
			continue
		var tex = load(path)
		if tex is Texture2D:
			got = {"tex": tex, "cell": spec.cell, "cols": spec.cols, "rows": spec.rows}
		break
	_cache[cache_key] = got
	return got

## Row index for a facing vector: 0 down, 1 left, 2 right, 3 up.
static func row_for(facing: Vector2) -> int:
	if absf(facing.x) >= absf(facing.y):
		return 2 if facing.x >= 0.0 else 1
	return 0 if facing.y >= 0.0 else 3

static func _region(layer: Dictionary, row: int, phase: float) -> Rect2:
	var cols: int = layer.cols
	var col: int = int(floor(phase)) % cols if cols > 0 else 0
	return Rect2(col * layer.cell, row * layer.cell, layer.cell, layer.cell)

## Paint a layered sheet hero at `at` (feet anchor), scale s, slot colours from
## Looks.resolve(). Returns false when there is no art for this race.
static func draw_hero_sheet(ci: CanvasItem, at: Vector2, s: float, c: Dictionary, facing: Vector2, layers: Dictionary, phase: float) -> void:
	if layers.is_empty():
		return
	var row: int = row_for(facing)
	var first: Dictionary = layers.values()[0]
	var cell: float = float(first.cell) * s
	var dest := Rect2(at - Vector2(cell * 0.5, cell * FOOT_FRAC), Vector2(cell, cell))
	# ground cue first, so the art sits on the same shadow as the vector hero
	ci.draw_set_transform(at + facing * 1.2 * s, 0.0, Vector2(1.0, 0.52))
	ci.draw_circle(Vector2.ZERO, 12.4 * s, Color(0.0, 0.0, 0.0, 0.34))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ci.draw_arc(at, 15.2 * s, 0.0, TAU, 36, Color(0.45, 0.85, 1.0, 0.42), 1.6)
	for slot in SLOTS:
		if not layers.has(slot):
			continue
		var layer: Dictionary = layers[slot]
		var tint: Color = c.get(slot, Color.WHITE)
		# the glow slot is the weapon: keep it bright so it reads at arcade speed
		if slot == "glow":
			tint = tint.lerp(Color.WHITE, 0.35)
		ci.draw_texture_rect_region(layer.tex, dest, _region(layer, row, phase), tint)
