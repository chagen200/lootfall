extends CanvasLayer
const UIAnim := preload("res://scripts/UIAnim.gd")
## THE KENNEL - adopt a companion, or send one home.
##
## Opened from the hub with K. Same skin as the Look: a list on the left, a live
## preview on the right, nothing hidden behind a menu. A companion carries no
## stat - only a behaviour (a wisp bites, a hound fetches, a moth drifts wide),
## so this shelf sells company, never power.
##
## The preview paints the SECRET truth of the world: the same LooksData.draw_hero
## the dungeon uses for you, beside the same Pet.draw_body the world uses for it.
## What you see standing here is exactly what walks beside you down there.

const LooksData := preload("res://scripts/Looks.gd")
const PetsData := preload("res://scripts/Pets.gd")
const PetArt := preload("res://scripts/Pet.gd")

signal closed

var _sel := 0
var _rows: Array[Label] = []
var _subs: Array[Label] = []
var _preview: Control
var _detail: Label
var _head: Label
var _purse: Label
var _flash: Label

func _ready() -> void:
	layer = 27
	add_to_group("menu_open")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_refresh()
	UIAnim.open(self)

## Rows: the whole roster, then one entry to walk alone. The stray row is last so
## W/S walks straight past it on the way to the door.
func _row_count() -> int:
	return PetsData.ROSTER.size() + 1

func _row_pet(i: int) -> String:
	if i >= PetsData.ROSTER.size():
		return ""
	return String(PetsData.ROSTER[i]["id"])

func _is_stray_row() -> bool:
	return _sel >= PetsData.ROSTER.size()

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
	head.text = "THE KENNEL  -  find a friend in the rubble"
	panel.add_child(head)

	_head = _mk(Vector2(640, 22), Vector2(446, 32), 18, Color(0.75, 0.85, 0.6))
	_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel.add_child(_head)

	var sub := _mk(Vector2(26, 60), Vector2(1060, 24), 16, Color(0.55, 0.55, 0.62))
	sub.text = "Free to swap, paid to adopt. No stat hides in here - a companion is a friend, not a weapon."
	panel.add_child(sub)

	var n := PetsData.ROSTER.size() + 1
	for i in n:
		var y := 104 + i * 58
		var l := _mk(Vector2(26, y), Vector2(360, 30), 21, Color(0.88, 0.88, 0.92))
		_rows.append(l)
		panel.add_child(l)
		var s := _mk(Vector2(26, y + 28), Vector2(400, 24), 15, Color(0.5, 0.5, 0.58))
		_subs.append(s)
		panel.add_child(s)

	_preview = Control.new()
	_preview.position = Vector2(470, 100)
	_preview.size = Vector2(618, 344)
	_preview.draw.connect(_draw_preview)
	panel.add_child(_preview)

	_purse = _mk(Vector2(470, 458), Vector2(618, 28), 17, Color(0.86, 0.78, 0.5))
	_purse.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel.add_child(_purse)

	var div := ColorRect.new()
	div.color = Color(0.22, 0.22, 0.26, 0.8)
	div.position = Vector2(26, 524)
	div.size = Vector2(1060, 1)
	panel.add_child(div)

	_detail = _mk(Vector2(26, 534), Vector2(1060, 34), 17, Color(0.72, 0.72, 0.8))
	panel.add_child(_detail)

	_flash = _mk(Vector2(26, 566), Vector2(1060, 26), 16, Color(0.9, 0.72, 0.42))
	panel.add_child(_flash)

	var hint := _mk(Vector2(26, 592), Vector2(1060, 26), 15, Color(0.46, 0.46, 0.54))
	hint.text = "W/S pick a body   ENTER adopt or walk with it   ESC back to the hub   (K opens this from the hub)"
	panel.add_child(hint)

func _mk(pos: Vector2, size: Vector2, px: int, col: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = size
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	return l

## The sheet: hero on the left, the chosen body on the right, on the same floor
## line the Look uses. Both painters are the world's - no bespoke preview art.
func _draw_preview() -> void:
	if not is_instance_valid(_preview):
		return
	var r: Rect2 = Rect2(Vector2.ZERO, _preview.size)
	_preview.draw_rect(r, Color(0.075, 0.08, 0.10), true)
	_preview.draw_rect(r, Color(0.30, 0.26, 0.18), false, 1.0)
	var floor_y := r.size.y * 0.74
	_preview.draw_line(Vector2(24, floor_y), Vector2(r.size.x - 24, floor_y), Color(0.20, 0.20, 0.25), 2.0)
	for i in 5:
		var rad := 74.0 - i * 12.0
		_preview.draw_circle(Vector2(r.size.x * 0.5 + 8.0, floor_y + 4), rad, Color(0.0, 0.0, 0.0, 0.055))

	var t := float(Time.get_ticks_msec()) / 1000.0
	var id := _row_pet(_sel)
	var hero_pos := Vector2(r.size.x * 0.38, floor_y - 74.0)

	# the companion's light lands on the hero before the companion is drawn -
	# a wisp warms the whole frame, a moth only tints it.
	var lit := PetsData.light_of(id)
	if lit > 0.0:
		var c := PetsData.tint_of(id)
		_preview.draw_circle(hero_pos + Vector2(0, 26.0), 118.0, Color(c.r, c.g, c.b, 0.10 * lit))
		_preview.draw_circle(hero_pos + Vector2(0, 26.0), 66.0, Color(c.r, c.g, c.b, 0.12 * lit))

	var facing := Vector2.RIGHT.rotated(sin(t * 0.9) * 0.35)
	LooksData.draw_hero(_preview, hero_pos, 5.4, GameState.look, facing, GameState.char_race, 0.0, GameState.char_gender, false)

	if id == "":
		# walk alone: a quiet marker where a body would stand
		var solo := Vector2(r.size.x * 0.72, floor_y - 20.0)
		_preview.draw_line(solo + Vector2(-14, 6), solo + Vector2(14, 6), Color(0.26, 0.26, 0.3), 2.0)
		_preview.draw_string(ThemeDB.fallback_font, solo + Vector2(-40, -10), "no one trails you", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.42, 0.42, 0.5))
	else:
		var pet_pos := Vector2(r.size.x * 0.70, floor_y - 8.0 + sin(t * 2.0) * 3.0)
		# the hound circles a scent a little way off, the moth hovers higher
		var role := PetsData.role_of(id)
		if role == "moth":
			pet_pos.y -= 40.0 + sin(t * 1.6) * 6.0
		if role == "hound":
			pet_pos.x += sin(t * 0.8) * 10.0
		PetArt.draw_body(_preview, pet_pos, id, t)
		if role == "hound":
			PetArt.draw_point(_preview, pet_pos + Vector2(6.0, -2.0), pet_pos + Vector2(64.0, -28.0), PetsData.tint_of(id))

	_preview.queue_redraw()

func _refresh() -> void:
	var walking := GameState.pet
	_head.text = "in the kennel: %d" % GameState.pets_owned.size()
	_purse.text = "banked credits: %d" % GameState.credits
	for i in _rows.size():
		var id := _row_pet(i)
		var mark := ">" if i == _sel else " "
		var ink := Color(1.0, 0.92, 0.55) if i == _sel else Color(0.88, 0.88, 0.92)
		if id == "":
			_rows[i].text = "%s %s  %s" % [mark, _pad("GO ALONE", 12), "walk the floors by yourself"]
			_subs[i].text = ""
			ink = Color(1.0, 0.92, 0.55) if i == _sel else Color(0.72, 0.72, 0.80)
		else:
			var owned := GameState.owns_pet(id)
			var state := "walking with you" if id == walking else ("in the kennel" if owned else "%d credits" % PetsData.cost_of(id))
			_rows[i].text = "%s %s  %s" % [mark, _pad(PetsData.name_of(id), 12), state]
			_subs[i].text = String(PetsData.blurb_of(id))
			if not owned and i == _sel:
				ink = Color(1.0, 0.85, 0.45)
			if not owned:
				_subs[i].add_theme_color_override("font_color", Color(0.5, 0.5, 0.58))
		_rows[i].add_theme_color_override("font_color", ink)

	if _is_stray_row():
		_detail.text = "GO ALONE: no body at your heel. The floors are quieter - and colder."
	else:
		var id2 := _row_pet(_sel)
		var owned2 := GameState.owns_pet(id2)
		if not owned2:
			_detail.text = "%s: %s. ENTER to adopt for %d credits." % [
				PetsData.name_of(id2), PetsData.job_of(id2), PetsData.cost_of(id2)]
		elif id2 == walking:
			_detail.text = "%s is at your heel - %s. ENTER to send it back to the kennel." % [
				PetsData.name_of(id2), PetsData.job_of(id2)]
		else:
			_detail.text = "%s waits here - %s. ENTER to bring it along." % [
				PetsData.name_of(id2), PetsData.job_of(id2)]
	if is_instance_valid(_preview):
		_preview.queue_redraw()

func _pad(s: String, n: int) -> String:
	while s.length() < n:
		s += " "
	return s

func _act() -> void:
	if _is_stray_row():
		GameState.set_pet("")
		_flash.text = "walking the floors alone."
		_refresh()
		return
	var id := _row_pet(_sel)
	if not GameState.owns_pet(id):
		var cost := GameState.adopt_pet(id)
		if cost < 0:
			_flash.text = "not enough banked credits for %s." % PetsData.name_of(id)
		else:
			_flash.text = "adopted %s - it walks out with you." % PetsData.name_of(id)
			Achievements.note("pets")
		_refresh()
		return
	if GameState.pet == id:
		GameState.set_pet("")
		_flash.text = "%s stays in the kennel." % PetsData.name_of(id)
	else:
		GameState.set_pet(id)
		_flash.text = "%s pads out to your heel." % PetsData.name_of(id)
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	var k := Pad.k_of(event)
	if k != 0:
		match k:
			KEY_W, KEY_UP:
				_sel = wrapi(_sel - 1, 0, _row_count())
				_flash.text = ""
				_refresh()
			KEY_S, KEY_DOWN:
				_sel = wrapi(_sel + 1, 0, _row_count())
				_flash.text = ""
				_refresh()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_act()
			KEY_ESCAPE, KEY_K, KEY_Q:
				closed.emit()
				queue_free()
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if is_instance_valid(_preview):
		_preview.queue_redraw()
