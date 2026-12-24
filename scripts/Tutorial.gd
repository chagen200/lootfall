extends CanvasLayer
## FIRST DIVE - the five objectives that teach the loop (move / kill / drink / find
## the stair / decide). The fourth is the one nobody guesses: the way down is not
## marked, and the bell is the only thing that points at it.
## Ticks live in the real game state, so it can only say done when the player
## actually did the thing. Shows once per save (GameState.first_run_done).

signal finished
signal stepped

var kills := 0
## Seeded from the HUD's own goal the moment the board is built, so the board can
## never promise a different number than the counter beside it.
var kills_goal := 10
## FLOOR ZERO mode: the same board teaches the SURFACE instead of the dive. The five
## flags are reused with new copy: move / train at the dummies / dash / look around
## town (open any stall) / descend the stairs. Game sets this before the board enters
## the tree. In dive mode the same five flags are move / clear / drink / find the stair
## / decide.
var surface := false
var move_done := false
var hunt_done := false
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

## The board sizes itself to its longest line: a five-step loop with a stair hint in
## it runs wider than the old four-step plate, and clipping a note mid-word taught
## the player nothing (2026-12-23).
const PLATE := Vector2(660, 330)

const GOLD := Color(0.95, 0.80, 0.42)
const LIT := Color(0.86, 0.92, 0.98)
const DIM := Color(0.52, 0.60, 0.69)
const HINT := Color(0.80, 0.86, 0.94)

func _ready() -> void:
	layer = 9
	_panel = ColorRect.new()
	_panel.position = Vector2(PLATE.x, 10)
	_panel.size = Vector2(PLATE.y, 206)
	_panel.color = Color(0.05, 0.06, 0.09, 0.82)
	add_child(_panel)

	_title = Label.new()
	_title.position = Vector2(PLATE.x + 14, 16)
	_title.add_theme_font_size_override("font_size", 15)
	_title.add_theme_color_override("font_color", GOLD)
	_title.text = "FIRST DIVE"
	add_child(_title)

	for i in 5:
		var l := Label.new()
		l.position = Vector2(PLATE.x + 14, 40 + 24 * i)
		l.add_theme_font_size_override("font_size", 16)
		add_child(l)
		_rows.append(l)

	_hint = Label.new()
	_hint.position = Vector2(PLATE.x + 14, 166)
	_hint.size = Vector2(PLATE.y - 28, 38)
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
		"hunt":
			if hunt_done:
				return
			hunt_done = true
		"decide":
			if decide_done:
				return
			decide_done = true
		_:
			return
	stepped.emit()
	_refresh()

func add_kill() -> void:
	kills += 1
	if kills >= kills_goal and not _kill_done:
		_kill_done = true
	_refresh()

func all_done() -> bool:
	return move_done and _kill_done and drink_done and hunt_done and decide_done

func _refresh() -> void:
	if _rows.is_empty():
		return
	if surface:
		_title.text = "FLOOR ZERO"
		_set_row(0, move_done, "MOVE", "WASD to walk")
		_set_row(1, _kill_done, "TRAIN %d" % kills_goal, "%d / %d dummies down" % [mini(kills, kills_goal), kills_goal])
		_set_row(2, drink_done, "DASH", "shift or B")
		_set_row(3, hunt_done, "LOOK AROUND", "press E at any stall")
		_set_row(4, decide_done, "DESCEND", "press E on the stairwell")
		if all_done():
			_hint.text = "that's the loop - the stairs are the only way down"
		elif not move_done:
			_hint.text = "walk the plaza - WASD (or the pad on a phone)"
		elif not _kill_done:
			_hint.text = "walk up to the training yard and swing at the straw"
		elif not drink_done:
			_hint.text = "dash with shift, or the B button"
		elif not hunt_done:
			_hint.text = "approach any stall until it lights up, then press E"
		else:
			_hint.text = "walk to the stairwell in the plaza and press E to descend"
	else:
		_title.text = "FIRST DIVE"
		_set_row(0, move_done, "MOVE", "WASD to walk")
		_set_row(1, _kill_done, "CLEAR %d" % kills_goal, "%d / %d down" % [mini(kills, kills_goal), kills_goal])
		_set_row(2, drink_done, "DRINK", "keys 1-4 open your pack")
		_set_row(3, hunt_done, "FIND THE STAIR", "follow the bell")
		_set_row(4, decide_done, "DECIDE", "bank it or go deeper")
		if all_done():
			_hint.text = ""
		elif not move_done:
			_hint.text = "the halls are dark - keep moving"
		elif not _kill_done:
			_hint.text = "left click / J swings at whatever crawls"
		elif not drink_done:
			_hint.text = "the intake left one vial in your pack - press 1"
		elif not hunt_done:
			_hint.text = "nothing marks the way down. a bell rings in the dark - walk toward it"
		else:
			_hint.text = "stand on a lit stair: E banks gold, Q goes deeper"
	_fit()
	if all_done() and not _closing:
		_closing = true
		_close_at = _t
		finished.emit()          # the fade + free runs in _process, so it needs no tween

## Right-flush the plate and size it to the widest row. Runs after the rows are set,
## because a Label's minimum width only exists once it has text.
func _fit() -> void:
	var widest := 250.0
	for l in _rows:
		widest = maxf(widest, l.get_minimum_size().x)
	widest = clampf(widest + 28.0, 300.0, 470.0)
	_panel.size = Vector2(widest, 206)
	_panel.position = Vector2(1272.0 - widest, 10)
	var left := _panel.position.x + 14.0
	_title.position.x = left
	for i in _rows.size():
		_rows[i].position = Vector2(left, 40.0 + 24.0 * i)
	_hint.position.x = left
	_hint.size = Vector2(widest - 28.0, 38.0)

func _set_row(i: int, done: bool, label: String, detail: String) -> void:
	var l: Label = _rows[i]
	if done:
		l.text = "x  " + label
		l.add_theme_color_override("font_color", DIM)
	else:
		l.text = "-  " + label + "   (" + detail + ")"
		l.add_theme_color_override("font_color", LIT)
