extends Control
## The quest arrow: one small chevron pinned to the screen edge, pointing at whatever
## this floor is actually asking for - a scattered objective during the first dive,
## otherwise the nearest way down you have already found.
##
## It can only point at things the crawler KNOWS about. An unfound exit has no arrow:
## hunting the dark for stairs is the floor's whole job, and a permanent pointer to
## the door would quietly delete that. When the target is already on screen the
## chevron turns into a soft ring around it instead, so you can see where to walk.

const SIZE := 104.0
const ACCENT := Color(0.98, 0.78, 0.36)
const COOL := Color(0.62, 0.86, 1.0)

var angle := 0.0                 # radians in screen space, 0 = east
var caption := ""                # "WAY DOWN", "PARCEL", ...
var detail := ""                 # "84m"
var on_screen := false           # target already visible: ring, don't point
var tint := ACCENT
var enabled := true

var _t := 0.0
var _fade := 0.0

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    size = Vector2(SIZE, SIZE)
    set_process(true)

func clear() -> void:
    caption = ""
    detail = ""

func _process(delta: float) -> void:
    _t += delta
    var want: float = 1.0 if (enabled and caption != "") else 0.0
    _fade = move_toward(_fade, want, delta * 5.0)
    modulate.a = _fade * 0.98
    visible = _fade > 0.01
    if visible:
        queue_redraw()

func _draw() -> void:
    if caption == "":
        return
    var c: Vector2 = size * 0.5
    var pulse: float = 0.82 + 0.18 * sin(_t * 3.4)
    var col: Color = tint

    if on_screen:
        # a ring around the thing itself; two rings so it reads as a lock-on
        draw_arc(c, 24.0, 0.0, TAU, 40, Color(col, 0.80), 2.0, true)
        draw_arc(c, 24.0 + 5.0 * pulse, 0.0, TAU, 40, Color(col, 0.28), 1.5, true)
        draw_circle(c, 2.6, Color(col, 0.95))
    else:
        # chevron with a soft glow: (28,0) tip, notched tail so it reads as an arrow
        var body := PackedVector2Array([
            Vector2(30, 0), Vector2(-10, -23), Vector2(-1, 0), Vector2(-10, 23)])
        draw_set_transform(c, angle, Vector2.ONE)
        draw_colored_polygon(body, Color(col, 0.16 * pulse))              # glow
        var big := PackedVector2Array()
        for v in body:
            big.append(v * 1.35)
        draw_colored_polygon(big, Color(col, 0.07 * pulse))
        draw_colored_polygon(body, Color(col, 0.92))
        draw_polyline(PackedVector2Array([body[0], body[1], body[2], body[3], body[0]]),
            Color(0.06, 0.06, 0.09, 0.85), 1.6, true)
        draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

    # caption + distance, centred under the chevron
    var f: Font = get_theme_default_font()
    var cap_y: float = c.y + 40.0
    if caption != "":
        draw_string(f, Vector2(c.x - 52, cap_y), caption, HORIZONTAL_ALIGNMENT_CENTER, 104, 12,
            Color(0.10, 0.10, 0.13, 0.9))
        draw_string(f, Vector2(c.x - 51, cap_y - 1), caption, HORIZONTAL_ALIGNMENT_CENTER, 104, 12,
            Color(col, 0.98))
    if detail != "":
        draw_string(f, Vector2(c.x - 52, cap_y + 15), detail, HORIZONTAL_ALIGNMENT_CENTER, 104, 12,
            Color(0.10, 0.10, 0.13, 0.9))
        draw_string(f, Vector2(c.x - 51, cap_y + 14), detail, HORIZONTAL_ALIGNMENT_CENTER, 104, 12,
            Color(0.90, 0.92, 0.98, 0.92))
