extends CanvasLayer
## FIRST DIVE - the four objectives that teach the loop (move / kill / drink / decide).
## Ticks live in the real game state, so it can only say done when the player
## actually did the thing. Shows once per save (GameState.first_run_done).

signal finished

var kills := 0
## Seeded from the HUD's own goal the moment the board is built, so the board can
## never promise a different number than the counter beside it.
var kills_goal := 10
var move_done := false
var drink_done := false
var decide_done := false
var _kill_done := false
var _closing := false
var _close_at := 0.0

var _panel: ColorRect
var _title: Label
var _rows: Array[Label] = []
var _hint: Label
var _t := 0.0

const GOLD := Color(0.95, 0.80, 0.42)
const LIT := Color(0.86, 0.92, 0.98)
const DIM := Color(0.52, 0.60, 0.69)
const HINT := Color(0.80, 0.86, 0.94)

func _ready() -> void:
	layer = 9
	_panel = ColorRect.new()
	_panel.position = Vector2(952, 10)
	_panel.size = Vector2(312, 144)
	_panel.color = Color(0.05, 0.06, 0.09, 0.82)
	add_child(_panel)

	_title = Label.new()
	_title.position = Vector2(966, 16)
	_title.add_theme_font_size_override("font_size", 15)
	_title.add_theme_color_override("font_color", GOLD)
	_title.text = "FIRST DIVE"
	add_child(_title)

	for i in 4:
		var l := Label.new()
		l.position = Vector2(966, 40 + 24 * i)
		l.add_theme_font_size_override("font_size", 16)
		add_child(l)
		_rows.append(l)

	_hint = Label.new()
	_hint.position = Vector2(966, 160)
	_hint.size = Vector2(312, 34)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_font_size_override("font_size", 13)
	_hint.add_theme_color_override("font_color", HINT)
	add_child(_hint)

	_refresh()

func _process(delta: float) -> void:
	_t += delta
	if _title != null and not _closing:
		_title.modulate.a = 0.70 + 0.30 * absf(sin(_t * 1.6))
	if _closing:
		# a CanvasLayer has no modulate of its own - fade the panel and its rows
		var a := clampf(1.0 - (_t - _close_at - 0.6) / 0.35, 0.0, 1.0)
		for c in get_children():
			if c is CanvasItem:
				c.modulate.a = a
		if _t > _close_at + 1.1:
			queue_free()

func step(key: String) -> void:
	match key:
		"move":
			if move_done:
				return
			move_done = true
		"drink":
			if drink_done:
				return
			drink_done = true
		"decide":
			if decide_done:
				return
			decide_done = true
		_:
			return
	_refresh()

func add_kill() -> void:
	kills += 1
	if kills >= kills_goal and not _kill_done:
		_kill_done = true
	_refresh()

func all_done() -> bool:
	return move_done and _kill_done and drink_done and decide_done

func _refresh() -> void:
	if _rows.is_empty():
		return
	_set_row(0, move_done, "MOVE", "WASD to walk")
	_set_row(1, _kill_done, "CLEAR %d" % kills_goal, "%d / %d down" % [mini(kills, kills_goal), kills_goal])
	_set_row(2, drink_done, "DRINK", "keys 1-4 open your pack")
	_set_row(3, decide_done, "DECIDE", "bank it or go deeper")
	if all_done():
		_hint.text = ""
	elif not move_done:
		_hint.text = "the halls are dark - keep moving"
	elif not _kill_done:
		_hint.text = "left click / J swings at whatever crawls"
	elif not drink_done:
		_hint.text = "the intake left one vial in your pack - press 1"
	else:
		_hint.text = "stand on a lit stair: E banks gold, Q goes deeper"
	if all_done() and not _closing:
		_closing = true
		_close_at = _t
		finished.emit()          # the fade + free runs in _process, so it needs no tween

func _set_row(i: int, done: bool, label: String, detail: String) -> void:
	var l: Label = _rows[i]
	if done:
		l.text = "x  " + label
		l.add_theme_color_override("font_color", DIM)
	else:
		l.text = "-  " + label + "   (" + detail + ")"
		l.add_theme_color_override("font_color", LIT)
