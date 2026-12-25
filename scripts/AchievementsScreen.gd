extends CanvasLayer
const UIAnim := preload("res://scripts/UIAnim.gd")
## THE TICKER - the achievement sheet.
## Pure read-out: Achievements.gd owns the defs and the counters, this only draws
## them. 24 to a page in a 3x8 grid, A/D to flip, grouped by category colour so a
## glance tells you where you are thin.

const COLS := 3
const ROWS := 8
const PER_PAGE := COLS * ROWS
const PAGE_W := 348.0
const CELL_H := 58.0

signal closed

var _page := 0
var _ids: Array = []
var _cells: Array = []      # { rect, name_lbl, bar_fill, bar_bg, prog_lbl, icon_lbl }
var _head: Label
var _page_lbl: Label

func _ready() -> void:
	layer = 27
	add_to_group("menu_open")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ids = Achievements.all_ids()
	_build()
	_refresh()
	UIAnim.open(self)

func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var bg := ColorRect.new()
	bg.color = Color(0.015, 0.015, 0.025, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)

	var panel := Panel.new()
	panel.position = Vector2(48, 26)
	panel.size = Vector2(1184, 668)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.045, 0.042, 0.06, 1.0)
	sb.border_color = Color(0.34, 0.24, 0.42, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	root.add_child(panel)

	var title := _label(Vector2(28, 16), Vector2(600, 40), 30, Color(0.85, 0.72, 1.0))
	title.text = "THE TICKER"
	panel.add_child(title)

	_head = _label(Vector2(28, 56), Vector2(700, 26), 14, Color(0.62, 0.6, 0.72))
	panel.add_child(_head)

	_page_lbl = _label(Vector2(1000, 24), Vector2(160, 26), 15, Color(0.62, 0.6, 0.72))
	_page_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel.add_child(_page_lbl)

	for i in PER_PAGE:
		var c := i % COLS
		var r := int(i / COLS)
		var pos := Vector2(24 + float(c) * (PAGE_W + 16.0), 92.0 + float(r) * (CELL_H + 6.0))
		var cell := Panel.new()
		cell.position = pos
		cell.size = Vector2(PAGE_W, CELL_H)
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color(0.075, 0.07, 0.095, 1.0)
		csb.border_color = Color(0.14, 0.13, 0.18, 1.0)
		csb.set_border_width_all(1)
		csb.set_corner_radius_all(4)
		cell.add_theme_stylebox_override("panel", csb)
		panel.add_child(cell)

		var name_lbl := _label(Vector2(10, 5), Vector2(PAGE_W - 20.0, 20), 14, Color(0.72, 0.7, 0.8))
		name_lbl.clip_text = true
		cell.add_child(name_lbl)

		var prog_lbl := _label(Vector2(10, 24), Vector2(PAGE_W - 20.0, 16), 11, Color(0.5, 0.48, 0.6))
		prog_lbl.clip_text = true
		cell.add_child(prog_lbl)

		var bar_bg := ColorRect.new()
		bar_bg.position = Vector2(10, 44)
		bar_bg.size = Vector2(PAGE_W - 20.0, 5)
		bar_bg.color = Color(0.14, 0.13, 0.18, 1.0)
		cell.add_child(bar_bg)

		var bar_fill := ColorRect.new()
		bar_fill.position = Vector2(10, 44)
		bar_fill.size = Vector2(0, 5)
		bar_fill.color = Color(0.55, 0.42, 0.9, 1.0)
		cell.add_child(bar_fill)

		_cells.append({
			"cell": cell, "name": name_lbl, "prog": prog_lbl,
			"fill": bar_fill, "barbg": bar_bg,
		})

	var hint := _label(Vector2(28, 628), Vector2(1120, 22), 13, Color(0.45, 0.43, 0.55))
	hint.text = "A / D  page     T  close     unlocks pay Achievement Points the moment they land"
	panel.add_child(hint)

func _label(pos: Vector2, size: Vector2, px: int, col: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = size
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	return l

func _cat_color(cat: String) -> Color:
	match cat:
		"combat": return Color(0.9, 0.36, 0.36)
		"greed": return Color(0.95, 0.78, 0.32)
		"death": return Color(0.62, 0.45, 0.72)
		"depth": return Color(0.42, 0.72, 0.95)
		"weird": return Color(0.45, 0.9, 0.6)
		"mastery": return Color(0.95, 0.55, 0.85)
	return Color(0.8, 0.8, 0.8)

func _refresh() -> void:
	var pages := maxi(1, int(ceil(float(_ids.size()) / float(PER_PAGE))))
	_page = clampi(_page, 0, pages - 1)
	_head.text = "%d / %d unlocked     %d achievement points     %d lifetime kills     deepest floor %d" % [
		Achievements.count(), Achievements.total(), GameState.achievement_points,
		int(GameState.stats.get("kills", 0)), int(GameState.stats.get("depth", 0))]
	_page_lbl.text = "page %d/%d" % [_page + 1, pages]

	for i in PER_PAGE:
		var c: Dictionary = _cells[i]
		var idx := _page * PER_PAGE + i
		var cell: Panel = c["cell"]
		if idx >= _ids.size():
			cell.visible = false
			continue
		cell.visible = true
		var id: String = _ids[idx]
		var d: Dictionary = Achievements.def_of(id)
		var on := Achievements.is_unlocked(id)
		var col := _cat_color(String(d.get("cat", "")))
		var name_lbl: Label = c["name"]
		name_lbl.text = ("* " if on else "") + String(d.get("name", id))
		name_lbl.add_theme_color_override("font_color", col if on else Color(0.6, 0.58, 0.7))
		var prog_lbl: Label = c["prog"]
		var ptxt := Achievements.progress_text(id)
		if on:
			prog_lbl.text = "+%d AP   %s" % [int(d.get("ap", 0)), String(d.get("desc", ""))]
			prog_lbl.add_theme_color_override("font_color", Color(0.55, 0.52, 0.62))
		elif ptxt != "":
			prog_lbl.text = "%s   +%d AP" % [ptxt, int(d.get("ap", 0))]
			prog_lbl.add_theme_color_override("font_color", Color(0.5, 0.48, 0.6))
		else:
			prog_lbl.text = "one-shot   +%d AP   %s" % [int(d.get("ap", 0)), String(d.get("desc", ""))]
			prog_lbl.add_theme_color_override("font_color", Color(0.45, 0.43, 0.55))
		var fill: ColorRect = c["fill"]
		var barbg: ColorRect = c["barbg"]
		var p := Achievements.progress(id)
		barbg.visible = not on
		fill.visible = true
		if on:
			fill.size = Vector2(PAGE_W - 20.0, 5)
			fill.color = Color(0.92, 0.76, 0.34, 0.7)
		else:
			fill.size = Vector2((PAGE_W - 20.0) * p, 5)
			fill.color = col
		cell.modulate = Color(1, 1, 1, 1) if on else Color(0.9, 0.9, 0.96, 0.82)

func _close() -> void:
	Sfx.play("back", -10.0)
	closed.emit()
	queue_free()

func _unhandled_input(event: InputEvent) -> void:
	var k := Pad.k_of(event)
	if k == 0:
		return
	if k == KEY_A or k == KEY_LEFT:
		_page -= 1
		_refresh()
		get_viewport().set_input_as_handled()
	elif k == KEY_D or k == KEY_RIGHT:
		_page += 1
		_refresh()
		get_viewport().set_input_as_handled()
	elif k == KEY_T or k == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()
