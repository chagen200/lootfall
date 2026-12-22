extends CharacterBody2D
## Trash enemy: chases the player, touches for damage, takes knockback, dies.
## Deliberately EASY (gradient: only elites, bosses and other players threaten).
## Lives in the "enemies" group so the player's attack resolves against it.

signal died

var max_health := 30
var health := 30
var hit_radius := 14.0
var knockback := 260.0
var speed := 86.0
var touch_damage := 8
var touch_range := 24.0
var touch_cd := 0.75
var is_boss := false
var stun_time := 0.0

var _kb := Vector2.ZERO
var _touch := 0.0
var _flash := 0.0
var _target = null

func _ready() -> void:
    add_to_group("enemies")

func _physics_process(delta: float) -> void:
    _kb = _kb.move_toward(Vector2.ZERO, 900.0 * delta)
    _touch = max(0.0, _touch - delta)
    _flash = max(0.0, _flash - delta)
    stun_time = max(0.0, stun_time - delta)
    modulate = Color(2.4, 0.6, 0.6) if _flash > 0.0 else Color.WHITE

    if not is_instance_valid(_target):
        _target = _find_player()
    var push: Vector2 = chase_dir() * speed if stun_time <= 0.0 else Vector2.ZERO
    velocity = push + _kb
    if stun_time <= 0.0:
        _try_touch()
    move_and_slide()
    queue_redraw()

## Pure: unit vector toward the current target (zero if none). Testable headless.
func chase_dir() -> Vector2:
    if not is_instance_valid(_target):
        return Vector2.ZERO
    var to: Vector2 = _target.global_position - global_position
    if to.length() <= 1.0:
        return Vector2.ZERO
    return to.normalized()

## Contact damage. Returns true if it landed this frame.
func _try_touch() -> bool:
    if _touch > 0.0 or not is_instance_valid(_target):
        return false
    if global_position.distance_to(_target.global_position) > touch_range:
        return false
    _touch = touch_cd
    if _target.has_method("take_damage"):
        _target.take_damage(touch_damage, global_position)
        return true
    return false

## Stagger (Pocket Sand and friends): stand still, can't touch, keeps knockback.
func stun(t: float) -> void:
    stun_time = maxf(stun_time, t)

func _find_player() -> Node:
    var ps := get_tree().get_nodes_in_group("player")
    return ps[0] if ps.size() > 0 else null

func take_damage(amount: int, from: Vector2 = Vector2.ZERO) -> void:
    if health == 0:
        return
    health = max(0, health - amount)
    _flash = 0.12
    if from != global_position:
        var kb_scale := 0.4 if is_boss else 1.0
        _kb = (global_position - from).normalized() * knockback * kb_scale
    if health == 0:
        died.emit()
        queue_free()

func _draw() -> void:
    if is_boss:
        draw_circle(Vector2.ZERO, 22.0, Color(0.55, 0.12, 0.2))
        draw_circle(Vector2.ZERO, 14.0, Color(0.85, 0.25, 0.25))
    else:
        draw_circle(Vector2.ZERO, 12.0, Color(0.72, 0.24, 0.28))
    draw_circle(chase_dir() * 5.0, 3.0, Color(1, 0.9, 0.4))
