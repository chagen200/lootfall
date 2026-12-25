extends CanvasLayer
## THE AUTOPSY - the sheet you read after a run ends.
##
## Pure read-out: the run counts itself in Game, this screen only draws the
## numbers it is handed. Opens on death (red) and on extraction (gold), takes
## R for another run and L for the lobby.

signal retry_pressed
signal lobby_pressed

const UIAnim := preload("res://scripts/UIAnim.gd")
const PANEL_BG := Color(0.075, 0.07, 0.095, 1)
const PANEL_EDGE := Color(0.14, 0.13, 0.18, 1)
const GOLD := Color(0.95, 0.79, 0.36)
const RED := Color(0.92, 0.30, 0.30)
const DIM := Color(0.62, 0.60, 0.68)
const LIT := Color(0.93, 0.92, 0.97)

var _open := false
var _bg: ColorRect
var _panel: Panel
var _title: Label
var _sub: Label
var _rows: VBoxContainer
var _ap_lbl: Label
var _ach_lbl: Label
var _foot: Label

func _ready() -> void:
	layer = 28
	add_to_group("menu_open")
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()

func _build() -> void:
	_bg = ColorRect.new()
	_bg.color = Color(0.012, 0.012, 0.02, 0.96)
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)

	_panel = Panel.new()
	_panel.position = Vector2(250, 70)
	_panel.size = Vector2(780, 512)
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL_BG
	sb.border_color = PANEL_EDGE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)

	_title = Label.new()
	_title.position = Vector2(34, 26)
	_title.add_theme_font_size_override("font_size", 46)
	_panel.add_child(_title)

	_sub = Label.new()
	_sub.position = Vector2(38, 86)
	_sub.add_theme_font_size_override("font_size", 17)
	_sub.add_theme_color_override("font_color", DIM)
	_panel.add_child(_sub)

	var rule := ColorRect.new()
	rule.position = Vector2(38, 118)
	rule.size = Vector2(704, 2)
	rule.color = PANEL_EDGE
	_panel.add_child(rule)

	_rows = VBoxContainer.new()
	_rows.position = Vector2(38, 136)
	_rows.size = Vector2(704, 296)
	_rows.add_theme_constant_override("separation", 6)
	_panel.add_child(_rows)

	_ap_lbl = Label.new()
	_ap_lbl.position = Vector2(38, 384)
	_ap_lbl.add_theme_font_size_override("font_size", 19)
	_ap_lbl.add_theme_color_override("font_color", GOLD)
	_panel.add_child(_ap_lbl)

	_ach_lbl = Label.new()
	_ach_lbl.position = Vector2(38, 414)
	_ach_lbl.size = Vector2(704, 60)
	_ach_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ach_lbl.add_theme_font_size_override("font_size", 15)
	_ach_lbl.add_theme_color_override("font_color", DIM)
	_panel.add_child(_ach_lbl)

	_foot = Label.new()
	_foot.position = Vector2(38, 468)
	_foot.add_theme_font_size_override("font_size", 15)
	_foot.add_theme_color_override("font_color", DIM)
	_foot.text = "R  run it back          L  back to the lobby"
	_panel.add_child(_foot)

## rows: [[label, value, tone], ...] where tone is "lit" | "gold" | "red" | "dim".
func open(reason: String, sub: String, rows: Array, ap_earned: int, new_achs: Array) -> void:
	_open = true
	Sfx.play("open", -6.0)
	visible = true
	UIAnim.open(self)
	if reason == "extract":
		_title.text = "EXTRACTED"
		_title.add_theme_color_override("font_color", GOLD)
	else:
		_title.text = "RUN OVER"
		_title.add_theme_color_override("font_color", RED)
	_sub.text = sub

	for c in _rows.get_children():
		c.queue_free()
	for r in rows:
		var row: Dictionary = r
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		var k := Label.new()
		k.text = String(row.get("k", ""))
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		k.add_theme_font_size_override("font_size", 16)
		k.add_theme_color_override("font_color", DIM)
		line.add_child(k)
		var v := Label.new()
		v.text = String(row.get("v", ""))
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.add_theme_font_size_override("font_size", 18)
		var tone: String = String(row.get("t", "lit"))
		v.add_theme_color_override("font_color",
			GOLD if tone == "gold" else (RED if tone == "red" else (DIM if tone == "dim" else LIT)))
		line.add_child(v)
		_rows.add_child(line)

	_ap_lbl.text = "+%d achievement points banked this run" % ap_earned
	if new_achs.is_empty():
		_ach_lbl.text = "No new entries in the Ticker. The dungeon noticed anyway."
	else:
		_ach_lbl.text = "TICKER  " + " · ".join(new_achs)

func close() -> void:
	_open = false
	Sfx.play("back", -10.0)
	visible = false

func is_open() -> bool:
	return _open

func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	var k := Pad.k_of(event)
	if k == 0:
		return
	if k == KEY_R:
		get_viewport().set_input_as_handled()
		retry_pressed.emit()
	elif k == KEY_L:
		get_viewport().set_input_as_handled()
		lobby_pressed.emit()
	elif k == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()
