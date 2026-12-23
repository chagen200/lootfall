extends Control
## A drawn status bar: rounded track, gradient fill, a lagging "ghost" trail that
## shows the bite you just took, segment notches, a gloss sweep along the top, and
## a low-health pulse. Draws everything itself so the whole HUD shares one look -
## ColorRects could never round a corner or fade a fill.

var frac := 1.0               # what the bar should read
var ghost := 1.0              # trails frac; catches up slowly so damage is visible
var tint := Color(0.42, 0.86, 0.5)
var track := Color(0.055, 0.06, 0.08, 0.92)
var edge := Color(0.34, 0.38, 0.48, 0.85)
var segments := 10            # notch count; 0 = smooth bar
var pulse := true             # flash when nearly empty
var shine := true             # a slow sheen crosses the fill so the bar feels alive
var label_text := ""
var label_px := 14
var _t := 0.0
var _fill_box: StyleBoxFlat
var _track_box: StyleBoxFlat
var _box_size := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)

func set_frac(v: float) -> void:
	frac = clampf(v, 0.0, 1.0)
	if ghost < frac:
		ghost = frac                  # healing snaps the trail forward
	queue_redraw()

## The bar only redraws when something moves, so a label set once would never appear.
func set_label(t: String) -> void:
	if label_text == t:
		return
	label_text = t
	queue_redraw()

## Health colour ramp: green while healthy, amber when it starts to matter, deep red
## under a third. Saturation drops as it empties so the bar reads urgent, not pretty.
static func health_tint(v: float) -> Color:
	if v > 0.65:
		return Color(0.30, 0.86, 0.44)
	if v > 0.35:
		var k: float = (0.65 - v) / 0.30
		return Color(0.30, 0.86, 0.44).lerp(Color(0.96, 0.78, 0.26), k)
	var k2: float = clampf((0.35 - v) / 0.35, 0.0, 1.0)
	return Color(0.96, 0.78, 0.26).lerp(Color(0.92, 0.24, 0.24), k2)

func _process(delta: float) -> void:
	_t += delta
	var before := ghost
	ghost = move_toward(ghost, frac, delta * 0.8)
	if pulse and frac < 0.3:
		queue_redraw()
	elif shine:
		queue_redraw()          # the sheen moves every frame; the bar is tiny, so it's cheap
	elif before != ghost or absf(before - ghost) > 0.0005:
		queue_redraw()

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 4.0 or h < 4.0:
		return
	var r: float = h * 0.5

	if _box_size != size:
		_box_size = size
		_track_box = _round(track, edge, 1, r)
		_fill_box = _round(tint, tint, 0, r)

	# track
	draw_style_box(_track_box, Rect2(Vector2.ZERO, size))

	# the ghost: where your health was a heartbeat ago
	var gw: float = w * ghost
	if gw > 1.0:
		var ghost_col := Color(0.95, 0.42, 0.36, 0.42 + 0.22 * absf(sin(_t * 3.0)) if frac < 0.35 else 0.30)
		draw_rect(Rect2(Vector2(r * 0.4, h * 0.18), Vector2(maxf(0.0, gw - r * 0.8), h * 0.64)), ghost_col)

	# fill, tinted by how much is left. Gouraud-shaded so the bar reads glass, not paint.
	var fw: float = w * frac
	if fw > 2.0:
		var col := tint if frac >= 0.999 else health_tint(frac)
		var fw2: float = maxf(fw, h)      # tiny amounts still draw a readable cap
		_grad_round(Rect2(Vector2.ZERO, Vector2(fw2, h)), r, col.lightened(0.38), col.darkened(0.34))
		# gloss: the top third catches light, so the bar looks like glass and not paint
		var gloss := Rect2(Vector2(r * 0.5, h * 0.14), Vector2(maxf(0.0, fw - r), h * 0.26))
		draw_rect(gloss, Color(1, 1, 1, 0.20))
		# a hard bright rim rides the very top of the fill
		draw_rect(Rect2(Vector2(r * 0.45, h * 0.09), Vector2(maxf(0.0, fw - r * 0.9), h * 0.09)), Color(1, 1, 1, 0.30))
		# ember line along the bottom edge of the fill
		draw_rect(Rect2(Vector2(r * 0.5, h * 0.80), Vector2(maxf(0.0, fw - r), h * 0.14)), Color(0, 0, 0, 0.26))
		# a slow sheen crossing the fill. Inset past the caps so it never spills onto the track.
		if shine and fw > h * 2.0:
			var ph: float = fmod(_t, 4.2) / 4.2
			var cx: float = lerpf(-0.15, 1.15, ph) * w
			var lo: float = maxf(h, 2.0)
			var hi: float = fw - lo
			if hi > lo and cx > lo and cx < hi:
				var a: float = 0.20 * (1.0 - absf(ph - 0.5) * 1.4)
				if a > 0.0:
					var q := PackedVector2Array([
						Vector2(cx - h * 0.45, 0.0), Vector2(cx + h * 0.45, 0.0),
						Vector2(cx + h * 1.05, h), Vector2(cx + h * 0.15, h)])
					draw_colored_polygon(q, Color(1, 1, 1, a))

	# notches, so a glance reads "six of ten chunks" without counting pixels
	if segments > 0:
		for i in range(1, segments):
			var x: float = w * float(i) / float(segments)
			draw_line(Vector2(x, h * 0.22), Vector2(x, h * 0.78), Color(0.02, 0.02, 0.04, 0.42), 1.0)

	# low health: the whole frame breathes
	if pulse and frac < 0.3:
		var a: float = 0.22 + 0.28 * absf(sin(_t * 5.2))
		var box := _round(Color(0, 0, 0, 0), Color(1.0, 0.30, 0.26, a), 2, r)
		draw_style_box(box, Rect2(Vector2.ZERO, size))

	if label_text != "":
		var f: Font = get_theme_font("font")
		var fs: Font = get_theme_font("font") if f == null else f
		var tw: float = fs.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, label_px).x
		var base := Vector2(w * 0.5 - tw * 0.5, h * 0.5 + label_px * 0.36)
		draw_string(fs, base + Vector2(1, 1), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, label_px, Color(0, 0, 0, 0.75))
		draw_string(fs, base, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, label_px, Color(0.94, 0.96, 1.0, 0.96))

## A rounded rect shaded top-to-bottom. draw_polygon takes a colour per vertex, which
## is the one cheap way to get a real vertical gradient out of CanvasItem.draw_*().
func _grad_round(rect: Rect2, r: float, top: Color, bot: Color, steps: int = 3) -> void:
	var rr: float = minf(r, minf(rect.size.x, rect.size.y) * 0.5)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var corners := [
		[Vector2(rect.position.x + rect.size.x - rr, rect.position.y + rr), -PI * 0.5, 0.0],
		[Vector2(rect.position.x + rect.size.x - rr, rect.position.y + rect.size.y - rr), 0.0, PI * 0.5],
		[Vector2(rect.position.x + rr, rect.position.y + rect.size.y - rr), PI * 0.5, PI],
		[Vector2(rect.position.x + rr, rect.position.y + rr), PI, PI * 1.5],
	]
	for c in corners:
		var mid: Vector2 = c[0]
		var a0: float = c[1]
		var a1: float = c[2]
		for i in range(steps + 1):
			var ang: float = lerpf(a0, a1, float(i) / float(steps))
			pts.append(mid + Vector2(cos(ang), sin(ang)) * rr)
	for p in pts:
		var t: float = clampf((p.y - rect.position.y) / maxf(1.0, rect.size.y), 0.0, 1.0)
		cols.append(top.lerp(bot, t))
	draw_polygon(pts, cols)

static func _round(bg: Color, border: Color, bw: int, r: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(int(maxf(2.0, r)))
	sb.anti_aliasing = true
	return sb
