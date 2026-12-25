extends Node2D
class_name SparkleFX
## One-shot sprite VFX: plays assets/sprites/fx/<key>.png (a strip laid
## left→right, top→bottom) once and frees itself. Purely cosmetic — no collision,
## no state, so it can be sprayed on every hit without touching gameplay.
##
##   SparkleFX.play(get_parent(), global_position, 1.0)                 # sparkle
##   SparkleFX.burst(get_parent(), pos, "fx/impact", 0.7, 0.22, tint)   # any strip
##   SparkleFX.loop_at(parent, pos, "fx/flame", 0.8, 0.7)               # looping
##
## Every strip is forged by tools/gen_fx.py (4x4, 64px cells, tintable strips are
## painted near-white so `tint` decides the hue). Falls back to a Juice burst for
## the sparkle when the art is missing, so feedback never silently disappears.

const LIFE := 0.52
const WHITE_HOT := Color(1.18, 1.18, 1.18)

var key := "fx/sparkle"
var frames := 16
var scale_f := 1.0
var life := LIFE
var tint := WHITE_HOT
var additive := false
var lift := -10.0
var loop := false
var _t := 0.0


static func play(parent: Node, pos: Vector2, s: float = 1.0, key_name: String = "fx/sparkle", frame_count: int = 16, life_s: float = LIFE) -> Node2D:
	return _spawn(parent, pos, key_name, s, life_s, frame_count, WHITE_HOT, false, -10.0, false)


## General one-shot. `tint` multiplies the strip's pixels (use it to colour the
## near-white kits: sparks per damage type, ichor per mob, dust per floor).
static func burst(parent: Node, pos: Vector2, key_name: String, s: float = 1.0, life_s: float = 0.34,
		tint_col: Color = Color.WHITE, additive_blend: bool = false, frame_count: int = 16,
		lift_px: float = 0.0) -> Node2D:
	return _spawn(parent, pos, key_name, s, life_s, frame_count, tint_col, additive_blend, lift_px, false)


## A strip that keeps cycling until the node is freed (torches, braziers, wisps).
static func loop_at(parent: Node, pos: Vector2, key_name: String, s: float = 1.0, life_s: float = 0.7,
		tint_col: Color = Color.WHITE, additive_blend: bool = true) -> Node2D:
	return _spawn(parent, pos, key_name, s, life_s, 16, tint_col, additive_blend, 0.0, true)


static func _spawn(parent: Node, pos: Vector2, key_name: String, s: float, life_s: float, frame_count: int,
		tint_col: Color, additive_blend: bool, lift_px: float, looping: bool) -> Node2D:
	if parent == null or not is_instance_valid(parent):
		return null
	if SpriteSheets.sheet(key_name).is_empty():
		if key_name == "fx/sparkle":
			var j = parent.get_node_or_null("/root/Juice")
			if j != null and j.has_method("burst"):
				j.burst(parent, pos, Color(1.0, 0.85, 0.35), 12, 34.0, 0.3)
		return null
	var fx = load("res://scripts/SparkleFX.gd").new()
	fx.key = key_name
	fx.frames = frame_count
	fx.scale_f = s
	fx.life = life_s
	fx.tint = tint_col
	fx.additive = additive_blend
	fx.lift = lift_px
	fx.loop = looping
	fx.position = pos
	fx.z_index = 6
	parent.add_child(fx)
	return fx


func _ready() -> void:
	if additive:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _t >= life:
		if loop:
			_t = fmod(_t, maxf(life, 0.001))
		else:
			queue_free()


func _draw() -> void:
	var sh: Dictionary = SpriteSheets.sheet(key)
	if sh.is_empty():
		return
	var total: int = int(sh.cols) * int(sh.rows)
	var n: int = mini(frames, total) if frames > 0 else total
	var u: float = clampf(_t / maxf(life, 0.001), 0.0, 0.9999)
	var idx: int = clampi(int(floor(u * float(n))), 0, n - 1)
	var col: int = idx % int(sh.cols)
	var row: int = int((idx - col) / int(sh.cols))
	var cell: float = float(sh.cell) * scale_f
	var src := Rect2(col * float(sh.cell), row * float(sh.cell), float(sh.cell), float(sh.cell))
	var dest := Rect2(Vector2(-cell * 0.5, -cell * 0.5 + lift * u * scale_f), Vector2(cell, cell))
	modulate.a = 1.0 if loop else (1.0 - smoothstep(0.6, 1.0, u))
	draw_texture_rect_region(sh.tex, dest, src, tint)
