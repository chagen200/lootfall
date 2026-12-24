extends Node2D
class_name SparkleFX
## One-shot generated VFX: plays assets/sprites/fx/<key>.png (a strip laid
## left→right, top→bottom) once and frees itself. Purely cosmetic — no collision,
## no state, so it can be sprayed on every pickup without touching gameplay.
##
##   SparkleFX.play(get_parent(), global_position, 1.0)
##
## Falls back to a Juice burst when the art is missing, so the feedback never
## silently disappears on a machine without the sheet.

const LIFE := 0.52

var key := "fx/sparkle"
var frames := 16
var scale_f := 1.0
var life := LIFE
var _t := 0.0


static func play(parent: Node, pos: Vector2, s: float = 1.0, key_name: String = "fx/sparkle", frame_count: int = 16, life_s: float = LIFE) -> Node2D:
	if parent == null or not is_instance_valid(parent):
		return null
	if SpriteSheets.sheet(key_name).is_empty():
		var j = parent.get_node_or_null("/root/Juice")
		if j != null and j.has_method("burst"):
			j.burst(parent, pos, Color(1.0, 0.85, 0.35), 12, 34.0, 0.3)
		return null
	var fx = load("res://scripts/SparkleFX.gd").new()
	fx.key = key_name
	fx.frames = frame_count
	fx.scale_f = s
	fx.life = life_s
	fx.position = pos
	fx.z_index = 6
	parent.add_child(fx)
	return fx


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _t >= life:
		queue_free()


func _draw() -> void:
	var t: float = clampf(_t / maxf(life, 0.001), 0.0, 0.9999)
	# rise a touch and fade out as the burst dissipates
	var lift: float = -10.0 * t * scale_f
	modulate.a = 1.0 - smoothstep(0.55, 1.0, t)
	SpriteSheets.draw_frames(self, Vector2(0.0, lift), scale_f, key, t, frames)
