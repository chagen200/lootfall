extends CanvasLayer
## The Look - cosmetic customization, opened from the lobby with C.
## Four paintable slots, eight named colours each, live preview painted by the
## exact same function the hero uses in-world (Looks.draw_hero). Nothing here
## costs gold or changes a stat: cosmetics are self-expression, never power.

const LooksData := preload("res://scripts/Looks.gd")

signal closed

var _sel := 0
var _look: Dictionary = {}
var _rows: Array[Label] = []
var _names: Array[Label] = []
var _swatches: Control
var _scale_box: Control
var _preview: Control
var _detail: Label
var _head: Label
var _locked_lbl: Label

func _ready() -> void:
	layer = 27
	add_to_group("menu_open")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_look = LooksData.sanitize(GameState.look, _unlocked())
	_build()
	_refresh()
	# earn something while the sheet is open and the swatch row lights up live
	Achievements.achievement_unlocked.connect(func(_id, _nm, _ap): _on_unlock())

## Achievements the save owns - the gate for locked palette entries.
func _unlocked() -> Array:
	return GameState.achievements

func _on_unlock() -> void:
	_look = LooksData.sanitize(_look, _unlocked())
	_refresh()
	if is_instance_valid(_swatches):
		_swatches.queue_redraw()

func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.035, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)

	var panel := Panel.new()
	panel.position = Vector2(84, 40)
	panel.size = Vector2(1112, 626)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.055, 0.07, 1.0)
	sb.border_color = Color(0.42, 0.34, 0.20, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	root.add_child(panel)

	var head := _mk(Vector2(26, 16), Vector2(760, 40), 30, Color(1.0, 0.85, 0.45))
	head.text = "THE LOOK  -  dress the corpse"
	panel.add_child(head)

	_head = _mk(Vector2(700, 22), Vector2(386, 32), 18, Color(0.75, 0.85, 0.6))
	_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel.add_child(_head)

	var sub := _mk(Vector2(26, 60), Vector2(1060, 24), 16, Color(0.55, 0.55, 0.62))
	sub.text = "Free forever. No stat hides in here - this is what the other players see."
	panel.add_child(sub)

	for i in LooksData.SLOTS.size():
		var slot := String(LooksData.SLOTS[i])
		var y := 104 + i * 64
		var l := _mk(Vector2(26, y), Vector2(360, 30), 21, Color(0.88, 0.88, 0.92))
		_rows.append(l)
		panel.add_child(l)
		var n := _mk(Vector2(26, y + 32), Vector2(400, 24), 15, Color(0.5, 0.5, 0.58))
		n.text = String(LooksData.SLOT_HINT[slot])
		_names.append(n)
		panel.add_child(n)

	# the silhouette row sits under the four colours: one more entry in the same
	# list, so W/S walks straight past it
	var sy: int = 104 + LooksData.SLOTS.size() * 64
	var sl := _mk(Vector2(26, sy), Vector2(380, 30), 21, Color(0.88, 0.88, 0.92))
	_rows.append(sl)
	panel.add_child(sl)
	var sn := _mk(Vector2(26, sy + 32), Vector2(420, 24), 15, Color(0.5, 0.5, 0.58))
	sn.text = "the shape you wear - colour rides on top of it"
	_names.append(sn)
	panel.add_child(sn)

	# preview + swatches share one painter
	_preview = Control.new()
	_preview.position = Vector2(470, 100)
	_preview.size = Vector2(618, 340)
	_preview.draw.connect(_draw_preview)
	panel.add_child(_preview)

	_swatches = Control.new()
	_swatches.position = Vector2(470, 446)
	_swatches.size = Vector2(618, 46)
	_swatches.draw.connect(_draw_swatches)
	panel.add_child(_swatches)

	# the earned end of the palette: what is still locked on this slot, and why
	_locked_lbl = _mk(Vector2(470, 490), Vector2(618, 28), 15, Color(0.66, 0.58, 0.42))
	panel.add_child(_locked_lbl)

	_scale_box = Control.new()
	_scale_box.position = Vector2(26, 420)
	_scale_box.size = Vector2(420, 86)
	_scale_box.draw.connect(_draw_scale)
	panel.add_child(_scale_box)
	var sc_lbl := _mk(Vector2(232, 442), Vector2(200, 60), 15, Color(0.52, 0.52, 0.60))
	sc_lbl.text = "1:1 in the dungeon -\nyou fill about a third\nof a tile."
	panel.add_child(sc_lbl)

	var div := ColorRect.new()
	div.color = Color(0.22, 0.22, 0.26, 0.8)
	div.position = Vector2(26, 524)
	div.size = Vector2(1060, 1)
	panel.add_child(div)

	_detail = _mk(Vector2(26, 534), Vector2(1060, 34), 17, Color(0.72, 0.72, 0.8))
	panel.add_child(_detail)

	var hint := _mk(Vector2(26, 574), Vector2(1060, 26), 15, Color(0.5, 0.5, 0.58))
	hint.text = "W/S pick a slot   A/D change colour   ENTER lock it in   ESC close   (C opens this from the lobby)"
	panel.add_child(hint)

func _mk(pos: Vector2, size: Vector2, px: int, col: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = size
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	return l

func _draw_preview() -> void:
	if not is_instance_valid(_preview):
		return
	var r: Rect2 = Rect2(Vector2.ZERO, _preview.size)
	_preview.draw_rect(r, Color(0.075, 0.08, 0.10), true)
	_preview.draw_rect(r, Color(0.30, 0.26, 0.18), false, 1.0)
	# a floor line so the hero has something to stand on
	var floor_y := r.size.y * 0.72
	_preview.draw_line(Vector2(24, floor_y), Vector2(r.size.x - 24, floor_y), Color(0.20, 0.20, 0.25), 2.0)
	for i in 5:
		var rad := 74.0 - i * 12.0
		_preview.draw_circle(Vector2(r.size.x * 0.5 + 8.0, floor_y + 4), rad, Color(0.0, 0.0, 0.0, 0.055))
	# slow turn so the cloak offset and eyes read in motion
	var t := float(Time.get_ticks_msec()) / 1000.0
	var facing := Vector2.RIGHT.rotated(sin(t * 0.9) * 0.5)
	# sparkle ring in the accent colour - the sheet should feel like a ritual
	var t2 := float(Time.get_ticks_msec()) / 1000.0
	var acc: Color = LooksData.color_of(_look, "accent")
	var mid := Vector2(r.size.x * 0.5, floor_y - 72.0)
	for i in 12:
		var a := t2 * 0.6 + TAU * float(i) / 12.0
		var p: Vector2 = mid + Vector2(cos(a), sin(a) * 0.42) * 108.0
		var pulse := 0.35 + 0.35 * sin(t2 * 2.4 + float(i))
		_preview.draw_circle(p, 2.0, Color(acc.r, acc.g, acc.b, pulse))
	LooksData.draw_hero(_preview, mid, 5.4, _look, facing)
	_preview.queue_redraw()

func _draw_scale() -> void:
	if not is_instance_valid(_scale_box):
		return
	var tile := 64.0
	var y := 18.0
	for i in 3:
		var rect := Rect2(Vector2(i * tile, y), Vector2(tile, tile))
		_scale_box.draw_rect(rect, Color(0.085, 0.09, 0.105) if i % 2 == 0 else Color(0.10, 0.105, 0.125), true)
		_scale_box.draw_rect(rect, Color(0.20, 0.20, 0.25), false, 1.0)
	LooksData.draw_hero(_scale_box, Vector2(tile * 1.5, y + tile * 0.5), 1.0, _look, Vector2.RIGHT)

func _draw_swatches() -> void:
	if not is_instance_valid(_swatches):
		return
	if _is_style_row():
		_draw_style_chips()
		return
	var slot := String(LooksData.SLOTS[_sel])
	var pal: Array = LooksData.PALETTE[slot]
	var unl: Array = _unlocked()
	var x := 0.0
	for i in pal.size():
		var col: Color = pal[i][1]
		var open := LooksData.is_open(slot, i, unl)
		var rect := Rect2(Vector2(x, 6), Vector2(58, 34))
		if open:
			_swatches.draw_rect(rect, col, true)
		else:
			# a tease, not a lie: you can see the hue you're missing, dead and pale
			_swatches.draw_rect(rect, Color(0.045, 0.048, 0.06), true)
			_swatches.draw_rect(rect, Color(col.r, col.g, col.b, 0.22), true)
			_draw_padlock(Vector2(x + 29.0, 6.0 + 17.0))
		var picked := open and i == int(_look.get(slot, 0))
		var edge := Color(1.0, 0.92, 0.5) if picked else (Color(0.16, 0.16, 0.20) if open else Color(0.34, 0.28, 0.16))
		_swatches.draw_rect(rect, edge, false, 3.0 if picked else 1.0)
		x += 66.0

## True when the cursor sits on the silhouette row (one past the colour slots).
func _is_style_row() -> bool:
	return _sel >= LooksData.SLOTS.size()

## The silhouette row: one chip per body, name written on it. Locked shapes show
## the same dead-pale treatment the palette uses, so nothing looks purchasable.
func _draw_style_chips() -> void:
	var cur: String = LooksData.style_of(_look)
	var unl: Array = _unlocked()
	var rows: Array = LooksData.STYLES
	var font: Font = ThemeDB.fallback_font
	var x := 0.0
	for row in rows:
		var id := String(row[0])
		var label := String(row[1])
		var open := LooksData.style_open(id, unl)
		var rect := Rect2(Vector2(x, 4), Vector2(140, 38))
		_swatches.draw_rect(rect, Color(0.10, 0.11, 0.14) if open else Color(0.045, 0.048, 0.06), true)
		if not open:
			_draw_padlock(Vector2(x + 70.0, 4.0 + 19.0))
		var picked := open and id == cur
		var ink: Color = Color(0.90, 0.90, 0.94) if open else Color(0.42, 0.38, 0.28)
		if picked:
			ink = Color(1.0, 0.92, 0.55)
		var edge := Color(1.0, 0.92, 0.5) if picked else (Color(0.18, 0.18, 0.22) if open else Color(0.34, 0.28, 0.16))
		_swatches.draw_rect(rect, edge, false, 3.0 if picked else 1.0)
		if open:
			_swatches.draw_string(font, Vector2(x + 10.0, 4.0 + 25.0), label, HORIZONTAL_ALIGNMENT_LEFT, 120.0, 15, ink)
		x += 148.0

## Small padlock centred on a swatch - reads at a glance, no font needed.
func _draw_padlock(c: Vector2) -> void:
	var ink := Color(0.92, 0.84, 0.60, 0.85)
	var body := Rect2(c + Vector2(-8, -1), Vector2(16, 12))
	_swatches.draw_rect(body, Color(0.10, 0.09, 0.06, 0.85), true)
	_swatches.draw_rect(body, ink, false, 1.5)
	_swatches.draw_arc(c + Vector2(0, -2), 5.5, PI, TAU, 12, ink, 1.5)
	_swatches.draw_rect(Rect2(c + Vector2(-1.5, 2), Vector2(3, 5)), ink, true)

func _refresh() -> void:
	if _is_style_row():
		_refresh_style()
		return
	var slot := String(LooksData.SLOTS[_sel])
	_head.text = "preview - %s" % String(LooksData.name_of(_look, slot)).to_lower()
	for i in _rows.size():
		if i >= LooksData.SLOTS.size():
			var mark2 := ">" if i == _sel else " "
			_rows[i].text = "%s %s  %s" % [mark2, _pad("SILHOUETTE", 12), String(LooksData.style_name(LooksData.style_of(_look)))]
			var col2 := Color(0.88, 0.88, 0.92)
			if i == _sel:
				col2 = Color(1.0, 0.92, 0.55)
			_rows[i].add_theme_color_override("font_color", col2)
			continue
		var s2 := String(LooksData.SLOTS[i])
		var mark := ">" if i == _sel else " "
		_rows[i].text = "%s %s  %s" % [mark, _pad(String(LooksData.SLOT_NAMES[s2]), 12), String(LooksData.name_of(_look, s2))]
		var col := Color(0.88, 0.88, 0.92)
		if i == _sel:
			col = Color(1.0, 0.92, 0.55)
		_rows[i].add_theme_color_override("font_color", col)
	_detail.text = "%s: %s  A/D cycles the palette, one lap back to the start." % [
		String(LooksData.SLOT_NAMES[slot]), String(LooksData.SLOT_HINT[slot])]
	var locked: Array = LooksData.locked_in(slot, _unlocked())
	if locked.is_empty():
		_locked_lbl.text = "every colour on this slot is yours"
		_locked_lbl.add_theme_color_override("font_color", Color(0.45, 0.62, 0.42))
	else:
		var bits: Array[String] = []
		for row in locked:
			var ad: Dictionary = Achievements.def_of(String(row[2]))
			bits.append("%s - %s" % [String(row[1]), String(ad.get("name", row[2]))])
		_locked_lbl.text = "locked here: " + "   /   ".join(bits)
		_locked_lbl.add_theme_color_override("font_color", Color(0.72, 0.60, 0.38))
	if is_instance_valid(_preview):
		_preview.queue_redraw()
	if is_instance_valid(_swatches):
		_swatches.queue_redraw()
	if is_instance_valid(_scale_box):
		_scale_box.queue_redraw()

## Row state for the silhouette line - same three text fields the colour rows use.
func _refresh_style() -> void:
	var cur: String = LooksData.style_of(_look)
	_head.text = "preview - %s" % LooksData.style_name(cur).to_lower()
	for i in _rows.size():
		var mark := ">" if i == _sel else " "
		if i >= LooksData.SLOTS.size():
			_rows[i].text = "%s %s  %s" % [mark, _pad("SILHOUETTE", 12), LooksData.style_name(cur)]
		else:
			var s2 := String(LooksData.SLOTS[i])
			_rows[i].text = "%s %s  %s" % [mark, _pad(String(LooksData.SLOT_NAMES[s2]), 12), String(LooksData.name_of(_look, s2))]
		_rows[i].add_theme_color_override("font_color", Color(1.0, 0.92, 0.55) if i == _sel else Color(0.88, 0.88, 0.92))
	_detail.text = "SILHOUETTE: swaps the body you walk around in. Your colours, cloak and glow come with you."
	var bits: Array[String] = []
	for row in LooksData.STYLES:
		var id := String(row[0])
		if LooksData.style_open(id, _unlocked()):
			continue
		var lid: String = LooksData.style_lock(id)
		var ad: Dictionary = Achievements.def_of(lid)
		bits.append("%s - %s" % [String(row[1]), String(ad.get("name", lid))])
	if bits.is_empty():
		_locked_lbl.text = "every silhouette is yours"
		_locked_lbl.add_theme_color_override("font_color", Color(0.45, 0.62, 0.42))
	else:
		_locked_lbl.text = "locked here: " + "   /   ".join(bits)
		_locked_lbl.add_theme_color_override("font_color", Color(0.72, 0.60, 0.38))
	if is_instance_valid(_preview):
		_preview.queue_redraw()
	if is_instance_valid(_swatches):
		_swatches.queue_redraw()
	if is_instance_valid(_scale_box):
		_scale_box.queue_redraw()

func _pad(s: String, n: int) -> String:
	while s.length() < n:
		s += " "
	return s

## Every change is saved immediately - there is no currency in here, so there is
## nothing to lose by walking out mid-thought.
func _commit() -> void:
	GameState.look = _look.duplicate()
	GameState.save_game()

func _cycle(dir: int) -> void:
	if _is_style_row():
		_look = LooksData.cycle_style(_look, dir, _unlocked())
	else:
		_look = LooksData.cycle(_look, String(LooksData.SLOTS[_sel]), dir, _unlocked())
	_commit()
	Achievements.note("look_changes")
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	var k := Pad.k_of(event)
	if k != 0:
		match k:
			KEY_W, KEY_UP:
				_sel = wrapi(_sel - 1, 0, LooksData.SLOTS.size() + 1)
				_refresh()
			KEY_S, KEY_DOWN:
				_sel = wrapi(_sel + 1, 0, LooksData.SLOTS.size() + 1)
				_refresh()
			KEY_A, KEY_LEFT:
				_cycle(-1)
			KEY_D, KEY_RIGHT:
				_cycle(1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE, KEY_C, KEY_Q:
				_commit()
				closed.emit()
				queue_free()
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if is_instance_valid(_preview):
		_preview.queue_redraw()
