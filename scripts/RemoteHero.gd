extends Node2D
## A crawler drawn from nothing but what the wire said: position, facing, look,
## health. Same painter as the live hero (Looks.draw_hero), so a party member
## can never look different from how they look to themselves.

const Looks := preload("res://scripts/Looks.gd")

var look: Dictionary = {}
var facing := Vector2.RIGHT
var hp := 100
var max_hp := 100
var tag := ""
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
	hp = int(state.get("hp", 100))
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
	Looks.draw_hero(self, Vector2.ZERO, 1.0, look, facing)
	# name + health pip above the head, drawn in screen-ish scale
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(-24, -24), tag, HORIZONTAL_ALIGNMENT_CENTER, 48, 10, Color(0.86, 0.84, 0.78, 0.85 * alpha))
	var w := 30.0
	var frac := clampf(float(hp) / float(max_hp), 0.0, 1.0)
	draw_rect(Rect2(-w * 0.5, -18, w, 3), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(-w * 0.5, -18, w * frac, 3), Color(0.78, 0.22, 0.20) if frac < 0.3 else Color(0.55, 0.78, 0.35))
