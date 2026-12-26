class_name Braziers
extends Node2D
## Wall-top braziers: the one light in a floor that is not the hero.
##
## A crypt that is lit only by the player's lantern reads as an empty grey box no
## matter how good the stone is - everything sits at the same distance from the
## light. Three to five fixed warm pools break the floor into lit and unlit
## ground, give the eye somewhere to go, and cost six textured rects a frame.
##
## They sit ON the wall blocks, which are not walkable, so they never occlude the
## hero, never fight the y-sort and never need collision.

var PER_FLOOR := 5
const MIN_GAP := 400.0          # pools stay separate: lit ground and unlit ground
const SPACING := 440.0           # one bowl per stretch of wall this long

var blocks: Array = []           # FloorArt.blocks: [Rect2, ...]
var seed_value := 0
var tint := Color(1.0, 0.70, 0.40)
var radius := 215.0
var glow_alpha := 0.34     # QA: LF_BRAZIER_ALPHA

var _at: Array[Vector2] = []
var _t := 0.0
var _glow: Node2D = null
var _tex: GradientTexture2D = null
var _flame: Dictionary = {}

class Glow extends Node2D:
	var owner_braziers: Node = null

	func _draw() -> void:
		var b := owner_braziers
		if b == null:
			return
		var tex: GradientTexture2D = b.get("_tex")
		if tex == null:
			return
		var t: float = float(b.get("_t"))
		var r: float = float(b.get("radius"))
		var col: Color = b.get("tint")
		var i := 0
		for p in (b.get("_at") as Array):
			## every bowl gets its own phase: five lights breathing in lockstep is a
			## pulse effect, not a fire
			var ph: float = float(i) * 1.7
			var flick: float = 1.0 + 0.10 * sin(t * 3.1 + ph) + 0.05 * sin(t * 7.7 + ph * 2.0)
			var rr: float = r * flick
			draw_texture_rect(tex, Rect2((p as Vector2) - Vector2(rr, rr * 0.9), Vector2(rr * 2.0, rr * 1.8)),
				false, Color(col.r, col.g, col.b, float(b.get("glow_alpha"))))
			# flame on top of its own light, so it reads as the source
			var f: float = 1.0 + 0.16 * sin(t * 5.3 + ph) + 0.07 * sin(t * 11.0 + ph * 1.6)
			var q := p as Vector2
			draw_circle(q + Vector2(0.0, -1.5), 5.4 * f, Color(1.0, 0.46, 0.12, 0.26))
			draw_circle(q + Vector2(0.0, -2.0), 3.2 * f, Color(1.0, 0.68, 0.28, 0.50))
			draw_circle(q + Vector2(0.0, -2.6), 1.5 * f, Color(1.0, 0.94, 0.74, 0.85))
			# animated flame strip (tools/gen_fx.py) over the code-drawn core
			if b.get("_flame") != null:
				var fl: Dictionary = b.get("_flame")
				var tot: int = int(fl.cols) * int(fl.rows)
				var fi: int = int(fmod(t * 1.15 + float(i) * 0.29, 1.0) * float(tot)) % tot
				var fc: int = fi % int(fl.cols)
				var fr: int = int(fi / int(fl.cols))
				var cs: float = float(fl.cell)
				var sz: float = 34.0
				draw_texture_rect_region(fl.tex, Rect2(q + Vector2(-sz * 0.5, -sz * 0.75), Vector2(sz, sz)),
					Rect2(fc * cs, fr * cs, cs, cs), Color(1.0, 0.70, 0.34, 0.90))
			i += 1

func _ready() -> void:
	z_index = -12               # over the dusk (-13) so its own light is not dimmed
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	g.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	g.add_point(0.10, Color(1.0, 1.0, 1.0, 0.92))
	g.add_point(0.32, Color(1.0, 1.0, 1.0, 0.46))
	g.add_point(0.64, Color(1.0, 1.0, 1.0, 0.13))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	_tex = gt
	_flame = SpriteSheets.sheet("fx/flame")
	if OS.has_environment("LF_BRAZIERS_N"):
		PER_FLOOR = maxi(1, int(OS.get_environment("LF_BRAZIERS_N")))
	if OS.has_environment("LF_BRAZIER_RADIUS"):
		radius = float(OS.get_environment("LF_BRAZIER_RADIUS"))
	if OS.has_environment("LF_BRAZIER_ALPHA"):
		glow_alpha = clampf(float(OS.get_environment("LF_BRAZIER_ALPHA")), 0.0, 1.0)
	_glow = Glow.new()
	_glow.owner_braziers = self
	_glow.z_index = 0             # relative: lands on -12, strictly over the dusk (-13)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = mat
	add_child(_glow)
	place()

## Deterministic per seed: a floor always looks the same when you come back to it.
## Every wall run is a candidate: the bowl sits on the centre of the run (a long run
## carries more, one per SPACING). The maze walls are 44px thin, so the old "slab at
## least 52px" filter rejected every block and a floor shipped with no torches at all.
func place() -> void:
	_at.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var cands: Array[Vector2] = []
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for entry in blocks:
		var r: Rect2 = entry[0]
		lo = Vector2(minf(lo.x, r.position.x), minf(lo.y, r.position.y))
		hi = Vector2(maxf(hi.x, r.end.x), maxf(hi.y, r.end.y))
		var across := r.size.x if r.size.x >= r.size.y else r.size.y
		var n := maxi(1, int(across / SPACING))
		for i in n:
			var f := (float(i) + 0.5) / float(n)
			if r.size.x >= r.size.y:
				cands.append(Vector2(r.position.x + r.size.x * f, r.get_center().y - 6.0))
			else:
				cands.append(Vector2(r.get_center().x, r.position.y + r.size.y * f - 6.0))
	if cands.is_empty():
		return
	## shuffle with the floor seed, then greedily keep the ones that are far apart
	for i in range(cands.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := cands[i]
		cands[i] = cands[j]
		cands[j] = tmp
	## The theme count is a "this floor is lit" flag: the real number follows the
	## size of the floor so a big crypt and a small one read at the same density.
	## LF_BRAZIERS_N pins the count for a shot-for-shot lighting comparison.
	var cap := PER_FLOOR
	if not OS.has_environment("LF_BRAZIERS_N") and PER_FLOOR > 0:
		cap = maxi(PER_FLOOR, int((hi.x - lo.x) / SPACING) * maxi(1, int((hi.y - lo.y) / SPACING)))
	for c in cands:
		if _at.size() >= cap:
			break
		var ok := true
		for a in _at:
			if (a as Vector2).distance_to(c) < MIN_GAP:
				ok = false
				break
		if ok:
			_at.append(c)
	if OS.has_environment("LOOT_LIGHTDBG"):
		print("LIGHTDBG braziers placed=", _at.size(), " cands=", cands.size(), " cap=", cap)
	queue_redraw()
	if _glow != null:
		_glow.queue_redraw()

func _process(delta: float) -> void:
	_t += delta
	if _glow != null:
		_glow.queue_redraw()

func _draw() -> void:
	for i in _at.size():
		var p: Vector2 = _at[i]
		# stone bowl: dark body, warm rim, two hot pixels of flame
		draw_circle(p + Vector2(0.0, 2.0), 8.0, Color(0.06, 0.055, 0.06, 0.9))
		draw_circle(p + Vector2(0.0, 1.0), 7.4, Color(0.24, 0.21, 0.19, 1.0))
		draw_arc(p + Vector2(0.0, 1.0), 7.4, PI * 0.06, PI * 0.94, 14, Color(0.42, 0.36, 0.30, 1.0), 1.4)
		# the hot coals sit in the bowl and never move; only the flame above animates
		draw_circle(p + Vector2(0.0, 0.6), 5.2, Color(0.55, 0.20, 0.06, 1.0))
		draw_circle(p + Vector2(0.0, 0.2), 3.4, Color(1.0, 0.45, 0.12, 0.85))
