extends Control
## A framed ability chip: rounded plate, tinted rim, a radial cooldown wedge that
## sweeps away as the skill comes back, and the key glyph in a small badge. The old
## HUD printed "[F] Bulwark Slam 3.2s" as raw text on the floor of the screen; a chip
## says the same thing in a glance and in a fixed, tiny footprint.

var key_label := "F"
var ability_name := ""
var cd := 0.0
var cd_max := 1.0
var tint := Color(0.55, 0.72, 1.0)
var _t := 0.0
var _ready_box: StyleBoxFlat
var _cool_box: StyleBoxFlat
var _box_dirty := true

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)

func set_cd(v: float, total: float) -> void:
	cd = maxf(0.0, v)
	if total > 0.0:
		cd_max = total
	queue_redraw()

func _process(delta: float) -> void:
	_t += delta
	if cd > 0.0:
		cd = maxf(0.0, cd - delta)
		queue_redraw()
	elif tint != null and absf(sin(_t * 1.6)) > 0.0 and ready_glow():
		queue_redraw()             # only while the ready halo is animating

func ready_glow() -> bool:
	return cd <= 0.0

func _draw() -> void:
	var s: float = minf(size.x, size.y)
	if s < 8.0:
		return
	var r := 9.0
	if _box_dirty:
		_box_dirty = false
		_ready_box = _mk(Color(0.07, 0.085, 0.12, 0.92), tint, 2, r)
		_cool_box = _mk(Color(0.05, 0.055, 0.075, 0.92), Color(tint.r * 0.45, tint.g * 0.45, tint.b * 0.45, 0.9), 2, r)
	draw_style_box(_ready_box if cd <= 0.0 else _cool_box, Rect2(Vector2.ZERO, Vector2(s, s)))

	# ready halo: a slow breath around the rim so a live ability pulls the eye
	if cd <= 0.0:
		var a: float = 0.16 + 0.12 * absf(sin(_t * 1.6))
		draw_style_box(_mk(Color(0, 0, 0, 0), Color(tint.r, tint.g, tint.b, a), 3, r + 1.0), Rect2(Vector2(-2, -2), Vector2(s + 4, s + 4)))

	# cooldown: a dark wedge covering the part still cooling, sweeping clockwise
	if cd > 0.0 and cd_max > 0.0:
		var f: float = clampf(cd / cd_max, 0.0, 1.0)
		var steps := 28
		var pts := PackedVector2Array()
		var c := Vector2(s * 0.5, s * 0.5)
		pts.append(c)
		var start := -PI * 0.5
		var span := TAU * f
		for i in range(steps + 1):
			var ang := start + span * float(i) / float(steps)
			pts.append(c + Vector2(cos(ang), sin(ang)) * (s * 0.62))
		draw_colored_polygon(pts, Color(0.02, 0.02, 0.04, 0.62))

	# the ability's mark: its initials, big and centred
	var font: Font = get_theme_font("font")
	if font != null and ability_name != "":
		var mark := _initials(ability_name)
		var tw: float = font.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		var base := Vector2(s * 0.5 - tw * 0.5, s * 0.5 + 7.0)
		draw_string(font, base + Vector2(1, 1), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0, 0, 0, 0.8))
		draw_string(font, base, mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.96, 0.97, 1.0, 0.95) if cd <= 0.0 else Color(0.7, 0.72, 0.8, 0.9))

	# key badge, bottom-right corner
	var bc := Vector2(s - 10.0, s - 10.0)
	draw_circle(bc, 8.0, Color(0.10, 0.11, 0.15, 0.95))
	draw_arc(bc, 8.0, 0.0, TAU, 18, Color(tint.r, tint.g, tint.b, 0.85), 1.4)
	if font != null:
		var kw: float = font.get_string_size(key_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(font, bc + Vector2(-kw * 0.5, 4.0), key_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.93, 0.95, 1.0, 0.95))

	# seconds left, small, under the mark
	if cd > 0.0 and font != null:
		var secs := "%.0f" % ceil(cd)
		var sw: float = font.get_string_size(secs, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(font, Vector2(s * 0.5 - sw * 0.5, s - 12.0), secs, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.86, 0.5, 0.95))

static func _initials(n: String) -> String:
	var parts := n.split(" ", false)
	if parts.size() >= 2:
		return String(parts[0]).substr(0, 1) + String(parts[1]).substr(0, 1)
	return n.substr(0, 2).to_upper()

static func _mk(bg: Color, border: Color, bw: int, r: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(int(r))
	return sb
