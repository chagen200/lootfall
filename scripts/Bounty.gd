extends CanvasLayer
const UIAnim := preload("res://scripts/UIAnim.gd")
## Bounty board overlay - the lobby face of the grind.
## Shows a rolling board of repeatable contracts, lets you take up to three,
## and shows the ones you owe progress on. State lives in GameState so a
## contract survives quitting the game and shows up mid-run in the HUD.

const Quests := preload("res://scripts/Quests.gd")

signal closed

var depth := 1
var salt := 0
var _offers: Array = []
var _sel := 0
var _msg := ""
var _msg_t := 0.0

var _root: Control
var _head_r: Label
var _rows: Array[Label] = []
var _active: Array[Label] = []
var _detail: Label

func _ready() -> void:
	layer = 26
	add_to_group("menu_open")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_offers = Quests.board(depth, 6, salt)
	_build()
	_refresh()
	UIAnim.open(self)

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
	panel.position = Vector2(84, 30)
	panel.size = Vector2(1112, 646)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.055, 0.07, 1.0)
	sb.border_color = Color(0.22, 0.32, 0.42, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	_root.add_child(panel)

	var head := _mk(Vector2(26, 16), Vector2(700, 40), 30, Color(0.62, 0.88, 1.0))
	head.text = "BOUNTY BOARD  -  Depth %d" % depth
	panel.add_child(head)

	_head_r = _mk(Vector2(720, 22), Vector2(366, 32), 20, Color(0.75, 0.85, 0.6))
	_head_r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel.add_child(_head_r)

	var sub := _mk(Vector2(26, 60), Vector2(1060, 24), 16, Color(0.55, 0.55, 0.62))
	sub.text = "Repeatable contracts. Take up to %d - they pay straight into your XP track and bank." % GameState.MAX_BOUNTIES
	panel.add_child(sub)

	for i in 6:
		var l := _mk(Vector2(26, 96 + i * 46), Vector2(1060, 42), 19, Color(0.88, 0.88, 0.92))
		_rows.append(l)
		panel.add_child(l)

	var div := ColorRect.new()
	div.color = Color(0.22, 0.32, 0.42, 0.6)
	div.position = Vector2(26, 384)
	div.size = Vector2(1060, 2)
	panel.add_child(div)

	var act := _mk(Vector2(26, 396), Vector2(700, 26), 18, Color(0.62, 0.88, 1.0))
	act.text = "IN YOUR POCKET"
	panel.add_child(act)

	for i in 3:
		var l2 := _mk(Vector2(26, 426 + i * 34), Vector2(1060, 30), 17, Color(0.8, 0.85, 0.8))
		_active.append(l2)
		panel.add_child(l2)

	_detail = _mk(Vector2(26, 536), Vector2(1060, 50), 18, Color(0.72, 0.72, 0.8))
	panel.add_child(_detail)

	var hint := _mk(Vector2(26, 596), Vector2(1060, 26), 15, Color(0.5, 0.5, 0.58))
	hint.text = "W/S select   ENTER take contract   X abandon selected   R reroll board   ESC close"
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

func _taken(q: Dictionary) -> bool:
	return GameState.has_bounty(String(q.get("id", "")))

func _line(i: int) -> String:
	var q: Dictionary = _offers[i]
	var mark := ">" if i == _sel else " "
	var tag := "TAKEN" if _taken(q) else "%dg" % int(q["gold"])
	return "%s %s %s%dxp  %s  %s" % [
		mark, _pad(String(q["title"]), 17), _pad(tag, 6), int(q["xp"]), _pad("d%d" % int(q["depth"]), 4), String(q["desc"])]

func _refresh() -> void:
	if not is_instance_valid(_head_r):
		return
	_head_r.text = "LEVEL %d   %d/%d xp   %d done" % [
		GameState.level(), GameState.xp_into_level(), GameState.XP_PER_LEVEL, GameState.bounties_done]
	for i in _rows.size():
		var l := _rows[i]
		if i >= _offers.size():
			l.text = ""
			continue
		l.text = _line(i)
		var q: Dictionary = _offers[i]
		var col := Color(0.88, 0.88, 0.92)
		if i == _sel:
			col = Color(1.0, 0.92, 0.55)
		elif _taken(q):
			col = Color(0.45, 0.55, 0.45)
		l.add_theme_color_override("font_color", col)
	var shown := 0
	for q in GameState.bounties:
		if shown >= _active.size():
			break
		var prog := GameState.bounty_progress(q)
		_active[shown].text = "%s  %d/%d   +%dxp +%dg" % [
			_pad(String(q["title"]), 17), prog, int(q["need"]), int(q["xp"]), int(q["gold"])]
		shown += 1
	for i in range(shown, _active.size()):
		_active[i].text = "" if i > 0 else "Nothing taken yet - the board pays for work you were doing anyway."
	if _msg != "":
		_detail.text = _msg
		_detail.add_theme_color_override("font_color", Color(0.95, 0.62, 0.45))
	elif _sel < _offers.size():
		var q2: Dictionary = _offers[_sel]
		if _taken(q2):
			_detail.text = "Already in your pocket - track it below."
		elif GameState.bounties.size() >= GameState.MAX_BOUNTIES:
			_detail.text = "Pocket full (%d/%d). Abandon one or finish it first." % [GameState.bounties.size(), GameState.MAX_BOUNTIES]
		else:
			_detail.text = "ENTER takes %s: %s  +%dxp, +%dg on turn-in." % [
				String(q2["title"]), String(q2["desc"]), int(q2["xp"]), int(q2["gold"])]
		_detail.add_theme_color_override("font_color", Color(0.72, 0.72, 0.8))

func _take(i: int) -> void:
	if i >= _offers.size():
		return
	var q: Dictionary = _offers[i]
	if _taken(q):
		_msg = "Already taken."
	elif not GameState.accept_bounty(q):
		_msg = "Pocket full (%d)." % GameState.MAX_BOUNTIES
	else:
		_msg = "Taken: %s" % String(q["title"])
	_msg_t = 2.0
	_refresh()

func _abandon_sel() -> void:
	if GameState.bounties.is_empty():
		_msg = "Nothing to abandon."
	else:
		var q: Dictionary = GameState.bounties[mini(_sel, GameState.bounties.size() - 1)]
		GameState.abandon_bounty(String(q["id"]))
		_msg = "Abandoned %s." % String(q["title"])
	_msg_t = 2.0
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	var k := Pad.k_of(event)
	if k != 0:
		match k:
			KEY_W, KEY_UP:
				_sel = wrapi(_sel - 1, 0, maxi(_offers.size(), 1))
				_msg = ""
				_refresh()
			KEY_S, KEY_DOWN:
				_sel = wrapi(_sel + 1, 0, maxi(_offers.size(), 1))
				_msg = ""
				_refresh()
			KEY_ENTER, KEY_KP_ENTER:
				_take(_sel)
			KEY_X, KEY_DELETE, KEY_BACKSPACE:
				_abandon_sel()
			KEY_R:
				salt += 1
				_offers = Quests.board(depth, 6, salt)
				_sel = 0
				_msg = "Rerolled the board."
				_msg_t = 2.0
				_refresh()
			KEY_ESCAPE, KEY_Q:
				closed.emit()
				queue_free()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _msg_t > 0.0:
		_msg_t -= delta
		if _msg_t <= 0.0:
			_msg = ""
			_refresh()
