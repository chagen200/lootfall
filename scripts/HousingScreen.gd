extends CanvasLayer
const UIAnim := preload("res://scripts/UIAnim.gd")
## YOUR HOUSE - the surface's housing desk. Same rules the dungeon door obeys
## (Safehouse.gd owns them), but paid in BANKED credits because on the surface there
## is no run gold to spend: a house bought in town is the permanent version of the
## claim you can also make mid-floor with loot in hand. Claim, then fit the add-ons.
##
## Nothing here is a new mechanic - it writes GameState.safehouse_owned and
## safehouse_addons, the exact two fields the floor door and the house interior read.

const SAFEHOUSE := preload("res://scripts/Safehouse.gd")
const Chrome := preload("res://scripts/Chrome.gd")

signal closed

var _sel := 0
var _msg := ""
var _msg_t := 0.0

var _root: Control
var _head_r: Label
var _rows: Array[Label] = []
var _detail: Label
var _totals: Label

func _ready() -> void:
	layer = 26
	add_to_group("menu_open")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_refresh()

	UIAnim.open(self)
func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var bg := ColorRect.new()
	bg.color = Color(0.025, 0.025, 0.04, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)

	var panel := Panel.new()
	panel.position = Vector2(84, 40)
	panel.size = Vector2(1112, 626)
	panel.add_theme_stylebox_override("panel", Chrome.panel(Color(0.05, 0.055, 0.07), Color(0.42, 0.34, 0.20), 6, 2))
	_root.add_child(panel)

	var head := _mk(Vector2(26, 16), Vector2(700, 40), 30, Color(1.0, 0.85, 0.45))
	head.text = "YOUR HOUSE  -  a foothold in the deep"
	panel.add_child(head)

	_head_r = _mk(Vector2(700, 22), Vector2(386, 32), 20, Color(0.75, 0.85, 0.6))
	_head_r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel.add_child(_head_r)

	var sub := _mk(Vector2(26, 60), Vector2(1060, 24), 16, Color(0.55, 0.55, 0.62))
	sub.text = "Claim it once and it waits on every floor, every dive - for the whole party."
	panel.add_child(sub)

	for i in SAFEHOUSE.ADDONS.size() + 1:
		var l := _mk(Vector2(26, 96 + i * 44), Vector2(1060, 40), 19, Color(0.88, 0.88, 0.92))
		_rows.append(l)
		panel.add_child(l)

	var div := ColorRect.new()
	div.color = Color(0.22, 0.22, 0.26, 0.8)
	div.position = Vector2(26, 96 + (SAFEHOUSE.ADDONS.size() + 1) * 44 + 8)
	div.size = Vector2(1060, 1)
	panel.add_child(div)
	var y0: float = div.position.y + 12.0

	_totals = _mk(Vector2(26, y0), Vector2(1060, 30), 17, Color(0.62, 0.88, 1.0))
	panel.add_child(_totals)

	_detail = _mk(Vector2(26, y0 + 38), Vector2(1060, 82), 18, Color(0.72, 0.72, 0.8))
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_detail)

	var hint := _mk(Vector2(26, 578), Vector2(1060, 26), 15, Color(0.5, 0.5, 0.58))
	hint.text = "W/S select   ENTER buy   ESC close"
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

## Row 0 is the claim (only while unowned); 1..N are the add-ons in build order.
func _row_count() -> int:
	return SAFEHOUSE.ADDONS.size() + (0 if bool(GameState.safehouse_owned) else 1)

func _claim_row() -> bool:
	return not bool(GameState.safehouse_owned)

func _addon_index(row: int) -> int:
	return row - 1 if _claim_row() else row

func _buy(row: int) -> void:
	if _claim_row() and row == 0:
		var price: int = SAFEHOUSE.CLAIM_PRICE
		if GameState.credits < price:
			_msg = "A house costs %dc - you have %dc banked." % [price, GameState.credits]
		else:
			GameState.credits -= price
			GameState.safehouse_owned = true
			GameState.safehouse_depth = maxi(GameState.safehouse_depth, GameState.best_floor)
			GameState.save_game()
			_msg = "CLAIMED - the house is yours on every floor, every dive, whole party."
		_msg_t = 2.6
		_refresh()
		return
	var a: Dictionary = SAFEHOUSE.ADDONS[_addon_index(row)]
	var id := String(a["id"])
	if not bool(GameState.safehouse_owned):
		_msg = "Claim the house first."
		_msg_t = 2.0
		_refresh()
		return
	if SAFEHOUSE.has(GameState.safehouse_addons, id):
		_msg = "%s is already fitted." % String(a["name"])
		_msg_t = 2.0
		_refresh()
		return
	var price2 := int(a["price"])
	if GameState.credits < price2:
		_msg = "%s costs %dc (you have %dc)." % [String(a["name"]), price2, GameState.credits]
		_msg_t = 2.4
		_refresh()
		return
	GameState.credits -= price2
	GameState.safehouse_addons[id] = true
	GameState.save_game()
	_msg = "FITTED %s - %s." % [String(a["name"]), String(a["blurb"])]
	_msg_t = 2.6
	_refresh()

func _refresh() -> void:
	if not is_instance_valid(_head_r):
		return
	_head_r.text = "%dc banked" % GameState.credits
	var n := _row_count()
	_sel = clampi(_sel, 0, maxi(0, n - 1))
	for i in _rows.size():
		var l: Label = _rows[i]
		if i >= n:
			l.text = ""
			continue
		var mark := ">" if i == _sel else " "
		if _claim_row() and i == 0:
			var owned_col := Color(0.55, 0.72, 0.55)
			l.text = "%s %s  %s  %s" % [mark, _pad("Claim the house", 16), _pad("%dc" % SAFEHOUSE.CLAIM_PRICE, 7), "a doorway that stops the collapse and the monsters"]
			l.add_theme_color_override("font_color", owned_col if false else (Color(1.0, 0.92, 0.55) if i == _sel else Color(0.88, 0.88, 0.92)))
			continue
		var a: Dictionary = SAFEHOUSE.ADDONS[_addon_index(i)]
		var id := String(a["id"])
		var owned: bool = SAFEHOUSE.has(GameState.safehouse_addons, id)
		var price := int(a["price"])
		var tag := "OWNED" if owned else "%dc" % price
		l.text = "%s %s  %s  %s" % [mark, _pad(String(a["name"]), 16), _pad(tag, 7), String(a["blurb"])]
		var col := Color(0.88, 0.88, 0.92)
		if owned:
			col = Color(0.55, 0.72, 0.55)
		elif i == _sel:
			col = Color(1.0, 0.92, 0.55)
		elif price > GameState.credits:
			col = Color(0.62, 0.55, 0.55)
		l.add_theme_color_override("font_color", col)

	var built := 0
	for a2 in SAFEHOUSE.ADDONS:
		if SAFEHOUSE.has(GameState.safehouse_addons, String(a2["id"])):
			built += 1
	if bool(GameState.safehouse_owned):
		_totals.text = "OWNED  -  %d of %d fittings built  -  deepest claim on floor %d" % [built, SAFEHOUSE.ADDONS.size(), maxi(GameState.safehouse_depth, 1)]
	else:
		_totals.text = "NO HOUSE YET  -  %dc claims it for good (find it on any floor and it costs run gold instead)" % SAFEHOUSE.CLAIM_PRICE

	if _msg != "":
		_detail.text = _msg
		_detail.add_theme_color_override("font_color", Color(0.95, 0.72, 0.45))
	elif bool(GameState.safehouse_owned):
		_detail.text = "A house you own stops the collapse clock while you stand in it, patches you up, and holds monsters off a ward ring - the casual answer to the deep floors. Press E at your door on any floor to walk inside."
		_detail.add_theme_color_override("font_color", Color(0.72, 0.72, 0.8))
	else:
		_detail.text = "A doorway is a doorway - even a vacant house shelters you. But only YOUR house stops the clock, regrows you and wards the monsters off."
		_detail.add_theme_color_override("font_color", Color(0.72, 0.72, 0.8))

func _unhandled_input(event: InputEvent) -> void:
	var k := Pad.k_of(event)
	if k == 0:
		return
	var n := _row_count()
	match k:
		KEY_W, KEY_UP:
			_sel = wrapi(_sel - 1, 0, maxi(1, n))
			_msg = ""
			_refresh()
		KEY_S, KEY_DOWN:
			_sel = wrapi(_sel + 1, 0, maxi(1, n))
			_msg = ""
			_refresh()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			_buy(_sel)
		KEY_ESCAPE, KEY_H, KEY_Q:
			closed.emit()
			queue_free()
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _msg_t > 0.0:
		_msg_t -= delta
		if _msg_t <= 0.0:
			_msg = ""
			_refresh()
