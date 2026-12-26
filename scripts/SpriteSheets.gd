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
##   assets/sprites/hero/<race>/sheet.json     <- optional {"cell":32,"cols":4,"rows":4,"tint":"color"}
##
## Mob art is a plain 4x4 sheet at assets/sprites/enemy/<kind>.png with an
## optional <kind>.json spec; missing files keep the vector silhouettes.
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
	var spec := {"cell": DEFAULT_CELL, "cols": DEFAULT_COLS, "rows": DEFAULT_ROWS, "tint": "mask"}
	# per-layer specs: sheet.json is the canonical one, but a folder that only
	# carries <slot>.json (body.json etc.) must still be believed - otherwise the
	# sheet is cut at 32px and every limb lands in the wrong cell
	for name in ["sheet.json", "body.json", "cloak.json", "accent.json", "glow.json"]:
		var path: String = dir + name
		if not FileAccess.file_exists(path):
			continue
		var raw := FileAccess.get_file_as_string(path)
		var data = JSON.parse_string(raw)
		if data is Dictionary:
			for k in ["cell", "cols", "rows"]:
				if data.has(k) and int(data[k]) > 0:
					spec[k] = int(data[k])
			# "mask" (default) tint-ramps greyscale art with the slot colours;
			# "color" draws full-colour art as painted and ignores the slot colour
			if data.has("tint") and String(data["tint"]) == "color":
				spec["tint"] = "color"
		break
	return spec

## One layered hero: { "slot": {tex, cell, cols, rows} }, empty when no art.
## gender picks the body kit: "<race>_f" art when present, else the base kit.
static func hero_layers(race: String, gender: String = "male") -> Dictionary:
	if race == "" or race == "none":
		return {}
	var key: String = race + ("_f" if gender == "female" else "")
	if _cache.has(key):
		return _cache[key]
	var dir: String = HERO_DIR + key + "/"
	if gender == "female" and not ResourceLoader.exists(HERO_DIR + key + "/sheet.json") \
			and not ResourceLoader.exists(HERO_DIR + key + "/body.png"):
		key = race  # no dedicated female kit: fall back to the base body
		dir = HERO_DIR + key + "/"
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
					"tint": spec.tint,
					"feet": _feet_rows(tex, spec.cell, spec.rows),
				}
			break
	_cache[key] = layers
	return layers

## Any single-file sheet outside the hero grid: assets/sprites/<key>.png
## A sibling <key>.json may override cell/cols/rows for non-32px art.
static func sheet(key: String) -> Dictionary:
	var cache_key: String = "*" + key
	if _cache.has(cache_key):
		return _cache[cache_key]
	var base: String = "res://assets/sprites/" + key
	var spec := {"cell": DEFAULT_CELL, "cols": DEFAULT_COLS, "rows": DEFAULT_ROWS}
	if FileAccess.file_exists(base + ".json"):
		var raw := FileAccess.get_file_as_string(base + ".json")
		var data = JSON.parse_string(raw)
		if data is Dictionary:
			for k in ["cell", "cols", "rows"]:
				if data.has(k) and int(data[k]) > 0:
					spec[k] = int(data[k])
	var got := {}
	for ext in [".png", ".webp"]:
		var path: String = base + ext
		if not ResourceLoader.exists(path):
			continue
		var tex = load(path)
		if tex is Texture2D:
			got = {"tex": tex, "cell": spec.cell, "cols": spec.cols, "rows": spec.rows,
				"feet": _feet_rows(tex, spec.cell, spec.rows)}
		break
	_cache[cache_key] = got
	return got


## True when a sprite key resolves to real art, without forcing the load: lets a
## caller pick a coat-specific strip and fall back cleanly when it is not forged.
static func has_frames(key: String) -> bool:
	return not sheet(key).is_empty()


## Lowest opaque pixel of each facing row, as a fraction of the cell height.
## Sheets are framed by hand (and by the generator) with uneven bottom margins,
## so a single FOOT_FRAC guess leaves high-framed art hovering above the ground
## shadow (which Ground.contact pins to the node origin). Measuring the real feet
## lets the art sit ON the shadow instead of beside it.
static func _feet_rows(tex: Texture2D, cell: int, rows: int) -> Array:
	var out: Array = []
	out.resize(rows)
	for i in rows:
		out[i] = FOOT_FRAC
	if tex == null or cell <= 0:
		return out
	var img: Image = tex.get_image()
	if img == null:
		return out
	if img.is_compressed():
		img.decompress()
	var w: int = img.get_width()
	var h: int = img.get_height()
	if w <= 0 or h <= 0:
		return out
	for r in rows:
		var y0: int = r * cell
		if y0 >= h:
			break
		var ch: int = mini(cell, h - y0)
		var u: Rect2i = img.get_region(Rect2i(0, y0, w, ch)).get_used_rect()
		if u.size.y > 0:
			out[r] = float(u.position.y + u.size.y) / float(cell)
	return out


## Cached feet fraction for one facing row; falls back to FOOT_FRAC when a sheet
## carries no measurement (e.g. art with no opaque pixels, or a null texture).
static func _foot_for(sh: Dictionary, row: int) -> float:
	var f = sh.get("feet")
	if f is Array and row >= 0 and row < f.size() and float(f[row]) > 0.0:
		return float(f[row])
	return FOOT_FRAC


## Paint a mob sprite (enemy/<kind>.png) at the node origin. Returns false when
## the kind has no art so the caller can fall back to its vector silhouette.
static func draw_mob(ci: CanvasItem, at: Vector2, s: float, kind: String, facing: Vector2, phase: float) -> bool:
	var sh: Dictionary = sheet("enemy/" + kind)
	if sh.is_empty():
		return false
	var cell: float = float(sh.cell) * s
	# ground shadow, same contact cue the hero uses
	ci.draw_set_transform(at + facing * 1.5 * s, 0.0, Vector2(1.0, 0.5))
	ci.draw_circle(Vector2.ZERO, cell * 0.30, Color(0.0, 0.0, 0.0, 0.32))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var row: int = row_for(facing)
	var foot: float = _foot_for(sh, row)
	var dest := Rect2(at - Vector2(cell * 0.5, cell * foot), Vector2(cell, cell))
	var col: int = int(floor(phase)) % int(sh.cols)
	var src := Rect2(col * float(sh.cell), row * float(sh.cell), float(sh.cell), float(sh.cell))
	# mob art ships darker than the hero: lift it so silhouettes read on a
	# near-black floor, and keep elites/bosses additive rather than muddy
	ci.draw_texture_rect_region(sh.tex, dest, src, Color(1.18, 1.18, 1.18))
	return true

static var _art_cache := {}

## Opaque-pixel rect of a prop texture, in the texture's own pixels (cached).
## Prop cells are 64px but the art inside them is padded unevenly - 2px of empty
## space under a fallen log, 20px under every chest - so anything anchored on the
## cell edge hovers. Anchor on this rect's bottom instead.
static func prop_art(tex: Texture2D, key: String) -> Rect2:
	if _art_cache.has(key):
		return _art_cache[key]
	var r := Rect2(Vector2.ZERO, Vector2(tex.get_width(), tex.get_height()))
	var img: Image = tex.get_image()
	if img != null:
		if img.is_compressed():
			img.decompress()
		var used: Rect2i = img.get_used_rect()
		if used.size.x > 0 and used.size.y > 0:
			r = Rect2(used)
	_art_cache[key] = r
	return r


## Draw a prop so its VISIBLE bottom edge lands on `at` (its ground point), and
## lay a soft contact shadow under that edge. `foot` is the art bottom as a
## fraction of the cell, `w` the art width in scene px. Returns false if uncut.
static func draw_prop_grounded(ci: CanvasItem, at: Vector2, s: float, tex: Texture2D, key: String, shadow := true) -> void:
	var art: Rect2 = prop_art(tex, key)
	var k: float = (64.0 * s) / float(tex.get_height()) if tex.get_height() > 0 else s
	var foot: float = art.end.y * k
	var w: float = art.size.x * k
	if shadow:
		Ground.contact(ci, w * 0.52, 0.42, 0.46, at)
	ci.draw_set_transform(at - Vector2(32.0 * s, foot - 1.0), 0.0, Vector2(k, k))
	ci.draw_texture(tex, Vector2.ZERO)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## One flat 64px scene prop (chests, barrels...) drawn bottom-anchored at `at`, the
## same way FloorArt draws its dressing. Returns false when the png is not cut yet.
static func draw_prop(ci: CanvasItem, at: Vector2, s: float, key: String) -> bool:
	var path: String = "res://assets/sprites/props/" + key + ".png"
	if not ResourceLoader.exists(path):
		return false
	var tex: Texture2D = load(path)
	if tex == null:
		return false
	var side: float = 64.0 * s
	# NOTE: draw_texture_rect() on these imported prop textures paints a flat white
	# block in Godot 4.8 (CompressedTexture2D + scaled rect). Scale the draw transform
	# instead - draw_texture() honours it and the art comes out intact.
	ci.draw_set_transform(at, 0.0, Vector2(s, s))
	if OS.has_environment("LF_PROPREGION"):
		var w: float = float(tex.get_width())
		var h: float = float(tex.get_height())
		ci.draw_texture_rect_region(tex, Rect2(-32.0, -55.0, w, h), Rect2(0.0, 0.0, w, h))
	else:
		ci.draw_texture(tex, Vector2(-32.0, -55.0))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true

## Play a one-shot strip (frames left→right, top→bottom) at `t` in 0..1.
## Mobs use this for actions the 4x4 walk grid has no room for — the mimic's
## lid-launch bite ships as a separate 3x2 sheet.
static func draw_frames(ci: CanvasItem, at: Vector2, s: float, key: String, t: float, frames: int) -> bool:
	var sh: Dictionary = sheet(key)
	if sh.is_empty():
		return false
	var total: int = int(sh.cols) * int(sh.rows)
	var n: int = mini(frames, total) if frames > 0 else total
	var idx: int = clampi(int(floor(clampf(t, 0.0, 0.9999) * float(n))), 0, n - 1)
	var cell: float = float(sh.cell) * s
	ci.draw_set_transform(at, 0.0, Vector2(1.0, 0.5))
	ci.draw_circle(Vector2.ZERO, cell * 0.30, Color(0.0, 0.0, 0.0, 0.32))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var col: int = idx % int(sh.cols)
	var row: int = int((idx - col) / int(sh.cols))
	var foot: float = _foot_for(sh, row)
	var dest := Rect2(at - Vector2(cell * 0.5, cell * foot), Vector2(cell, cell))
	var src := Rect2(col * float(sh.cell), row * float(sh.cell), float(sh.cell), float(sh.cell))
	ci.draw_texture_rect_region(sh.tex, dest, src, Color(1.18, 1.18, 1.18))
	return true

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
## `decor` draws the ground shadow and the footing ring - menu cards turn it off
## so a 92px portrait is not wrapped in a hula hoop.
static func draw_hero_sheet(ci: CanvasItem, at: Vector2, s: float, c: Dictionary, facing: Vector2, layers: Dictionary, phase: float, decor := true, ring: Color = Color(0.45, 0.85, 1.0, 0.42), rot: float = 0.0, warp: Vector2 = Vector2.ONE,
			alpha: float = 1.0, flash: float = 0.0) -> void:
	if layers.is_empty():
		return
	var row: int = row_for(facing)
	var first: Dictionary = layers.values()[0]
	# full-colour art ignores the slot colour; greyscale masks get tinted
	var straight: bool = String(first.get("tint", "mask")) == "color"
	var cell: float = float(first.cell) * s
	var dest := Rect2(-Vector2(cell * 0.5, cell * _foot_for(first, row)), Vector2(cell, cell))  # transform-relative: the pivot below carries at
	if decor:
		# ground cue first, so the art sits on the same shadow as the vector hero
		ci.draw_set_transform(at + facing * 1.2 * s, 0.0, Vector2(1.0, 0.52))
		ci.draw_circle(Vector2.ZERO, 12.4 * s, Color(0.0, 0.0, 0.0, 0.34))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		ci.draw_arc(at, 15.2 * s, 0.0, TAU, 36, ring, 1.6)
	for slot in SLOTS:
		if not layers.has(slot):
			continue
		var layer: Dictionary = layers[slot]
		var tint: Color = Color.WHITE if straight else c.get(slot, Color.WHITE)
		# the glow slot is the weapon: keep it bright so it reads at arcade speed
		if slot == "glow":
			tint = tint.lerp(Color.WHITE, 0.35)
		# hero pose: the art leans and stretches around the feet anchor, and fades
		var lit: Color = Color(tint.r + (1.0 - tint.r) * flash, tint.g + (1.0 - tint.g) * flash, tint.b + (1.0 - tint.b) * flash, tint.a * alpha)
		ci.draw_set_transform(at, rot, warp)
		ci.draw_texture_rect_region(layer.tex, dest, _region(layer, row, phase), lit)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
