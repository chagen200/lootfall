extends Node2D
## The body beside the hero. One node per adopted pet, owned by the surface and
## drawn under the hero. The behaviour is deliberately small: it follows, it
## breathes with its role, and - on the surface - a hound points at the nearest
## station. The crawl-facing jobs (zap, fetch) are exposed as methods the dungeon
## calls; the hub does not invent foes just to show them off.
##
## The art is static (draw_body/draw_point) so the Kennel sheet paints the exact
## same body beside the hero in its preview: one source of truth for how a
## companion looks, in the world and on the shelf.

const PetsData := preload("res://scripts/Pets.gd")

var pet_id: String = ""
var host: Node2D = null          # the crawler it walks with
var _t: float = 0.0
var _point_at: Vector2 = Vector2.ZERO
var _has_point: bool = false

func setup(id: String, host_node: Node2D) -> void:
	pet_id = id
	host = host_node
	z_index = -1                # beneath the hero, above the ground
	if is_instance_valid(host):
		global_position = host.global_position + Vector2(-30.0, -18.0)

func _process(delta: float) -> void:
	_t += delta
	if is_instance_valid(host):
		_follow(host.global_position, delta)
	queue_redraw()

## Trail a little behind and to one side of the host. The wisp hovers and bobs;
## the hound trots at heel; the moth drifts wide and low.
func _follow(target: Vector2, delta: float) -> void:
	var off := Vector2(-30.0, -18.0)
	match PetsData.role_of(pet_id):
		"wisp":
			var a := _t * 1.6
			off = Vector2(cos(a), sin(a) * 0.5) * 26.0 + Vector2(0.0, -30.0 + sin(_t * 2.2) * 4.0)
		"hound":
			off = Vector2(-34.0, -12.0)
		"moth":
			var a2 := _t * 0.9
			off = Vector2(cos(a2), sin(a2) * 0.6) * 44.0 + Vector2(0.0, -34.0)
	var want := target + off
	global_position = global_position.lerp(want, clampf(8.0 * delta, 0.0, 1.0))

## --- the small jobs a body does, exposed for the crawl ----------------------

## The wisp's bite: the damage it contributes when a foe is in reach. Small by
## design - a companion never carries the fight.
func zap_damage() -> int:
	return 1 if PetsData.role_of(pet_id) == "wisp" else 0

## How far this body reaches for loose loot (0 for a body that does not fetch).
func gather_radius() -> float:
	return PetsData.gather_radius(pet_id)

## Aim the pet at a spot (the hub uses this to point the hound at a station).
func point_at(world_pos: Vector2, on: bool) -> void:
	_point_at = world_pos
	_has_point = on

## --- draw ------------------------------------------------------------------

func _draw() -> void:
	if pet_id == "":
		return
	draw_body(self, Vector2.ZERO, pet_id, _t)
	if _has_point:
		draw_point(self, global_position, _point_at, PetsData.tint_of(pet_id))

## One shared painter for a body, drawn at `o` on canvas `ci`. A role this build
## does not know still renders as a plain glowing mote.
static func draw_body(ci: CanvasItem, o: Vector2, id: String, t: float) -> void:
	var c := PetsData.tint_of(id)
	match PetsData.role_of(id):
		"wisp": _wisp(ci, o, c, t)
		"hound": _hound(ci, o, c, t)
		"moth": _moth(ci, o, c, t)
		_: ci.draw_circle(o, 5.0, Color(c.r, c.g, c.b, 0.85))

## An arrow near the body aimed at what it has scented (from `from` toward `to`).
static func draw_point(ci: CanvasItem, from: Vector2, to: Vector2, c: Color) -> void:
	if to == from:
		return
	var dir := (to - from).normalized()
	var tip := from + dir * 24.0
	var back := tip - dir * 9.0
	var side := Vector2(-dir.y, dir.x) * 5.0
	ci.draw_line(tip, back + side, Color(c.r, c.g, c.b, 0.9), 2.0)
	ci.draw_line(tip, back - side, Color(c.r, c.g, c.b, 0.9), 2.0)

static func _wisp(ci: CanvasItem, o: Vector2, c: Color, t: float) -> void:
	var flick := 0.6 + 0.4 * sin(t * 7.0)
	ci.draw_circle(o, 16.0, Color(c.r, c.g, c.b, 0.10 * flick))
	ci.draw_circle(o, 9.0, Color(c.r, c.g, c.b, 0.30 * flick))
	ci.draw_circle(o, 4.6, c)
	ci.draw_circle(o + Vector2(-1.2, -1.2), 1.8, Color(1.0, 0.96, 0.86))
	for i in 3:
		var a := t * 3.0 + float(i) * 2.1
		var d := 12.0 + fmod(t * 22.0 + float(i) * 9.0, 16.0)
		ci.draw_circle(o + Vector2(cos(a), sin(a)) * d, 1.3, Color(c.r, c.g, c.b, 0.5))

static func _hound(ci: CanvasItem, o: Vector2, c: Color, _t: float) -> void:
	# a low, long body: barrel, fore/aft legs, a lowered head and a raised tail
	ci.draw_rect(Rect2(o + Vector2(-16.0, -8.0), Vector2(30.0, 9.0)), c)
	ci.draw_rect(Rect2(o + Vector2(-16.0, 0.0), Vector2(4.0, 8.0)), c.darkened(0.25))
	ci.draw_rect(Rect2(o + Vector2(-2.0, 0.0), Vector2(4.0, 8.0)), c.darkened(0.25))
	ci.draw_rect(Rect2(o + Vector2(10.0, 0.0), Vector2(4.0, 7.0)), c.darkened(0.25))
	var head := PackedVector2Array([o + Vector2(11.0, -9.0), o + Vector2(20.0, -7.0), o + Vector2(21.0, -1.0), o + Vector2(12.0, -1.0)])
	ci.draw_colored_polygon(head, c.lightened(0.05))
	ci.draw_rect(Rect2(o + Vector2(19.0, -6.0), Vector2(5.0, 3.0)), c.darkened(0.35))   # snout
	ci.draw_rect(Rect2(o + Vector2(-18.0, -13.0), Vector2(3.0, 7.0)), c.darkened(0.15)) # tail
	var ear := PackedVector2Array([o + Vector2(13.0, -9.0), o + Vector2(15.0, -14.0), o + Vector2(17.0, -9.0)])
	ci.draw_colored_polygon(ear, c.darkened(0.2))
	ci.draw_circle(o + Vector2(17.0, -4.6), 1.3, Color(1.0, 0.85, 0.4))                 # eye

static func _moth(ci: CanvasItem, o: Vector2, c: Color, t: float) -> void:
	var flap := absf(sin(t * 5.0))
	ci.draw_rect(Rect2(o + Vector2(-1.4, -3.0), Vector2(2.8, 8.0)), c.darkened(0.3))     # body
	var lw := PackedVector2Array([o + Vector2(0.0, -2.0), o + Vector2(-11.0 - flap * 4.0, -7.0), o + Vector2(-7.0, 3.0)])
	ci.draw_colored_polygon(lw, Color(c.r, c.g, c.b, 0.72))
	var rw := PackedVector2Array([o + Vector2(0.0, -2.0), o + Vector2(11.0 + flap * 4.0, -7.0), o + Vector2(7.0, 3.0)])
	ci.draw_colored_polygon(rw, Color(c.r, c.g, c.b, 0.72))
	ci.draw_circle(o + Vector2(-9.0, -5.0), 1.6, c.lightened(0.4))
	ci.draw_circle(o + Vector2(9.0, -5.0), 1.6, c.lightened(0.4))
