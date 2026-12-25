extends Node2D
## One-shot spell resolution. Bolts travel and pierce; novas and beams
## resolve the instant they spawn; heals/buffs/blinks touch the caster.
## Everything here is presentation + collision; the numbers live in Spells.gd.

const CAST_SFX := {"bolt": "fireball", "nova": "cast", "beam": "cast", "bite": "cast", "maw": "cast", "heal": "heal", "blink": "portal", "buff": "cast"}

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
var _prev := Vector2.ZERO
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
	if Sfx != null:
		var snd := String(CAST_SFX.get(kind, ""))
		if snd != "":
			Sfx.play(snd, -5.0)
	if is_instance_valid(caster):
		global_position = caster.global_position
	_prev = global_position
	match kind:
		"nova":
			_nova()
		"beam":
			_beam()
		"bite":
			_bite()
		"maw":
			_maw()
		"heal":
			if is_instance_valid(caster):
				caster.heal(int(round(float(caster.max_health) * float(d.get("amount", 0.3)))))
		"blink":
			if is_instance_valid(caster):
				var orig_pos: Vector2 = caster.global_position
				caster.global_position += dir * float(d.get("dist", 160.0))
				caster.give_iframes(0.4)
				if Juice != null and is_inside_tree():
					Juice.spell_blink_smoke(get_parent(), orig_pos, caster.global_position, color)
		"buff":
			if is_instance_valid(caster):
				caster.add_buff(float(d.get("dmg", 0.4)), float(d.get("speed", 0.3)), float(d.get("time", 5.0)))
	queue_redraw()

func _physics_process(delta: float) -> void:
	_t += delta
	if kind == "bolt":
		_prev = global_position
		position += dir * float(data.get("speed", 600.0)) * delta
		if Juice != null and is_inside_tree():
			Juice.spell_comet_tail(get_parent(), global_position, color, 2)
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
	if Juice != null and is_inside_tree():
		Juice.spell_nova_rings(get_parent(), global_position, color, radius)
	for e in get_tree().get_nodes_in_group("enemies"):
		if global_position.distance_to(e.global_position) <= radius + float(e.hit_radius):
			e.take_damage(int(round(dmg)), global_position)
			if data.has("stun") and e.has_method("stun"):
				e.stun(float(data["stun"]))
	life = 0.32

func _beam() -> void:
	var length := float(data.get("length", 320.0))
	var half_w := float(data.get("width", 26.0)) * 0.5
	if Juice != null and is_inside_tree():
		Juice.spell_beam_trail(get_parent(), global_position, dir, length, color)
	for e in get_tree().get_nodes_in_group("enemies"):
		var v: Vector2 = e.global_position - global_position
		var along := v.dot(dir)
		if along < -float(e.hit_radius) or along > length + float(e.hit_radius):
			continue
		if absf(v.cross(dir)) <= half_w + float(e.hit_radius):
			e.take_damage(int(round(dmg)), global_position)
	life = 0.22

## Mimic's quick Bite (race teeth): a short, wide, forward arc that resolves
## instantly and heals the caster for a share of what it tears. Lunge included.
## GNAW is the same teeth grown colossal -- see _maw().
func _bite() -> void:
	var length := float(data.get("length", 82.0))
	var half_arc := deg_to_rad(float(data.get("arc_deg", 100.0)) * 0.5)
	var eaten := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		var v: Vector2 = e.global_position - global_position
		if v.length() > length + float(e.hit_radius):
			continue
		if v.length() > 0.001 and absf(dir.angle_to(v.normalized())) > half_arc:
			continue
		var dealt := int(round(dmg))
		if "bite_mark" in e:
			e.bite_mark = true
		e.take_damage(dealt, global_position)
		eaten += dealt
	if is_instance_valid(_caster):
		var leech := float(data.get("leech", 0.5))
		if eaten > 0:
			_caster.heal(int(round(float(eaten) * leech)))
		_caster.global_position += dir * 20.0
		_caster.give_iframes(0.15)
	life = 0.26

## GNAW: the finisher maw. Whatever form the Mimic wears, the mouth opens --
## a colossal forward arc that resolves instantly, tears hard, and drinks a
## share of everything it eats. Long recharge; it is the closer.
func _maw() -> void:
	var length := float(data.get("length", 150.0))
	var half_arc := deg_to_rad(float(data.get("arc_deg", 140.0)) * 0.5)
	var eaten := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		var v: Vector2 = e.global_position - global_position
		if v.length() > length + float(e.hit_radius):
			continue
		if v.length() > 0.001 and absf(dir.angle_to(v.normalized())) > half_arc:
			continue
		var dealt := int(round(dmg))
		if "bite_mark" in e:
			e.bite_mark = true
		e.take_damage(dealt, global_position)
		eaten += dealt
	if is_instance_valid(_caster):
		var leech := float(data.get("leech", 0.3))
		if eaten > 0:
			_caster.heal(int(round(float(eaten) * leech)))
		_caster.give_iframes(0.3)
	life = 0.55

## Swept test: the bolt moves fast enough that a frame step (20-40px on a phone)
## can clear a monster's hit radius entirely, so sample the SEGMENT the head just
## crossed, not the point it landed on. This is what stops a fireball tunnelling
## straight through a body without ever registering the hit.
func _bolt_hits() -> void:
	var a := _prev
	var b := global_position
	for e in get_tree().get_nodes_in_group("enemies"):
		var id := e.get_instance_id()
		if _hit.has(id):
			continue
		if _seg_point_dist(e.global_position, a, b) <= float(e.hit_radius) + 12.0:
			_hit[id] = true
			e.take_damage(int(round(dmg)), global_position - dir * 6.0)
			_pierce -= 1
			if _pierce <= 0:
				return

## Shortest distance from point `p` to the segment a->b.
func _seg_point_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.000001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)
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
		"bite":
			var length := float(data.get("length", 82.0))
			var half := deg_to_rad(float(data.get("arc_deg", 100.0)) * 0.5)
			var spread := half * (0.55 + 0.45 * clampf(_t / 0.2, 0.0, 1.0))
			draw_line(Vector2.ZERO, dir.rotated(-spread) * length, Color(color.r, color.g, color.b, a), 7.0)
			draw_line(Vector2.ZERO, dir.rotated(spread) * length, Color(color.r, color.g, color.b, a), 7.0)
			draw_arc(Vector2.ZERO, length * 0.6, -spread, spread, 20, Color(1.0, 0.95, 0.9, a * 0.8), 2.5)
			draw_circle(Vector2.ZERO, 6.0 + 8.0 * clampf(_t / 0.15, 0.0, 1.0), Color(color.r, color.g, color.b, a * 0.5))
		"maw":
			var length := float(data.get("length", 150.0))
			var half := deg_to_rad(float(data.get("arc_deg", 140.0)) * 0.5)
			var open := clampf(_t / 0.16, 0.0, 1.0) * (1.0 - clampf((_t - 0.32) / 0.22, 0.0, 1.0))
			var spread := half * (0.3 + 0.7 * open)
			var jaw_l := dir.rotated(-spread)
			var jaw_r := dir.rotated(spread)
			# dark throat swallowing the light
			draw_arc(Vector2.ZERO, length * 0.55, -spread, spread, 30, Color(0.1, 0.02, 0.06, a * 0.9), length * 0.42)
			# bone jaws
			draw_line(Vector2.ZERO, jaw_l * length, Color(0.96, 0.92, 0.84, a), 10.0)
			draw_line(Vector2.ZERO, jaw_r * length, Color(0.96, 0.92, 0.84, a), 10.0)
			# teeth raking inward along both jaws
			var teeth := 8
			var tooth_n := jaw_l.orthogonal() * (7.0 * open + 2.0)
			for i in range(1, teeth + 1):
				var f := float(i) / float(teeth + 1)
				var tl := jaw_l * (length * f)
				var tr := jaw_r * (length * f)
				draw_line(tl, tl + tooth_n, Color(1.0, 0.98, 0.9, a), 3.0)
				draw_line(tr, tr - tooth_n, Color(1.0, 0.98, 0.9, a), 3.0)
			# hot glow deep in the throat
			draw_circle(dir * (length * 0.3), 8.0 + 16.0 * open, Color(color.r, color.g, color.b, a * 0.55))
			draw_circle(dir * (length * 0.3), 4.0 + 8.0 * open, Color(1.0, 0.9, 0.7, a * 0.85))
		"nova", "heal", "buff", "blink":
			var r := radius * (0.4 + 0.6 * clampf(_t / 0.28, 0.0, 1.0))
			if kind != "nova":
				r = 96.0 * clampf(_t / 0.3, 0.0, 1.0)
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(color.r, color.g, color.b, a), 6.0)
			draw_circle(Vector2.ZERO, r * 0.35, Color(color.r, color.g, color.b, a * 0.25))
