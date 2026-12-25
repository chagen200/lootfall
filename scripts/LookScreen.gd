extends CanvasLayer
const UIAnim := preload("res://scripts/UIAnim.gd")
## The Look - cosmetic customization, opened from the lobby with C.
## Two rows and no disguise: SKIN (the body you wear) and COLOR (the ring you
## stand on). The body is real finished art - picked whole, never tinted - and the
## one free colour is the "that's me" marker under your feet. Skins come in sets
## per race, with achievement bodies and one class special each; nothing here costs
## gold or changes a stat. Cosmetics are self-expression, never power.

const LooksData := preload("res://scripts/Looks.gd")
const Skins := preload("res://scripts/SkinRegistry.gd")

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
	UIAnim.open(self)

## Achievements the save owns - the gate for locked skins and rings.
func _unlocked() -> Array:
	return GameState.achievements

func _race() -> String:
	return GameState.char_race

func _cls() -> String:
	return GameState.char_cls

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
	sub.text = "Finished art, worn whole. No recolouring - the frontier already painted you."
	panel.add_child(sub)

	# two rows: the body, then the flag under your feet
	var rows := [
		["SKIN", "the body you wear - a whole finished set, one per theme"],
		["COLOR", "the ring you stand on - your flag in a crowd"],
	]
	for i in rows.size():
		var y := 112 + i * 76
		var l := _mk(Vector2(26, y), Vector2(360, 30), 21, Color(0.88, 0.88, 0.92))
		_rows.append(l)
		panel.add_child(l)
		var n := _mk(Vector2(26, y + 30), Vector2(420, 44), 15, Color(0.5, 0.5, 0.58))
		n.text = String(rows[i][1])
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_names.append(n)
		panel.add_child(n)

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

	# the earned end: what is still locked on this row, and what unlocks it
	_locked_lbl = _mk(Vector2(470, 490), Vector2(618, 28), 15, Color(0.66, 0.58, 0.42))
	panel.add_child(_locked_lbl)

	_scale_box = Control.new()
	_scale_box.position = Vector2(26, 300)
	_scale_box.size = Vector2(420, 86)
	_scale_box.draw.connect(_draw_scale)
	panel.add_child(_scale_box)
	var sc_lbl := _mk(Vector2(232, 322), Vector2(200, 60), 15, Color(0.52, 0.52, 0.60))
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
	hint.text = "W/S pick a row   A/D change it   ENTER lock it in   ESC close   (C opens this from the lobby)"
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
	# sparkle ring in your chosen indicator colour - the sheet should feel like a ritual
	var t2 := float(Time.get_ticks_msec()) / 1000.0
	var acc: Color = LooksData.ring_at(_look)
	var mid := Vector2(r.size.x * 0.5, floor_y - 72.0)
	for i in 12:
		var a := t2 * 0.6 + TAU * float(i) / 12.0
		var p: Vector2 = mid + Vector2(cos(a), sin(a) * 0.42) * 108.0
		var pulse := 0.35 + 0.35 * sin(t2 * 2.4 + float(i))
		_preview.draw_circle(p, 2.0, Color(acc.r, acc.g, acc.b, pulse))
	LooksData.draw_hero(_preview, mid, 5.4, _look, facing, _race(), 0.0, GameState.char_gender, true)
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
	LooksData.draw_hero(_scale_box, Vector2(tile * 1.5, y + tile * 0.5), 1.0, _look, Vector2.RIGHT, _race(), 0.0, GameState.char_gender, true)

func _draw_swatches() -> void:
	if not is_instance_valid(_swatches):
		return
	if _is_style_row():
		_draw_skin_chips()
		return
	_draw_ring_swatches()

## True when the cursor sits on the skin row (row 0).
func _is_style_row() -> bool:
	return _sel == 0

## The skin row: one chip per body this hero can wear, name written on it. Locked
## bodies get the same dead-pale treatment, so nothing looks purchasable.
func _draw_skin_chips() -> void:
	var cur: String = LooksData.style_of(_look)
	var unl: Array = _unlocked()
	var rows: Array = Skins.skins_for(_race(), _cls(), unl)
	var font: Font = ThemeDB.fallback_font
	var x := 0.0
	for e in rows:
		var art := String(e["art"])
		var label := String(e["label"])
		var open: bool = e["open"] == true
		var rect := Rect2(Vector2(x, 4), Vector2(140, 38))
		_swatches.draw_rect(rect, Color(0.10, 0.11, 0.14) if open else Color(0.045, 0.048, 0.06), true)
		if not open:
			_draw_padlock(Vector2(x + 70.0, 4.0 + 19.0))
		var picked: bool = open and art == cur
		var ink: Color = Color(0.90, 0.90, 0.94) if open else Color(0.42, 0.38, 0.28)
		if picked:
			ink = Color(1.0, 0.92, 0.55)
		var edge := Color(1.0, 0.92, 0.5) if picked else (Color(0.18, 0.18, 0.22) if open else Color(0.34, 0.28, 0.16))
		_swatches.draw_rect(rect, edge, false, 3.0 if picked else 1.0)
		if open:
			_swatches.draw_string(font, Vector2(x + 10.0, 4.0 + 25.0), label, HORIZONTAL_ALIGNMENT_LEFT, 120.0, 15, ink)
		x += 148.0

## The ring row: the eight indicator colours under the hero. Only the marker
## changes colour - the body art is never touched.
func _draw_ring_swatches() -> void:
	var pal: Array = LooksData.RING
	var unl: Array = _unlocked()
	var cur: int = LooksData.ring_of(_look)
	var x := 0.0
	for i in pal.size():
		var col: Color = pal[i][1]
		var open: bool = LooksData.ring_open(i, unl)
		var rect := Rect2(Vector2(x, 6), Vector2(58, 34))
		if open:
			_swatches.draw_rect(rect, col, true)
		else:
			# a tease, not a lie: you can see the hue you're missing, dead and pale
			_swatches.draw_rect(rect, Color(0.045, 0.048, 0.06), true)
			_swatches.draw_rect(rect, Color(col.r, col.g, col.b, 0.22), true)
			_draw_padlock(Vector2(x + 29.0, 6.0 + 17.0))
		var picked: bool = open and i == cur
		var edge := Color(1.0, 0.92, 0.5) if picked else (Color(0.16, 0.16, 0.20) if open else Color(0.34, 0.28, 0.16))
		_swatches.draw_rect(rect, edge, false, 3.0 if picked else 1.0)
		x += 66.0

## Small padlock centred on a swatch - reads at a glance, no font needed.
func _draw_padlock(c: Vector2) -> void:
	var ink := Color(0.92, 0.84, 0.60, 0.85)
	var body := Rect2(c + Vector2(-8, -1), Vector2(16, 12))
	_swatches.draw_rect(body, Color(0.10, 0.09, 0.06, 0.85), true)
	_swatches.draw_rect(body, ink, false, 1.5)
	_swatches.draw_arc(c + Vector2(0, -2), 5.5, PI, TAU, 12, ink, 1.5)
	_swatches.draw_rect(Rect2(c + Vector2(-1.5, 2), Vector2(3, 5)), ink, true)

func _refresh() -> void:
	var skin_label: String = Skins.label_for(_race(), _cls(), LooksData.style_of(_look))
	if _is_style_row():
		_head.text = "preview - skin: %s" % skin_label.to_lower()
		_rows[0].text = "> SKIN  %s" % skin_label
		_rows[0].add_theme_color_override("font_color", Color(1.0, 0.92, 0.55))
		_rows[1].text = "  COLOR  %s" % String(LooksData.ring_name(LooksData.ring_of(_look)))
		_rows[1].add_theme_color_override("font_color", Color(0.88, 0.88, 0.92))
		_detail.text = "SKIN: the body you walk around in - one whole finished set. %d of %d are open for the %s %s." % [
			Skins.open_count_for(_race(), _cls(), _unlocked()), Skins.count_for(_race(), _cls()), _race(), _cls()]
		_lock_line_skins()
	else:
		_head.text = "preview - ring: %s" % String(LooksData.ring_name(LooksData.ring_of(_look))).to_lower()
		_rows[0].text = "  SKIN  %s" % skin_label
		_rows[0].add_theme_color_override("font_color", Color(0.88, 0.88, 0.92))
		_rows[1].text = "> COLOR  %s" % String(LooksData.ring_name(LooksData.ring_of(_look)))
		_rows[1].add_theme_color_override("font_color", Color(1.0, 0.92, 0.55))
		_detail.text = "COLOR: the ring under your feet - the one thing that is purely 'that's me'. It cannot hurt or help you."
		_lock_line_rings()
	if is_instance_valid(_preview):
		_preview.queue_redraw()
	if is_instance_valid(_swatches):
		_swatches.queue_redraw()
	if is_instance_valid(_scale_box):
		_scale_box.queue_redraw()

func _lock_line_skins() -> void:
	var locked: Array = Skins.locked_in(_race(), _cls(), _unlocked())
	if locked.is_empty():
		_locked_lbl.text = "every body in this line is yours - wear any of them"
		_locked_lbl.add_theme_color_override("font_color", Color(0.45, 0.62, 0.42))
		return
	var bits: Array[String] = []
	for row in locked:
		var lid := String(row[1])
		var ad: Dictionary = Achievements.def_of(lid)
		bits.append("%s - %s" % [String(row[0]), String(ad.get("name", lid))])
	_locked_lbl.text = "locked here: " + "   /   ".join(bits)
	_locked_lbl.add_theme_color_override("font_color", Color(0.72, 0.60, 0.38))

func _lock_line_rings() -> void:
	var locked: Array = LooksData.ring_locked_in(_unlocked())
	if locked.is_empty():
		_locked_lbl.text = "every ring is yours"
		_locked_lbl.add_theme_color_override("font_color", Color(0.45, 0.62, 0.42))
		return
	var bits: Array[String] = []
	for row in locked:
		var lid := String(row[1])
		var ad: Dictionary = Achievements.def_of(lid)
		bits.append("%s - %s" % [String(row[0]), String(ad.get("name", lid))])
	_locked_lbl.text = "locked here: " + "   /   ".join(bits)
	_locked_lbl.add_theme_color_override("font_color", Color(0.72, 0.60, 0.38))

## Every change is saved immediately - there is no currency in here, so there is
## nothing to lose by walking out mid-thought.
func _commit() -> void:
	GameState.look = _look.duplicate()
	GameState.save_game()

func _cycle(dir: int) -> void:
	if _is_style_row():
		_look = Skins.cycle_skin(_look, _race(), _cls(), dir, _unlocked())
	else:
		_look = LooksData.cycle_ring(_look, dir, _unlocked())
	_commit()
	Achievements.note("look_changes")
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	var k := Pad.k_of(event)
	if k != 0:
		match k:
			KEY_W, KEY_UP:
				_sel = wrapi(_sel - 1, 0, 2)
				_refresh()
			KEY_S, KEY_DOWN:
				_sel = wrapi(_sel + 1, 0, 2)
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
