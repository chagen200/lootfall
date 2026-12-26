extends Node2D
const FX = preload("res://scripts/SparkleFX.gd")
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
    var col := Color(1.0, 0.83, 0.28) if value < 8 else (Color(0.4, 0.8, 1.0) if value < 20 else Color(0.9, 0.45, 1.0))
    var target_pos: Vector2 = _target.global_position if is_instance_valid(_target) else global_position
    if Juice != null:
        Juice.ring(get_parent(), global_position, col, 30.0, 0.35, 2.0)
        Juice.loot_fountain(get_parent(), global_position, col, 7)
        if is_instance_valid(_target):
            Juice.magnet_streak(get_parent(), global_position, target_pos, col)
    FX.burst(get_parent(), global_position, "fx/coins", 0.8, 0.4, Color.WHITE)
    collected.emit(value)
    queue_free()

func _draw() -> void:
    # spawn pop: the pouch leaps into the world instead of appearing at full size
    var pop := clampf(_t / 0.18, 0.0, 1.0)
    pop = 1.0 - pow(1.0 - pop, 3.0)
    var big := 1.0 if value < 8 else (1.22 if value < 20 else 1.45)
    var s := (6.0 + sin(_t * 5.0) * 1.5) * pop * big
    var bob := sin(_t * 4.2) * 1.6 * pop
    # a soft pool of shadow keeps the drop sitting on the floor rather than floating
    draw_set_transform(Vector2(0.0, 7.0), 0.0, Vector2(1.0, 0.42))
    draw_circle(Vector2.ZERO, s * 1.5, Color(0.0, 0.0, 0.0, 0.28))
    draw_set_transform(Vector2(0.0, bob), 0.0, Vector2.ONE)
    draw_circle(Vector2.ZERO, s * 1.9, Color(1.0, 0.78, 0.2, 0.16))
    draw_colored_polygon(PackedVector2Array([
        Vector2(0.0, -s), Vector2(s * 0.72, 0.0), Vector2(0.0, s), Vector2(-s * 0.72, 0.0)
    ]), Color(1.0, 0.83, 0.28))
    # a hot inner facet so the coin has a lit side, not a flat diamond
    draw_colored_polygon(PackedVector2Array([
        Vector2(0.0, -s * 0.62), Vector2(s * 0.34, 0.0), Vector2(0.0, s * 0.16), Vector2(-s * 0.34, 0.0)
    ]), Color(1.0, 0.96, 0.72))
    # glint: a four-point star that flashes on a slow period, so a floor full of
    # drops twinkles instead of pulsing in unison
    var ph: float = fmod(_t + float(get_instance_id() % 97) * 0.05, 1.7) / 1.7
    if ph < 0.34:
        var g := sin(ph / 0.34 * PI)
        var arm: float = s * (0.9 + 1.5 * g)
        var col := Color(1.0, 1.0, 0.94, 0.85 * g)
        draw_line(Vector2(-arm, -s * 1.1), Vector2(arm, -s * 1.1), col, 1.6)
        draw_line(Vector2(0.0, -s * 1.1 - arm), Vector2(0.0, -s * 1.1 + arm), col, 1.6)
