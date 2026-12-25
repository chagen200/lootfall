extends Node2D
const ITEMS = preload("res://scripts/Items.gd")
const FX = preload("res://scripts/SparkleFX.gd")
## A non-combat objective lying in the dungeon.
##   kind "parcel" - courier work. Pick it up, carry it to a stair pad, get paid.
##   kind "cache"  - forage work. Scoop it and the gather contract books itself.
## Deliberately NOT Loot: this never touches carried gold, so a quiet run stays quiet.

signal taken(kind: String, label: String)

var kind := "parcel"
var label := "PARCEL"
var draught_id := ""        # kind "draught": which consumable this corpse left
var magnet_range := 150.0
var pick_range := 24.0

const TINT := {
	"parcel": Color(0.55, 0.86, 1.0),
	"cache": Color(0.66, 1.0, 0.62),
	"box": Color(1.0, 0.80, 0.34),
	"draught": Color(0.42, 0.92, 0.52),
}

var _t := 0.0
var _done := false
var _target = null

func _ready() -> void:
	add_to_group("objective")
	z_index = 4
	_target = _nearest_player()

func _process(delta: float) -> void:
	_t += delta
	if _done:
		return
	if not is_instance_valid(_target):
		_target = _nearest_player()
	if is_instance_valid(_target):
		var d: Vector2 = _target.global_position - global_position
		var dist := d.length()
		if dist <= pick_range:
			collect()
			return
		if dist <= magnet_range and dist > 0.001:
			var pull := 220.0 + (magnet_range - dist) * 1.8
			global_position += d.normalized() * pull * delta
	queue_redraw()

func _nearest_player():
	var best = null
	var bd := INF
	for p in get_tree().get_nodes_in_group("player"):
		var d = p.global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = p
	return best

func collect() -> void:
	if _done:
		return
	_done = true
	var col: Color = TINT.get(kind, Color.WHITE)
	if kind == "draught" and draught_id != "":
		var it: Dictionary = ITEMS.consumable(draught_id)
		if it.has("color"):
			col = it["color"]
	var p = _nearest_player()
	if Juice != null:
		Juice.loot_fountain(get_parent(), global_position, col, 8)
		if is_instance_valid(p):
			Juice.magnet_streak(get_parent(), global_position, p.global_position, col)
	FX.play(get_parent(), global_position, 0.5)
	taken.emit(kind, label)
	queue_free()

func _draw() -> void:
	var c: Color = TINT.get(kind, Color.WHITE)
	if kind == "draught" and draught_id != "":
		var it: Dictionary = ITEMS.consumable(draught_id)
		if it.has("color"):
			c = it["color"]
	var pulse := 0.5 + 0.5 * sin(_t * 4.0)
	# ground pool + a thin rising beacon, so the objective reads from across the room
	draw_circle(Vector2.ZERO, 13.0 + pulse * 3.5, Color(c.r, c.g, c.b, 0.13))
	draw_circle(Vector2.ZERO, 7.0, Color(c.r, c.g, c.b, 0.16))
	# contact shadow: without it the pickup reads as hovering over its own glow.
	# centre it on each shape's real bottom edge (parcel 8.5, cache ~9.5, draught
	# 7.15, box 8.5) and run it dark - a faint disc under a bright glow vanishes.
	var sr := 10.5
	var foot := 8.5
	if kind == "box":
		sr = 13.0
	elif kind == "draught":
		sr = 8.0
		foot = 7.0
	elif kind == "cache":
		sr = 9.5
		foot = 9.0
	Ground.contact(self, sr, 0.40, 0.95, Vector2(0.0, foot - 2.5))
	for i in 5:
		var y0 := -(10.0 + float(i) * 6.0)
		var w := 3.4 - float(i) * 0.6
		var a := 0.55 - float(i) * 0.1 + pulse * 0.08
		draw_rect(Rect2(-w * 0.5, y0, w, 5.0), Color(c.r, c.g, c.b, maxf(a, 0.0)))
	if kind == "parcel":
		# a taped-up box: flat square with a cross strap
		var half := 8.5
		draw_rect(Rect2(-half, -half, half * 2.0, half * 2.0), Color(0.09, 0.11, 0.15, 0.9), true)
		draw_rect(Rect2(-half + 1.0, -half + 1.0, half * 2.0 - 2.0, half * 2.0 - 2.0), c, true)
		draw_line(Vector2(-half, 0.0), Vector2(half, 0.0), Color(0.1, 0.12, 0.16, 0.9), 1.8)
		draw_line(Vector2(0.0, -half), Vector2(0.0, half), Color(0.1, 0.12, 0.16, 0.9), 1.8)
	elif kind == "draught":
		# a dropped vial: glass body, liquid fill, cork - it reads as loot you drink
		var w := 5.0
		var h := 11.0
		draw_rect(Rect2(-w, -h * 0.35, w * 2.0, h), Color(0.10, 0.12, 0.16, 0.92), true)
		draw_rect(Rect2(-w + 1.2, -h * 0.35 + 6.0 + pulse * 0.8, w * 2.0 - 2.4, h - 7.2 - pulse * 0.8),
			Color(c.r, c.g, c.b, 0.95), true)
		draw_rect(Rect2(-w * 0.45, -h * 0.35 - 4.0, w * 0.9, 4.6), Color(0.62, 0.45, 0.28, 1.0), true)
		draw_line(Vector2(-w + 1.4, -h * 0.35 + 2.2), Vector2(-w + 1.4, h * 0.3),
			Color(1.0, 1.0, 1.0, 0.35 + pulse * 0.3), 1.2)
	elif kind == "box":
		# the Gatekeeper's box: an iron-banded chest with a lid seam and a keyhole
		var w := 12.0
		var h := 10.0
		draw_rect(Rect2(-w, -h * 0.15, w * 2.0, h), Color(0.10, 0.08, 0.06, 0.95), true)
		draw_rect(Rect2(-w + 1.2, -h * 0.15 + 1.2, w * 2.0 - 2.4, h - 2.4), c, true)
		draw_rect(Rect2(-w, -h - 2.0, w * 2.0, 6.0), Color(0.14, 0.11, 0.08, 0.95), true)
		draw_rect(Rect2(-w + 1.2, -h - 0.8, w * 2.0 - 2.4, 3.6), Color(c.r * 1.1, c.g * 1.1, c.b * 1.1, 1.0), true)
		draw_line(Vector2(-w, -h * 0.15), Vector2(w, -h * 0.15), Color(0.08, 0.06, 0.05, 0.9), 1.6)
		draw_rect(Rect2(-2.4, -1.0, 4.8, 4.4), Color(0.10, 0.08, 0.06, 0.95), true)
		draw_circle(Vector2(0.0, 1.2), 1.5 + pulse * 0.6, Color(1.0, 0.95, 0.7, 0.85))
	else:
		# a shard cache: diamond with a bright core
		var s := 9.0 + pulse * 1.4
		draw_colored_polygon(PackedVector2Array([
			Vector2(0.0, -s), Vector2(s * 0.75, 0.0), Vector2(0.0, s), Vector2(-s * 0.75, 0.0)
		]), Color(0.12, 0.26, 0.17, 0.95))
		draw_colored_polygon(PackedVector2Array([
			Vector2(0.0, -s * 0.6), Vector2(s * 0.45, 0.0), Vector2(0.0, s * 0.6), Vector2(-s * 0.45, 0.0)
		]), c)
