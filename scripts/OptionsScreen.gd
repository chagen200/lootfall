extends CanvasLayer
const UIAnim := preload("res://scripts/UIAnim.gd")
## The options sheet (O key) - feel and display toggles that live in the save.
## Switches (screen shake, floating numbers, floor dressing, quest arrow, sound) and
## two named choices: team size and the on-screen touch pad.
## Juice and Dressing read GameState.settings live, so a flip takes effect the
## instant it lands - no floor rebuild, no reload, no restart.

signal closed

const ROWS := [
	{"id": "layout", "name": "HUD LAYOUT", "desc": "spread / focus / cinema - cycle it here or press F1"},
	{"id": "hud_hints", "name": "KEY HINTS", "desc": "the verb list on the HUD - F2 flips it in a dive too"},
	{"id": "shake", "name": "SCREEN SHAKE", "desc": "camera punch on hits and kills"},
	{"id": "numbers", "name": "FLOATING NUMBERS", "desc": "damage and gain text in the world"},
	{"id": "dressing", "name": "FLOOR DRESSING", "desc": "props, torches and dust motes"},
	{"id": "tracker", "name": "QUEST ARROW", "desc": "edge chevron pointing at whatever you already know about"},
	{"id": "sound", "name": "SOUND", "desc": "all game audio (M mutes too)"},
	{"id": "crew", "name": "TEAM SIZE", "desc": "1 = you alone; 2-4 adds AI crewmates (the TEAM chip on the intake board too)"},
	{"id": "touch", "name": "TOUCH CONTROLS", "desc": "on-screen pad: auto (touchscreens only) / on / off"},
	{"id": "autoaim", "name": "AUTO-TARGET", "desc": "a strike turns to the nearest body already in reach - widest on the touch pad"},
]
## Rows that cycle through named values instead of flipping on/off.
const CHOICE_ROWS := ["crew", "touch"]

## The three presets, in cycle order. Hud.gd owns the names; this is just the picker.
const LAYOUTS := ["spread", "focus", "cinema"]

var _sel := 0
var _msg := ""
var _msg_t := 0.0

var _rows: Array[Label] = []
var _detail: Label

func row_count() -> int:
	return ROWS.size()

func _ready() -> void:
	layer = 28
	add_to_group("menu_open")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_refresh()
	UIAnim.open(self)

func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.035, 0.92)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)

	var panel := Panel.new()
	panel.position = Vector2(140, 40)
	panel.size = Vector2(1000, 664)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.055, 0.07, 1.0)
	sb.border_color = Color(0.30, 0.34, 0.42, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	root.add_child(panel)

	var head := _mk(Vector2(26, 16), Vector2(700, 40), 30, Color(0.75, 0.85, 1.0))
	head.text = "OPTIONS  -  feel & display"
	panel.add_child(head)

	var sub := _mk(Vector2(26, 60), Vector2(940, 24), 16, Color(0.55, 0.55, 0.62))
	sub.text = "These live in your save. The world reads them live - flip one and watch it land."
	panel.add_child(sub)

	for i in ROWS.size():
		var l := _mk(Vector2(26, 92 + i * 40), Vector2(940, 36), 19, Color(0.88, 0.88, 0.92))
		_rows.append(l)
		panel.add_child(l)

	var div := ColorRect.new()
	div.color = Color(0.22, 0.22, 0.26, 0.8)
	div.position = Vector2(26, 460)
	div.size = Vector2(940, 1)
	panel.add_child(div)

	_detail = _mk(Vector2(26, 472), Vector2(940, 70), 17, Color(0.72, 0.72, 0.8))
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_detail)

	var hint := _mk(Vector2(26, 592), Vector2(940, 26), 15, Color(0.5, 0.5, 0.58))
	hint.text = "W/S select   ENTER toggle   ESC/O close   (O opens this from anywhere)"
	panel.add_child(hint)

func _mk(pos: Vector2, size: Vector2, px: int, col: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = size
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	return l

## Current on/off state of row i. Sound mirrors the live Sfx mute; layout is a choice,
## not a switch, so it always reads as set and shows its name in the value slot.
func _state(i: int) -> bool:
	var id := String(ROWS[i]["id"])
	if id == "sound":
		return not Sfx.muted
	if id == "layout":
		return true
	if id == "hud_hints":
		return GameState.hud_hints()
	if id == "crew":
		return GameState.crew_size > 0
	if id == "touch":
		return String(GameState.touch_controls) != "off"
	return GameState.setting(id)

func _value_text(i: int) -> String:
	if String(ROWS[i]["id"]) == "layout":
		return "%s " % String(GameState.hud_layout).to_upper()
	if String(ROWS[i]["id"]) == "crew":
		return "%d " % (GameState.crew_size + 1)
	if String(ROWS[i]["id"]) == "touch":
		return "%s " % String(GameState.touch_controls).to_upper()
	return "ON " if _state(i) else "OFF"

func _toggle(i: int) -> void:
	var id := String(ROWS[i]["id"])
	if id == "layout":
		var idx: int = LAYOUTS.find(String(GameState.hud_layout))
		var nxt: String = LAYOUTS[(idx + 1) % LAYOUTS.size()]
		GameState.set_hud_layout(nxt)
		GameState.save_game()
		for h in get_tree().get_nodes_in_group("hud"):
			if h.has_method("apply_layout"):
				h.apply_layout(nxt)
		_msg = "HUD layout: %s" % nxt.to_upper()
		_msg_t = 2.0
		_refresh()
		return
	if id == "crew":
		GameState.set_crew_size((GameState.crew_size + 1) % (GameState.CREW_MAX + 1))
		_msg = "TEAM SIZE: %d%s" % [GameState.crew_size + 1, "" if GameState.crew_size == 0 else "  (AI crew drop beside you)"]
		_msg_t = 3.0
		_refresh()
		return
	if id == "touch":
		var ti: int = (GameState.TOUCH_CHOICES.find(String(GameState.touch_controls)) + 1) % GameState.TOUCH_CHOICES.size()
		GameState.set_touch_controls(String(GameState.TOUCH_CHOICES[ti]))
		_msg = "TOUCH CONTROLS: %s" % String(GameState.touch_controls).to_upper()
		_msg_t = 3.0
		_refresh()
		return
	if id == "sound":
		Sfx.muted = not Sfx.muted
		GameState.sound_off = Sfx.muted
		GameState.save_game()
	else:
		GameState.set_setting(id, not GameState.setting(id))
	_msg = "%s: %s" % [String(ROWS[i]["name"]), _value_text(i).strip_edges() if String(ROWS[i]["id"]) in CHOICE_ROWS else ("ON" if _state(i) else "OFF")]
	_msg_t = 2.0
	_refresh()

func _refresh() -> void:
	for i in _rows.size():
		var on := _state(i)
		var mark := ">" if i == _sel else " "
		_rows[i].text = "%s  %s  [%s]  -  %s" % [
			mark, String(ROWS[i]["name"]),
			_value_text(i), String(ROWS[i]["desc"])]
		var col := Color(0.88, 0.88, 0.92)
		if i == _sel:
			col = Color(1.0, 0.92, 0.55)
		elif not on:
			col = Color(0.55, 0.50, 0.50)
		_rows[i].add_theme_color_override("font_color", col)
	if _msg != "":
		_detail.text = _msg
		_detail.add_theme_color_override("font_color", Color(0.95, 0.72, 0.45))
	elif _sel < ROWS.size():
		if String(ROWS[_sel]["id"]) == "layout":
			_detail.text = "HUD LAYOUT - three presets: spread (corners), focus (quiet frame), cinema (world only). Currently %s. F1 cycles too." % String(GameState.hud_layout).to_upper()
		else:
			var sid := String(ROWS[_sel]["id"])
			_detail.text = "%s - %s. Currently %s." % [
				String(ROWS[_sel]["name"]), String(ROWS[_sel]["desc"]),
				_value_text(_sel).strip_edges() if sid in CHOICE_ROWS else ("ON" if _state(_sel) else "OFF")]
		_detail.add_theme_color_override("font_color", Color(0.72, 0.72, 0.8))

func _unhandled_input(event: InputEvent) -> void:
	var k := Pad.k_of(event)
	if k != 0:
		match k:
			KEY_W, KEY_UP:
				_sel = wrapi(_sel - 1, 0, ROWS.size())
				_msg = ""
				_refresh()
			KEY_S, KEY_DOWN:
				_sel = wrapi(_sel + 1, 0, ROWS.size())
				_msg = ""
				_refresh()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_LEFT, KEY_RIGHT:
				_toggle(_sel)
			KEY_ESCAPE, KEY_O, KEY_Q:
				closed.emit()
				queue_free()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _msg_t > 0.0:
		_msg_t -= delta
		if _msg_t <= 0.0:
			_msg = ""
			_refresh()