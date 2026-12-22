extends CharacterBody2D
## Minimal enemy for the combat slice — has health, takes knockback damage, dies.
## Pathing / AI / attack patterns come later. Lives in the "enemies" group so the
## player's attack resolves against it.

signal died

var max_health := 30
var health := 30
var hit_radius := 14.0
var knockback := 260.0

var _kb := Vector2.ZERO

func _ready() -> void:
	add_to_group("enemies")

func _physics_process(delta: float) -> void:
	_kb = _kb.move_toward(Vector2.ZERO, 900.0 * delta)
	velocity = _kb
	move_and_slide()

func take_damage(amount: int, from: Vector2 = Vector2.ZERO) -> void:
	if health == 0:
		return
	health = max(0, health - amount)
	if from != global_position:
		_kb = (global_position - from).normalized() * knockback
	if health == 0:
		died.emit()
		queue_free()
