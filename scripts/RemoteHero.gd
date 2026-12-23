extends Node2D
## A crawler drawn from nothing but what the wire said: position, facing, look,
## health. Same painter as the live hero (Looks.draw_hero), so a party member
## can never look different from how they look to themselves.

const Looks := preload("res://scripts/Looks.gd")

var look: Dictionary = {}
var race_id := ""        # which body kit the wire said this crawler is
var gender := "male"     # cosmetic body kit, mirroring the live hero
var facing := Vector2.RIGHT
var hp := 100
var max_hp := 100
var tag := ""
var net_id := 0        # which peer this hero is, so a swing can be addressed to them
var team := 0          # the drop's team id: a rival's team is what makes them hittable
var friendly := true   # does this crawler share my drop team? drives the tag colour
var last_state: Dictionary = {}   # last wire snapshot, for panels that read it
var target := Vector2.ZERO
var alpha := 1.0

func _ready() -> void:
	add_to_group("party_hero")
	z_index = 4
	set_process(true)

func apply(state: Dictionary) -> void:
	target = Vector2(float(state.get("x", 0.0)), float(state.get("y", 0.0)))
	if position == Vector2.ZERO or global_position.distance_to(target) > 320.0:
		position = target
	facing = Vector2(float(state.get("fx", 1.0)), float(state.get("fy", 0.0)))
	if facing == Vector2.ZERO:
		facing = Vector2.RIGHT
	look = Looks.sanitize(state.get("look", {}))
	race_id = String(state.get("race", ""))
	gender = String(state.get("gender", "male"))
	hp = int(state.get("hp", 100))
	team = int(state.get("team", 0))
	max_hp = maxi(1, int(state.get("mhp", 100)))
	tag = String(state.get("name", "crawler"))
	last_state = state
	alpha = 1.0 if hp > 0 else 0.35
	queue_redraw()

func _process(delta: float) -> void:
	position = position.lerp(target, clampf(delta * 14.0, 0.0, 1.0))
	queue_redraw()

func _draw() -> void:
	var tint := Color(1, 1, 1, alpha)
	# a soft ring under the feet so a party member reads as a person, not a prop
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 15.0, Color(0, 0, 0, 0.28 * alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	Looks.draw_hero(self, Vector2.ZERO, 1.0, look, facing, race_id, 0.0, gender)
	# name + health pip above the head, drawn in screen-ish scale
	var font := ThemeDB.fallback_font
	var tag_col := Color(0.62, 0.86, 0.55, 0.9 * alpha) if friendly else Color(0.92, 0.45, 0.40, 0.95 * alpha)
	draw_string(font, Vector2(-24, -24), tag, HORIZONTAL_ALIGNMENT_CENTER, 48, 10, tag_col)
	# a rival carries a small notch over their head: the only tell you get before a swing
	if not friendly:
		draw_colored_polygon(PackedVector2Array([Vector2(0, -30), Vector2(4, -24), Vector2(-4, -24)]),
			Color(0.92, 0.45, 0.40, 0.95 * alpha))
	var w := 30.0
	var frac := clampf(float(hp) / float(max_hp), 0.0, 1.0)
	draw_rect(Rect2(-w * 0.5, -18, w, 3), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(-w * 0.5, -18, w * frac, 3), Color(0.78, 0.22, 0.20) if frac < 0.3 else Color(0.55, 0.78, 0.35))
