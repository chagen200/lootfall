extends SceneTree
## Input gate: proves the action layer routes keyboard, mouse, pad buttons and a
## stick to the same names the game reads. Run:
##   tools/Godot_v4.8-stable_win64_console.exe --headless --path . --script res://scripts/dev/test_input.gd
## Note: InputMap.event_is_action() ignores the sign on a JoypadMotion axis, so every
## direction check here goes through Input.parse_input_event + the Input singleton
## instead of trusting the mapping table.

var _fails := 0
var _checks := 0


func _check(what: String, ok: bool) -> void:
	_checks += 1
	if ok:
		print("  ok   %s" % what)
	else:
		_fails += 1
		print("  FAIL %s" % what)


func _key(kc: int, pressed := true) -> InputEventKey:
	var e := InputEventKey.new()
	e.device = -1
	e.physical_keycode = kc
	e.pressed = pressed
	return e


func _btn(b: int, pressed := true) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = b
	e.pressed = pressed
	return e


func _axis(a: int, v: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.device = 0
	e.axis = a
	e.axis_value = v
	return e


func _hold(ev: InputEvent) -> void:
	Input.parse_input_event(ev)
	await process_frame


func _init() -> void:
	await process_frame
	print("=== input gate ===")

	await _hold(_key(KEY_A))
	_check("A moves left", Input.is_action_pressed("move_left"))
	_check("A does not push right", not Input.is_action_pressed("move_right"))
	await _hold(_key(KEY_A, false))

	await _hold(_key(KEY_W))
	_check("W moves up", Input.is_action_pressed("move_up"))
	await _hold(_key(KEY_W, false))

	await _hold(_axis(JOY_AXIS_LEFT_X, -1.0))
	_check("stick left -> move_left", Input.is_action_pressed("move_left"))
	_check("stick left -> get_vector.x = -1", is_equal_approx(Input.get_vector("move_left", "move_right", "move_up", "move_down").x, -1.0))
	await _hold(_axis(JOY_AXIS_LEFT_X, 1.0))
	_check("stick right -> move_right", Input.is_action_pressed("move_right"))
	await _hold(_axis(JOY_AXIS_LEFT_X, 0.0))
	_check("stick centred -> no movement", Input.get_vector("move_left", "move_right", "move_up", "move_down") == Vector2.ZERO)

	await _hold(_axis(JOY_AXIS_LEFT_Y, 1.0))
	_check("stick down -> move_down", Input.is_action_pressed("move_down"))
	await _hold(_axis(JOY_AXIS_LEFT_Y, 0.0))

	var pad_specs := [
		[JOY_BUTTON_A, "attack", "pad A attacks"],
		[JOY_BUTTON_B, "dash", "pad B dashes"],
		[JOY_BUTTON_X, "cast", "pad X casts"],
		[JOY_BUTTON_Y, "race_active", "pad Y fires the race active"],
		[JOY_BUTTON_RIGHT_SHOULDER, "dash", "right shoulder dashes"],
		[JOY_BUTTON_START, "pause", "start pauses"],
		[JOY_BUTTON_DPAD_UP, "nav_up", "d-pad up navigates menus"],
		[JOY_BUTTON_DPAD_DOWN, "nav_down", "d-pad down navigates menus"],
		[JOY_BUTTON_A, "nav_confirm", "A confirms menus"],
		[JOY_BUTTON_B, "nav_back", "B backs out of menus"],
	]
	for spec in pad_specs:
		await _hold(_btn(spec[0]))
		_check(spec[2], Input.is_action_pressed(spec[1]))
		await _hold(_btn(spec[0], false))
		_check("%s released" % spec[1], not Input.is_action_pressed(spec[1]))

	await _hold(_key(KEY_J))
	_check("J attacks", Input.is_action_pressed("attack"))
	await _hold(_key(KEY_J, false))

	var mb := InputEventMouseButton.new()
	mb.device = -1
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	await _hold(mb)
	_check("left click attacks", Input.is_action_pressed("attack"))
	mb = mb.duplicate()
	mb.pressed = false
	await _hold(mb)

	await _hold(_key(KEY_ENTER))
	_check("enter confirms menus", Input.is_action_pressed("nav_confirm"))
	await _hold(_key(KEY_ENTER, false))

	print("=== %d checks, %d failed ===" % [_checks, _fails])
	if _fails == 0:
		print("INPUT GATE PASSED")
	else:
		print("INPUT GATE FAILED")
	quit(1 if _fails > 0 else 0)
