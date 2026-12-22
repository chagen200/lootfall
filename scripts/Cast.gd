extends Node2D
## One-shot spell resolution. Bolts travel and pierce; novas and beams
## resolve the instant they spawn; heals/buffs/blinks touch the caster.
## Everything here is presentation + collision; the numbers live in Spells.gd.

var kind := "nova"
var data := {}
var dir := Vector2.RIGHT
var dmg := 0.0
var color := Color.WHITE
var radius := 0.0
var life := 0.35
var _t := 0.0
var _pierce := 1
var _hit := {}
var _caster = null

func _ready() -> void:
	z_index = 40

## Fire a spell from `caster` along `aim`. Returns nothing: bolts resolve in
## _physics_process, everything else lands immediately.
func launch(world: Node, caster, d: Dictionary, aim: Vector2) -> void:
	data = d
	kind = String(d.get("kind", "nova"))
	color = d.get("color", Color.WHITE)
	dmg = float(d.get("dmg", 0.0))
	radius = float(d.get("radius", 90.0))
	_pierce = int(d.get("pierce", 1))
	dir = aim.normalized() if aim.length() > 0.001 else Vector2.RIGHT
	_caster = caster
	world.add_child(self)
	if is_instance_valid(caster):
		global_position = caster.global_position
	match kind:
		"nova":
			_nova()
		"beam":
			_beam()
		"heal":
			if is_instance_valid(caster):
				caster.heal(int(round(float(caster.max_health) * float(d.get("amount", 0.3)))))
		"blink":
			if is_instance_valid(caster):
				caster.global_position += dir * float(d.get("dist", 160.0))
				caster.give_iframes(0.4)
		"buff":
			if is_instance_valid(caster):
				caster.add_buff(float(d.get("dmg", 0.4)), float(d.get("speed", 0.3)), float(d.get("time", 5.0)))
	queue_redraw()

func _physics_process(delta: float) -> void:
	_t += delta
	if kind == "bolt":
		position += dir * float(data.get("speed", 600.0)) * delta
		_bolt_hits()
		if _t > 1.5 or _pierce <= 0:
			queue_free()
			return
	elif _t >= life:
		queue_free()
		return
	queue_redraw()

# ---- resolutions -----------------------------------------------------
func _nova() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if global_position.distance_to(e.global_position) <= radius + float(e.hit_radius):
			e.take_damage(int(round(dmg)), global_position)
			if data.has("stun") and e.has_method("stun"):
				e.stun(float(data["stun"]))
	life = 0.32

func _beam() -> void:
	var length := float(data.get("length", 320.0))
	var half_w := float(data.get("width", 26.0)) * 0.5
	for e in get_tree().get_nodes_in_group("enemies"):
		var v: Vector2 = e.global_position - global_position
		var along := v.dot(dir)
		if along < -float(e.hit_radius) or along > length + float(e.hit_radius):
			continue
		if absf(v.cross(dir)) <= half_w + float(e.hit_radius):
			e.take_damage(int(round(dmg)), global_position)
	life = 0.22

func _bolt_hits() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		var id := e.get_instance_id()
		if _hit.has(id):
			continue
		if global_position.distance_to(e.global_position) <= float(e.hit_radius) + 12.0:
			_hit[id] = true
			e.take_damage(int(round(dmg)), global_position - dir * 6.0)
			_pierce -= 1

# ---- look ------------------------------------------------------------
func _draw() -> void:
	var a := clampf(1.0 - _t / maxf(0.001, life), 0.0, 1.0)
	match kind:
		"bolt":
			draw_line(-dir * 26.0, Vector2.ZERO, Color(color.r, color.g, color.b, 0.55), 5.0)
			draw_circle(Vector2.ZERO, 9.0, color)
			draw_circle(Vector2.ZERO, 4.5, Color(1, 1, 1, 0.9))
		"beam":
			var length := float(data.get("length", 320.0))
			var w := float(data.get("width", 26.0))
			draw_line(Vector2.ZERO, dir * length, Color(color.r, color.g, color.b, 0.35), w)
			draw_line(Vector2.ZERO, dir * length, Color(1, 1, 1, a), w * 0.35)
		"nova", "heal", "buff", "blink":
			var r := radius * (0.4 + 0.6 * clampf(_t / 0.28, 0.0, 1.0))
			if kind != "nova":
				r = 96.0 * clampf(_t / 0.3, 0.0, 1.0)
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(color.r, color.g, color.b, a), 6.0)
			draw_circle(Vector2.ZERO, r * 0.35, Color(color.r, color.g, color.b, a * 0.25))
