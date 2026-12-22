extends CharacterBody2D
## Arcade action hero (decided combat model): top-down 8-way move, a facing-based
## attack that resolves against the "enemies" group, dash with i-frames, and the
## three weapon families — guns / swords / magic. Rendering + input feel come
## later; this file is the LOGIC the combat slice must get right.

signal died
signal health_changed(current: int, maximum: int)

const FAMILY_STATS := {
	"sword": {"range": 46.0, "arc_deg": 110.0, "damage": 12, "cooldown": 0.32},
	"gun":   {"range": 260.0, "arc_deg": 18.0,  "damage": 9,  "cooldown": 0.22},
	"magic": {"range": 90.0,  "arc_deg": 360.0, "damage": 7,  "cooldown": 0.50},
}

var speed := 240.0
var max_health := 100
var health := 100
var weapon_family := "sword"
var facing := Vector2.RIGHT
var invuln := false

var _attack_cd := 0.0
var _dash_cd := 0.0
var _dash_time := 0.0
var _dash_dir := Vector2.ZERO
var _iframes := 0.0

func _physics_process(delta: float) -> void:
	_attack_cd = max(0.0, _attack_cd - delta)
	_dash_cd = max(0.0, _dash_cd - delta)
	_iframes = max(0.0, _iframes - delta)
	invuln = _iframes > 0.0

	var dir := Vector2.ZERO
	if Input.is_action_pressed("ui_left"): dir.x -= 1
	if Input.is_action_pressed("ui_right"): dir.x += 1
	if Input.is_action_pressed("ui_up"): dir.y -= 1
	if Input.is_action_pressed("ui_down"): dir.y += 1
	if dir != Vector2.ZERO:
		facing = dir.normalized()

	if _dash_time > 0.0:
		_dash_time = max(0.0, _dash_time - delta)
		velocity = _dash_dir * speed * 2.6
	else:
		velocity = dir.normalized() * speed
	move_and_slide()

## Fire the current weapon. Returns how many enemies were hit. Respects cooldown.
func attack() -> int:
	if _attack_cd > 0.0:
		return 0
	var s: Dictionary = FAMILY_STATS[weapon_family]
	_attack_cd = float(s["cooldown"])
	var hits := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if attack_hits(e.global_position, e.hit_radius):
			e.take_damage(int(s["damage"]), global_position)
			hits += 1
	return hits

## Pure geometry: is a target inside this weapon's range + facing arc?
func attack_hits(target: Vector2, target_radius: float) -> bool:
	var s: Dictionary = FAMILY_STATS[weapon_family]
	var to := target - global_position
	var dist := to.length()
	if dist > float(s["range"]) + target_radius:
		return false
	if dist <= 0.001:
		return true
	var ang := absf(rad_to_deg(facing.angle_to(to)))
	return ang <= float(s["arc_deg"]) * 0.5

func dash() -> bool:
	if _dash_cd > 0.0 or _dash_time > 0.0:
		return false
	_dash_cd = 0.9
	_dash_time = 0.16
	_iframes = maxf(_iframes, 0.28)
	invuln = _iframes > 0.0
	_dash_dir = facing
	return true

func take_damage(amount: int, _from: Vector2 = Vector2.ZERO) -> void:
	if invuln:
		return
	health = max(0, health - amount)
	_iframes = 0.6
	invuln = true
	health_changed.emit(health, max_health)
	if health == 0:
		died.emit()
