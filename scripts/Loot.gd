extends Node2D
## A dropped gold pouch. Magnets toward the nearest player and is banked by pickup.
## Carried gold is NOT yours until you extract (DESIGN.md keepability rule).

signal collected(value: int)

var value := 1
var magnet_range := 165.0
var pick_range := 22.0

var _t := 0.0
var _done := false
var _target = null

func _ready() -> void:
    add_to_group("loot")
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
            var pull := 260.0 + (magnet_range - dist) * 2.2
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
    if Juice != null:
        Juice.ring(get_parent(), global_position, Color(1.0, 0.83, 0.28), 30.0, 0.35, 2.0)
    collected.emit(value)
    queue_free()

func _draw() -> void:
    var s := 6.0 + sin(_t * 5.0) * 1.5
    draw_circle(Vector2.ZERO, s * 1.9, Color(1.0, 0.78, 0.2, 0.16))
    draw_colored_polygon(PackedVector2Array([
        Vector2(0.0, -s), Vector2(s * 0.72, 0.0), Vector2(0.0, s), Vector2(-s * 0.72, 0.0)
    ]), Color(1.0, 0.83, 0.28))
