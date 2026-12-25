extends Control
## THE RADAR: a corner map of the floor.
## The arena is open, so the radar is not a wall map - it is a threat map:
## you (white), your party (cyan), trash (red), the Gatekeeper (gold, pulsing),
## and the loot you have not picked up yet (amber).

var extent := 1100.0           ## half-width of the arena in world units; the game tracks it per floor
const PAD := 2.0

var player: Node2D = null
var boss: Node2D = null
var gate_open := false
var exits: Array = []      # floor pads, set by the game each frame
var hint_dir := Vector2.ZERO   # direction of the nearest stair you have not found
var hint_on := false           # only while the descent window is burning down
var _pulse := 0.0

func _ready() -> void:
    custom_minimum_size = Vector2(168, 168)
    size = Vector2(168, 168)
    mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
    _pulse = fmod(_pulse + delta, 1.6)
    queue_redraw()

func _to_map(world: Vector2) -> Vector2:
    var half := size * 0.5
    var r := half.x - PAD
    return half + Vector2(
    	clampf(world.x / extent, -1.0, 1.0) * r,
    	clampf(world.y / extent, -1.0, 1.0) * r)

func _dot(at: Vector2, r: float, c: Color) -> void:
    draw_circle(at, r, c)

func _draw() -> void:
    var half := size * 0.5
    var r := half.x - PAD

    draw_circle(half, r + 3.0, Color(0.07, 0.08, 0.11, 0.88))
    var ring := Color(0.30, 0.52, 0.56, 0.95)
    if gate_open:
        ring = Color(0.45, 0.95, 0.62, 0.55 + 0.45 * absf(sin(_pulse * 3.0)))
    draw_arc(half, r + 2.0, 0.0, TAU, 48, ring, 1.4 if gate_open else 1.2, true)
    draw_arc(half, r * 0.55, 0.0, TAU, 32, Color(0.16, 0.18, 0.22, 0.8), 1.0, true)
    draw_line(Vector2(half.x - r, half.y), Vector2(half.x + r, half.y), Color(0.14, 0.16, 0.2, 0.55), 1.0)
    draw_line(Vector2(half.x, half.y - r), Vector2(half.x, half.y + r), Color(0.14, 0.16, 0.2, 0.55), 1.0)

    if not is_instance_valid(player):
        player = get_tree().get_first_node_in_group("player")

    for l in get_tree().get_nodes_in_group("loot"):
        if l is Node2D and is_instance_valid(l):
            _dot(_to_map(l.global_position), 1.6, Color(1.0, 0.78, 0.2, 0.75))

    for e in get_tree().get_nodes_in_group("enemies"):
        if not (e is Node2D) or not is_instance_valid(e):
            continue
        var is_boss: bool = e.get("is_boss") == true
        if is_boss:
            var at := _to_map(e.global_position)
            var t := _pulse / 1.6
            draw_arc(at, 4.0 + 6.0 * t, 0.0, TAU, 24, Color(1.0, 0.78, 0.2, 0.75 * (1.0 - t)), 1.5, true)
            _dot(at, 4.2, Color(1.0, 0.82, 0.25))
        else:
            _dot(_to_map(e.global_position), 2.4, Color(0.95, 0.32, 0.3, 0.9))

    ## the last-minute bearing: while the window burns, a stair you have never stood
    ## near pulls a dim chevron at the rim. Which way - never how far.
    if hint_on and hint_dir.length() > 0.001:
        var dir := hint_dir.normalized()
        var per := Vector2(-dir.y, dir.x)
        var base := half + dir * (r + 1.5)
        var glow := Color(0.45, 0.95, 0.62, 0.30 + 0.40 * absf(sin(_pulse * 3.4)))
        draw_line(base - dir * 3.0 + per * 3.4, base + dir * 4.5, glow, 1.7, true)
        draw_line(base - dir * 3.0 - per * 3.4, base + dir * 4.5, glow, 1.7, true)

    ## ways down: filled = ready, hollow = locked, diamond = the main stair
    for ex in exits:
        if not bool(ex.get("found", false)):
            continue
        var at: Vector2 = _to_map(ex["pos"])
        var ready: bool = bool(ex.get("ready", false))
        var c: Color = Color(0.45, 0.95, 0.62, 0.95) if ready else Color(1.0, 0.76, 0.26, 0.85)
        if bool(ex.get("main", false)):
            draw_rect(Rect2(at - Vector2(2.6, 2.6), Vector2(5.2, 5.2)), c, false, 1.3)
        elif ready:
            _dot(at, 2.6, c)
        else:
            draw_arc(at, 2.4, 0.0, TAU, 12, c, 1.2, true)

    if is_instance_valid(player):
        var me := _to_map(player.global_position)
        var face: Vector2 = player.get("facing") if player.get("facing") != null else Vector2.UP
        draw_line(me, me + face.normalized() * 7.0, Color(1, 1, 1, 0.9), 1.5)
        _dot(me, 3.4, Color(1, 1, 1))

    for p in get_tree().get_nodes_in_group("party_hero"):
        if p is Node2D and is_instance_valid(p):
            _dot(_to_map(p.global_position), 2.6, Color(0.45, 0.85, 0.85, 0.95))
