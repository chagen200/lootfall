extends Control
## The thumbpad itself: a floating stick on the left, four verbs on the right, plus
## USE / STAIRS pills and a MENU pill.
##
## Touch never reaches the game as touch -- it arrives as actions (playing) or as
## synthetic key presses (menus), the same two channels the pad and keyboard use, so
## there is exactly one input path to reason about.

const STICK_FRAC := 0.145      # stick travel as a fraction of viewport height
const BTN_FRAC := 0.056
const RING_FRAC := 0.132      # ring > 2x button radius, or A and B kiss on a phone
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
var _dbg_drags := 0
var _nav_dir := 0
var _nav_timer := 0.0
var _a_hold := 0.0              # seconds A has been held on the floor
var _a_sent := false            # the descent already fired for this hold
var _origin := Vector2.ZERO     # where the thumb actually landed
var _floating := false          # true while a thumb owns the stick
const A_HOLD := 3.0             # hold A this long to take the way down

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_origin = _stick_center()
	if OS.get_cmdline_user_args().has("--touch-selftest"):
		_selftest()

func _scale() -> float:
	return clampf(size.y / 720.0, 0.7, 1.7)

func _stick_center() -> Vector2:
	var s := _scale()
	return Vector2(40.0 * s + STICK_FRAC * 720.0 * s, size.y - 40.0 * s - STICK_FRAC * 720.0 * s)

func _stick_radius() -> float:
	return STICK_FRAC * 720.0 * _scale()

func _cluster_center() -> Vector2:
	var s := _scale()
	return Vector2(size.x - 160.0 * s, size.y - 158.0 * s)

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
			return cluster + Vector2(-_ring() * 2.05, -_ring() * 0.35)
		"stairs":
			return cluster + Vector2(-_ring() * 2.05, _ring() * 0.75)
		"menu":
			return Vector2(size.x - 44.0 * s, 44.0 * s)
	return Vector2.ZERO

func _pill_radius() -> float:
	return BTN_FRAC * 720.0 * _scale() * 0.82

# ---------------------------------------------------------------- input

## Touch arrives in viewport space; the pad lays itself out in canvas space, and with
## `stretch/aspect=keep` those two only line up on a 16:9 window. A 540x960 test window
## stretched every x coordinate by 2.37 (grab x 162 -> 385) and the stick grabbed in the
## wrong place. make_input_local() runs the position through the canvas transform, so a
## phone in any aspect lands the thumb where the player actually put it.
func _input(event: InputEvent) -> void:
	event = make_input_local(event)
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
		## Godot mirrors every finger as an emulated mouse event. Acting on both means the
		## second copy re-grabs the stick at the same spot and zeroes the vector the first
		## copy just set - the bug that made movement dead on a real phone. Thumb owns touch.
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_press(0, mb.position)
			else:
				_release(0)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device == InputEvent.DEVICE_ID_EMULATION:
			return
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
		## Lift the disc to the thumb instead of snapping the thumb to the disc: the
		## vector then starts at zero and grows as the finger travels, which is the
		## only version that feels like a phone game rather than a broken d-pad.
		var r := _stick_radius()
		_origin = Vector2(clampf(pos.x, r + 8.0, size.x * 0.55),
			clampf(pos.y, size.y * 0.30, size.y - r - 8.0))
		_floating = true
		_stick_from(pos)
		_dirty = true

func _drag(index: int, pos: Vector2) -> void:
	_dbg_drags += 1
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
			Pad.touch_move = Vector2.ZERO
			_floating = false
			_origin = _stick_center()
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
	var c := _origin if _floating else _stick_center()
	var v := (pos - c) / maxf(_stick_radius(), 1.0)
	if v.length() > 1.0:
		v = v.normalized()
	_stick = v
	Pad.touch_move = v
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

# ---------------------------------------------------------------- selftest

## Feeds real InputEventScreenTouch/Drag events through the viewport and asserts that the
## actions a thumb would fire actually fire. Run: godot -- --touch --touch-selftest
func _selftest() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var fails := 0
	var notes: Array[String] = []
	var r := _stick_radius()
	var home := _stick_center()
	var grab := home + Vector2(18.0, -12.0)
	notes.append("menu_mode_boot=%s" % str(_menu_mode))

	notes.append("joypads=%d" % Input.get_connected_joypads().size())
	notes.append("size=%s r=%.1f home=%s grab=%s" % [str(size), r, str(home), str(grab)])
	_touch(5, true, grab)
	await get_tree().process_frame
	notes.append("grab_at_thumb=%s origin=%s floating=%s" % [str(_floating and _origin.distance_to(grab) < 2.0), str(_origin), str(_floating)])
	if not (_floating and _origin.distance_to(grab) < 2.0):
		fails += 1
	var idle_vec := _stick.length()
	notes.append("no_jump_on_grab=%.2f" % idle_vec)
	if idle_vec > 0.25:
		fails += 1

	_drag_to(5, _origin + Vector2(r * 0.9, 0.0))
	await get_tree().process_frame
	var right_vec := Pad.move_vec()
	notes.append("drag_right=(%.2f,%.2f)" % [right_vec.x, right_vec.y])
	if right_vec.x < 0.5 or absf(right_vec.y) > 0.2:
		fails += 1

	_drag_to(5, _origin + Vector2(0.0, -r * 0.9))
	notes.append("drag_up_target=%s stick_raw=%s" % [str(_origin + Vector2(0.0, -r * 0.9)), str(_stick)])
	await get_tree().process_frame
	var up_vec := Pad.move_vec()
	notes.append("drag_up=(%.2f,%.2f)" % [up_vec.x, up_vec.y])
	if up_vec.y > -0.5 or absf(up_vec.x) > 0.2:
		fails += 1

	_touch(5, false, Vector2.ZERO)
	await get_tree().process_frame
	var cleared := Pad.move_vec() == Vector2.ZERO and not _floating
	notes.append("release_clears=%s" % str(cleared))
	if not cleared:
		fails += 1

	## A/B/X/Y drive real gameplay actions (attack/dash/cast) only while no full-screen
	## sheet is up; with one open the pad walks the UI instead. Boot can leave a station
	## open, so lift the menu group for the action checks, then restore it for the game.
	var was_paused := get_tree().paused
	get_tree().paused = false
	var menu_nodes := get_tree().get_nodes_in_group("menu_open")
	for n in menu_nodes:
		n.remove_from_group("menu_open")
	_process(0.0)               # flip _menu_mode off without advancing the A hold clock
	notes.append("game_mode=%s" % str(not _menu_mode))
	if _menu_mode:
		fails += 1

	var a_pos := _verb_pos(VERBS[0])
	_touch(6, true, a_pos)
	await get_tree().process_frame
	var atk := Input.is_action_pressed("attack")
	notes.append("tap_A_attacks=%s" % str(atk))
	if not atk:
		fails += 1
	_touch(6, false, a_pos)
	await get_tree().process_frame
	if Input.is_action_pressed("attack"):
		fails += 1
		notes.append("A_release_clears=false")

	## B is the dash button: like A it must drive its action down while held and let it
	## up on release, or the surface tutorial's DASH step can never be satisfied.
	var b_pos := _verb_pos(VERBS[1])
	_touch(7, true, b_pos)
	await get_tree().process_frame
	var dashing := Input.is_action_pressed("dash")
	notes.append("tap_B_dashes=%s has_action=%s menu=%s routed=%s" % [str(dashing), str(InputMap.has_action("dash")), str(_menu_mode), str(_touches.get(7))])
	if not dashing:
		fails += 1
	_touch(7, false, b_pos)
	await get_tree().process_frame

	## USE is the only way a thumb runs a surface station - it must register as a verb
	## (not fall through to grabbing the stick) and emit E for the station reader.
	var use_pos := _pill_pos("use")
	_touch(8, true, use_pos)
	await get_tree().process_frame
	var use_ok: bool = _touches.has(8) and String(_touches[8]["id"]) == "use" and not _floating
	notes.append("tap_USE_registers=%s" % str(use_ok))
	if not use_ok:
		fails += 1
	_touch(8, false, use_pos)
	await get_tree().process_frame

	## Descend is a held gesture on A, not a button: the hold clock must run while A is
	## down and fire descend at A_HOLD, then reset the instant it lifts. Headless frame
	## deltas can be ~0, so pump _process ourselves to make the clock deterministic.
	var a_btn := _verb_pos(VERBS[0])
	_touch(9, true, a_btn)
	await get_tree().process_frame
	_process(1.0)
	_process(1.0)
	var mid := _a_hold
	_process(1.2)
	var descended := _a_sent
	notes.append("hold_A_fires=%s mid=%.2f end=%.2f" % [str(descended), mid, _a_hold])
	if not descended or mid <= 0.0:
		fails += 1
	_touch(9, false, a_btn)
	await get_tree().process_frame
	_process(0.016)
	notes.append("lift_A_resets=%s" % str(is_zero_approx(_a_hold)))
	if not is_zero_approx(_a_hold):
		fails += 1

	## the verbs must not be reachable by a thumb resting in the stick zone
	var clash := 0
	for entry in VERBS:
		if _verb_pos(entry).distance_to(home) < r + _verb_radius():
			clash += 1
	notes.append("verb_overlap=%d" % clash)
	## A sideways flick while a sheet is up must walk the sheet, not the player: the overlay
	## sends the same LEFT/RIGHT a keyboard does, which is how a phone reaches the stall's
	## second and third pages (the draught shelf and the peddler's boxes).
	var menu_stub := Node.new()
	menu_stub.add_to_group("menu_open")
	add_child(menu_stub)
	_process(0.0)
	notes.append("menu_mode_stub=%s" % str(_menu_mode))
	if not _menu_mode:
		fails += 1
	var nav_home := _stick_center()
	_touch(10, true, nav_home)
	await get_tree().process_frame
	_drag_to(10, nav_home + Vector2(-_stick_radius() * 0.9, 0.0))
	await get_tree().process_frame
	_process(0.0)
	notes.append("flick_left_sends=%s" % str(_nav_dir == KEY_LEFT))
	if _nav_dir != KEY_LEFT:
		fails += 1
	_drag_to(10, nav_home + Vector2(_stick_radius() * 0.9, 0.0))
	await get_tree().process_frame
	_process(0.0)
	notes.append("flick_right_sends=%s" % str(_nav_dir == KEY_RIGHT))
	if _nav_dir != KEY_RIGHT:
		fails += 1
	_touch(10, false, nav_home)
	await get_tree().process_frame
	menu_stub.remove_from_group("menu_open")
	menu_stub.queue_free()
	_process(0.0)
	notes.append("menu_mode_cleared=%s" % str(not _menu_mode))
	if _menu_mode:
		fails += 1

	if clash > 0:
		fails += 1

	for n in menu_nodes:
		n.add_to_group("menu_open")
	get_tree().paused = was_paused

	print("TOUCH_SELFTEST fails=%d %s" % [fails, ", ".join(notes)])
	get_tree().quit(1 if fails > 0 else 0)

## The OS hands the engine window pixels, not canvas pixels: _input() then runs them
## through make_input_local() to reach this Control's space. So the harness has to walk
## the same road outwards, or it tests a transform it skipped and every coordinate lands
## 20x off (headless keeps a 64x64 window behind a 1280x720 canvas).
func _to_window(pos: Vector2) -> Vector2:
	# canvas -> window: the viewport's screen transform carries the stretch/letterbox too
	return get_viewport().get_screen_transform() * pos

func _touch(index: int, pressed: bool, pos: Vector2) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.pressed = pressed
	e.position = _to_window(pos)
	Input.parse_input_event(e)

func _drag_to(index: int, pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = _to_window(pos)
	Input.parse_input_event(e)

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
	Pad.touch_move = Vector2.ZERO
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
	var home := _stick_center()
	var idle := Color(1, 1, 1, 0.10)
	var edge := Color(1, 1, 1, 0.30)
	if _floating:
		## the resting disc fades out, the live one sits under the thumb
		draw_arc(home, r, 0.0, TAU, 40, Color(1, 1, 1, 0.10), 1.5 * s, true)
		draw_circle(_origin, r * 0.92, Color(1, 1, 1, 0.14))
		draw_arc(_origin, r * 0.92, 0.0, TAU, 40, Color(1, 1, 1, 0.38), 2.0 * s, true)
		draw_circle(_origin + _stick * r * 0.92, r * 0.40, Color(0.85, 0.9, 1.0, 0.45))
	else:
		draw_circle(home, r, idle)
		draw_arc(home, r, 0.0, TAU, 40, edge, 2.0 * s, true)
		draw_circle(home, r * 0.44, Color(0.85, 0.9, 1.0, 0.18))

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
