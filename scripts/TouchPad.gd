extends Control
## The thumbpad itself: a floating stick on the left, four verbs on the right, plus
## USE / STAIRS pills and a MENU pill.
##
## Touch never reaches the game as touch -- it arrives as actions (playing) or as
## synthetic key presses (menus), the same two channels the pad and keyboard use, so
## there is exactly one input path to reason about.

const STICK_FRAC := 0.145      # stick travel as a fraction of viewport height
const BTN_FRAC := 0.058
const RING_FRAC := 0.112
const DEADZONE := 0.18

## verb buttons: id, relative offset from the button cluster centre, action, key, label
const VERBS := [
	{"id": "a", "off": Vector2(0.0, 1.0), "act": "attack", "key": KEY_ENTER, "label": "A"},
	{"id": "b", "off": Vector2(1.0, 0.0), "act": "dash", "key": KEY_ESCAPE, "label": "B"},
	{"id": "x", "off": Vector2(-1.0, 0.0), "act": "cast", "key": KEY_X, "label": "X"},
	{"id": "y", "off": Vector2(0.0, -1.0), "act": "race_active", "key": KEY_C, "label": "Y"},
]

var _touches := {}          # touch index -> {"kind": String, "id": String}
var _stick := Vector2.ZERO  # current stick vector, -1..1 per axis
var _menu_mode := false
var _dirty := true
var _nav_dir := 0
var _nav_timer := 0.0
var _a_hold := 0.0              # seconds A has been held on the floor
var _a_sent := false            # the descent already fired for this hold
const A_HOLD := 3.0             # hold A this long to take the way down

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _scale() -> float:
	return clampf(size.y / 720.0, 0.7, 1.7)

func _stick_center() -> Vector2:
	var s := _scale()
	return Vector2(40.0 * s + STICK_FRAC * 720.0 * s, size.y - 40.0 * s - STICK_FRAC * 720.0 * s)

func _stick_radius() -> float:
	return STICK_FRAC * 720.0 * _scale()

func _cluster_center() -> Vector2:
	var s := _scale()
	return Vector2(size.x - 150.0 * s, size.y - 150.0 * s)

func _verb_radius() -> float:
	return BTN_FRAC * 720.0 * _scale()

func _ring() -> float:
	return RING_FRAC * 720.0 * _scale()

func _verb_pos(entry: Dictionary) -> Vector2:
	return _cluster_center() + (entry["off"] as Vector2) * _ring()

func _pill_pos(which: String) -> Vector2:
	var s := _scale()
	var c := _stick_center()
	var r := _stick_radius()
	# the two utility pills sit in a short column just left of the verb cluster so they
	# never sit on top of the stick or the game's own footer text
	var cluster := _cluster_center()
	match which:
		"use":
			return cluster + Vector2(-_ring() * 1.65, -_ring() * 0.85)
		"stairs":
			return cluster + Vector2(-_ring() * 1.65, -_ring() * 1.85)
		"menu":
			return Vector2(size.x - 44.0 * s, 44.0 * s)
	return Vector2.ZERO

func _pill_radius() -> float:
	return BTN_FRAC * 720.0 * _scale() * 0.82

# ---------------------------------------------------------------- input

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			_press(t.index, t.position)
		else:
			_release(t.index)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		_drag(d.index, d.position)
	# web: a phone browser often hands the engine an emulated mouse instead of screen
	# touches. Same handlers, touch index 0 - the stick and the verbs work either way.
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_press(0, mb.position)
			else:
				_release(0)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _touches.has(0) and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_drag(0, mm.position)

func _press(index: int, pos: Vector2) -> void:
	if _touches.has(index):
		return
	for entry in VERBS:
		if pos.distance_to(_verb_pos(entry)) <= _verb_radius() * 1.25:
			_touches[index] = {"kind": "verb", "id": entry["id"]}
			if _menu_mode:
				Pad.send_key(int(entry["key"]))
			else:
				Input.action_press(str(entry["act"]))
			_dirty = true
			return
	if pos.distance_to(_pill_pos("use")) <= _pill_radius() * 1.35:
		_touches[index] = {"kind": "verb", "id": "use"}
		Pad.send_key(KEY_E)             # E is what the house/USE prompt reads
		_dirty = true
		return
	if pos.distance_to(_pill_pos("menu")) <= _pill_radius() * 1.35:
		_touches[index] = {"kind": "verb", "id": "menu"}
		Pad.send_key(KEY_ESCAPE)
		_dirty = true
		return
	# anywhere on the left half grabs the stick, the way a phone platformer does it
	if pos.x < size.x * 0.55 and pos.y > size.y * 0.25:
		_touches[index] = {"kind": "stick", "id": "stick"}
		_nav_dir = 0
		_nav_timer = 0.0
		_stick_from(pos)
		_dirty = true

func _drag(index: int, pos: Vector2) -> void:
	if not _touches.has(index):
		return
	var info: Dictionary = _touches[index]
	if info["kind"] == "stick":
		_stick_from(pos)

func _release(index: int) -> void:
	if not _touches.has(index):
		return
	var info: Dictionary = _touches[index]
	_touches.erase(index)
	match info["kind"]:
		"stick":
			_stick = Vector2.ZERO
			for a in ["move_left", "move_right", "move_up", "move_down"]:
				Input.action_release(a)
			_nav_dir = 0
		"verb":
			if not _menu_mode:
				match info["id"]:
					"a":
						Input.action_release("attack")
					"b":
						Input.action_release("dash")
					"x":
						Input.action_release("cast")
					"y":
						Input.action_release("race_active")
					"use":
						Input.action_release("interact")
					"stairs":
						Input.action_release("descend")
	_dirty = true

func _stick_from(pos: Vector2) -> void:
	var c := _stick_center()
	var v := (pos - c) / maxf(_stick_radius(), 1.0)
	if v.length() > 1.0:
		v = v.normalized()
	_stick = v
	if _menu_mode:
		return
	var dead := DEADZONE
	_axis("move_left", -v.x, dead)
	_axis("move_right", v.x, dead)
	_axis("move_up", -v.y, dead)
	_axis("move_down", v.y, dead)

func _axis(action: String, amount: float, dead: float) -> void:
	if amount > dead:
		Input.action_press(action, clampf(amount, 0.0, 1.0))
	else:
		Input.action_release(action)

## Menus: the stick walks the list. A held stick gives no repeat events of its own, so
## the repeat is driven from _process like the pad's.
func _stick_nav(delta: float) -> void:
	if not _menu_mode or _stick.length() < 0.45:
		_nav_dir = 0
		_nav_timer = 0.0
		return
	var dir := 0
	if absf(_stick.y) >= absf(_stick.x):
		dir = KEY_DOWN if _stick.y > 0.0 else KEY_UP
	else:
		dir = KEY_RIGHT if _stick.x > 0.0 else KEY_LEFT
	if dir != _nav_dir:
		_nav_dir = dir
		_nav_timer = 0.28
		Pad.send_key(dir)
		return
	_nav_timer -= delta
	if _nav_timer <= 0.0:
		_nav_timer = 0.09
		Pad.send_key(dir)

# ---------------------------------------------------------------- frame

func _process(delta: float) -> void:
	var is_open := is_instance_valid(Pad) and Pad.menu_open(get_tree())
	if is_open != _menu_mode:
		_menu_mode = is_open
		_drop_held()
		_dirty = true
	_stick_nav(delta)
	# hold A for three seconds to use the way down: no separate stairs button
	if not _menu_mode:
		var holding := false
		for idx in _touches:
			var info: Dictionary = _touches[idx]
			if info["kind"] == "verb" and info["id"] == "a":
				holding = true
		if holding:
			_a_hold += delta
			_dirty = true
			if _a_hold >= A_HOLD and not _a_sent:
				_a_sent = true
				Pad.send_key(KEY_Q)     # the exit handler's own key
		elif _a_hold != 0.0:
			_a_hold = 0.0
			_a_sent = false
			_dirty = true
	if _dirty:
		_dirty = false
		queue_redraw()

## Mode flips mid-hold would otherwise leave an action latched down forever.
func _drop_held() -> void:
	_stick = Vector2.ZERO
	_nav_dir = 0
	_nav_timer = 0.0
	for a in ["move_left", "move_right", "move_up", "move_down",
			"attack", "dash", "cast", "race_active", "interact", "descend"]:
		Input.action_release(a)
	_touches.clear()

# ---------------------------------------------------------------- draw

func _draw() -> void:
	var s := _scale()
	var font := ThemeDB.fallback_font
	var r := _stick_radius()
	var c := _stick_center()
	var idle := Color(1, 1, 1, 0.10)
	var edge := Color(1, 1, 1, 0.30)
	draw_circle(c, r, idle)
	draw_arc(c, r, 0.0, TAU, 40, edge, 2.0 * s, true)
	draw_circle(c + _stick * r, r * 0.44, Color(0.85, 0.9, 1.0, 0.30))

	for entry in VERBS:
		var pos := _verb_pos(entry)
		var br := _verb_radius()
		draw_circle(pos, br, Color(0.05, 0.06, 0.09, 0.34))
		draw_arc(pos, br, 0.0, TAU, 32, edge, 2.0 * s, true)
		_label(font, pos, String(entry["label"]), int(br * 0.85), Color(1, 1, 1, 0.85))

	if _a_hold > 0.0:
		var ap := _verb_pos(VERBS[0])
		var frac: float = clampf(_a_hold / A_HOLD, 0.0, 1.0)
		draw_arc(ap, _verb_radius() + 4.0 * s, -PI * 0.5, -PI * 0.5 + TAU * frac, 24,
			Color(1.0, 0.85, 0.4, 0.95), 4.0 * s, true)
	for which in ["use", "menu"]:
		var pos := _pill_pos(which)
		var pr := _pill_radius()
		draw_circle(pos, pr, Color(0.05, 0.06, 0.09, 0.30))
		draw_arc(pos, pr, 0.0, TAU, 28, edge, 1.5 * s, true)
		_label(font, pos, which.to_upper(), int(pr * 0.52), Color(1, 1, 1, 0.75))

func _label(font: Font, at: Vector2, text: String, px: int, col: Color) -> void:
	var m := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	draw_string(font, at - Vector2(m.x * 0.5, -px * 0.35), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
