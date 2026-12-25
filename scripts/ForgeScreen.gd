extends CanvasLayer
const UIAnim := preload("res://scripts/UIAnim.gd")
## The Forge overlay - spent credits become steel that outlives the run.
## Every owned item can be tempered up to level 5. Each level past the first
## adds 25% to the item's per-stat bonuses, folded in by Items.with_level()
## the moment the next dive starts. Levels live in GameState.gear_levels.

signal closed

const Items := preload("res://scripts/Items.gd")

var _sel := 0
var _msg := ""
var _msg_t := 0.0
var _ids: Array = []          # owned item ids, sorted by slot then name
var _win := 0                 # first visible row

var _root: Control
var _head_r: Label
var _rows: Array[Label] = []
var _detail: Label
var _totals: Label

const ROWS_SHOWN := 10
const ROW_H := 30

func _ready() -> void:
	layer = 26
	add_to_group("menu_open")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ids = _collect()
	_build()
	_refresh()
	UIAnim.open(self)

## Owned gear, ordered by slot then name so the list never jumps around.
func _collect() -> Array:
	var out: Array = []
	for id in GameState.owned:
		out.append(String(id))
	out.sort_custom(func(a, b) -> bool:
		var ia := Items.get_item(String(a))
		var ib := Items.get_item(String(b))
		if ia.is_empty() or ib.is_empty():
			return false
		var sa := String(ia.get("slot", ""))
		var sb := String(ib.get("slot", ""))
		if sa != sb:
			return sa < sb
		return String(ia.get("name", "")) < String(ib.get("name", ""))
	)
	return out

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.035, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)

	var panel := Panel.new()
	panel.position = Vector2(84, 40)
	panel.size = Vector2(1112, 626)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.055, 0.07, 1.0)
	sb.border_color = Color(0.55, 0.30, 0.16, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	_root.add_child(panel)

	var head := _mk(Vector2(26, 16), Vector2(700, 40), 30, Color(1.0, 0.62, 0.35))
	head.text = "THE FORGE  -  temper your gear"
	panel.add_child(head)

	_head_r = _mk(Vector2(700, 22), Vector2(386, 32), 20, Color(0.75, 0.85, 0.6))
	_head_r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel.add_child(_head_r)

	var sub := _mk(Vector2(26, 60), Vector2(1060, 24), 16, Color(0.55, 0.55, 0.62))
	sub.text = "Banked credits only - each level adds +25% to an item's stats, forever."
	panel.add_child(sub)

	for i in ROWS_SHOWN:
		var l := _mk(Vector2(26, 96 + i * ROW_H), Vector2(1060, 28), 18, Color(0.88, 0.88, 0.92))
		_rows.append(l)
		panel.add_child(l)

	var div := ColorRect.new()
	div.color = Color(0.22, 0.22, 0.26, 0.8)
	div.position = Vector2(26, 96 + ROWS_SHOWN * ROW_H + 8)
	div.size = Vector2(1060, 1)
	panel.add_child(div)

	_totals = _mk(Vector2(26, 96 + ROWS_SHOWN * ROW_H + 18), Vector2(1060, 40), 17, Color(0.62, 0.88, 1.0))
	panel.add_child(_totals)

	_detail = _mk(Vector2(26, 96 + ROWS_SHOWN * ROW_H + 62), Vector2(1060, 76), 18, Color(0.72, 0.72, 0.8))
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_detail)

	var hint := _mk(Vector2(26, 574), Vector2(1060, 26), 15, Color(0.5, 0.5, 0.58))
	hint.text = "W/S select   ENTER temper   ESC close   (F opens this inside your house)"
	panel.add_child(hint)

func _mk(pos: Vector2, size: Vector2, px: int, col: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = size
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	return l

func _pad(s: String, n: int) -> String:
	while s.length() < n:
		s += " "
	return s

func _temper(i: int) -> void:
	if i < 0 or i >= _ids.size():
		return
	var id := String(_ids[i])
	var it := Items.get_item(id)
	if it.is_empty():
		return
	var lv := GameState.gear_level(id)
	if lv >= GameState.GEAR_MAX_LEVEL:
		_msg = "%s is fully tempered - level %d is the ceiling." % [String(it.get("name", id)), lv]
	else:
		var paid := GameState.forge_upgrade(id)
		if paid < 0:
			_msg = "Need %dg to temper %s to level %d." % [GameState.forge_cost(id), String(it.get("name", id)), lv + 1]
		else:
			_msg = "%s tempered to level %d for %dg. It rides into the next dive." % [
				String(it.get("name", id)), lv + 1, paid]
	_msg_t = 2.4
	_refresh()

func _refresh() -> void:
	if not is_instance_valid(_head_r):
		return
	_head_r.text = "%dg banked" % GameState.credits

	var n := _ids.size()
	_win = clampi(_sel - (ROWS_SHOWN / 2), 0, maxi(0, n - ROWS_SHOWN))
	for i in ROWS_SHOWN:
		var idx := _win + i
		if idx < n:
			var id := String(_ids[idx])
			var it := Items.get_item(id)
			var lv := GameState.gear_level(id)
			var cost := GameState.forge_cost(id)
			var pips := ""
			for r in GameState.GEAR_MAX_LEVEL:
				pips += "\u25A0" if r < lv else "\u25A1"
			var mark := ">" if idx == _sel else " "
			var price := "MAX" if cost < 0 else "%dg" % cost
			_rows[i].text = "%s %s  [%s]  %s  Lv%d  %s" % [
				mark, _pad(String(it.get("name", id)), 18), _pad(String(it.get("slot", "?")), 6),
				pips, lv, _pad(price, 7)]
			var col := Color(0.88, 0.88, 0.92)
			if cost < 0:
				col = Color(0.55, 0.72, 0.55)
			elif idx == _sel:
				col = Color(1.0, 0.92, 0.55)
			elif cost > GameState.credits:
				col = Color(0.62, 0.55, 0.55)
			_rows[i].add_theme_color_override("font_color", col)
		else:
			_rows[i].text = ""

	# forge totals: levels bought across the pack
	var levels := 0
	var items_t := 0
	for id in GameState.gear_levels:
		var lv := int(GameState.gear_levels[id])
		if lv > 1:
			levels += lv - 1
			items_t += 1
	_totals.text = "FORGE: %d temper levels bought across %d items - every level survives death." % [levels, items_t]

	if _msg != "":
		_detail.text = _msg
		_detail.add_theme_color_override("font_color", Color(0.95, 0.72, 0.45))
	elif _sel < n:
		var id2 := String(_ids[_sel])
		var it2 := Items.get_item(id2)
		if it2.is_empty():
			_detail.text = ""
		else:
			var lv2 := GameState.gear_level(id2)
			var cost2 := GameState.forge_cost(id2)
			if cost2 < 0:
				_detail.text = "%s is finished - level %d." % [String(it2.get("name", id2)), lv2]
			else:
				_detail.text = "%s (%s): %s. Level %d adds +25%% per level to its stats. Next: %dg, bank holds %dg." % [
					String(it2.get("name", id2)), String(it2.get("slot", "?")),
					String(it2.get("blurb", "")), lv2, cost2, GameState.credits]
			_detail.add_theme_color_override("font_color", Color(0.72, 0.72, 0.8))
	else:
		_detail.text = "The forge is cold - nothing in the pack to temper. Loot it first."
		_detail.add_theme_color_override("font_color", Color(0.72, 0.72, 0.8))

func _unhandled_input(event: InputEvent) -> void:
	var k := Pad.k_of(event)
	if k != 0:
		match k:
			KEY_W, KEY_UP:
				_sel = wrapi(_sel - 1, 0, maxi(1, _ids.size()))
				_msg = ""
				_refresh()
			KEY_S, KEY_DOWN:
				_sel = wrapi(_sel + 1, 0, maxi(1, _ids.size()))
				_msg = ""
				_refresh()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_temper(_sel)
			KEY_ESCAPE, KEY_Q, KEY_F:
				closed.emit()
				queue_free()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _msg_t > 0.0:
		_msg_t -= delta
		if _msg_t <= 0.0:
			_msg = ""
			_refresh()