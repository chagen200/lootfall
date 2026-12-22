extends SceneTree
## Emits the [input] section for project.godot as Godot-serialized text.
## Run: tools/Godot_v4.8-stable_win64_console.exe --headless --path . --script res://scripts/dev/gen_input.gd
## Writes tools/input_section.txt; the parent pastes that block in by hand so the
## project.godot header comments survive (ProjectSettings.save() would eat them).

func _key(kc: int) -> InputEventKey:
	var e := InputEventKey.new()
	e.device = -1
	e.physical_keycode = kc
	return e

func _mouse(btn: int) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.device = -1
	e.button_index = btn
	return e

func _btn(b: int) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = -1
	e.button_index = b
	return e

func _axis(a: int, v: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.device = -1
	e.axis = a
	e.axis_value = v
	return e

func _def(events: Array) -> Dictionary:
	return {"deadzone": 0.25, "events": events}

func _init() -> void:
	# Built-in UI actions are what the menus already half-speak; print what they carry
	# so nobody assumes a pad button is wired when it is not.
	for a in ["ui_up", "ui_down", "ui_accept", "ui_cancel"]:
		var names: Array = []
		for ev in InputMap.action_get_events(a):
			names.append(ev.get_class())
		print("builtin %-10s -> %s" % [a, ", ".join(names)])

	var defs := {
		"move_left": _def([_key(KEY_A), _key(KEY_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0), _btn(JOY_BUTTON_DPAD_LEFT)]),
		"move_right": _def([_key(KEY_D), _key(KEY_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0), _btn(JOY_BUTTON_DPAD_RIGHT)]),
		"move_up": _def([_key(KEY_W), _key(KEY_UP), _axis(JOY_AXIS_LEFT_Y, -1.0), _btn(JOY_BUTTON_DPAD_UP)]),
		"move_down": _def([_key(KEY_S), _key(KEY_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0), _btn(JOY_BUTTON_DPAD_DOWN)]),
		"attack": _def([_key(KEY_J), _mouse(MOUSE_BUTTON_LEFT), _btn(JOY_BUTTON_A)]),
		"dash": _def([_key(KEY_SHIFT), _btn(JOY_BUTTON_B), _btn(JOY_BUTTON_RIGHT_SHOULDER)]),
		"cast": _def([_key(KEY_F), _mouse(MOUSE_BUTTON_RIGHT), _btn(JOY_BUTTON_X)]),
		"race_active": _def([_key(KEY_C), _btn(JOY_BUTTON_Y)]),
		"descend": _def([_key(KEY_Q), _btn(JOY_BUTTON_RIGHT_STICK)]),
		"interact": _def([_key(KEY_E), _btn(JOY_BUTTON_LEFT_STICK)]),
		"pause": _def([_key(KEY_ESCAPE), _key(KEY_P), _btn(JOY_BUTTON_START)]),
		# Menu navigation. Kept separate from ui_* so W/S and the pad can share one check
		# without inheriting the engine's dialog-oriented defaults.
		"nav_up": _def([_key(KEY_W), _key(KEY_UP), _axis(JOY_AXIS_LEFT_Y, -1.0), _btn(JOY_BUTTON_DPAD_UP)]),
		"nav_down": _def([_key(KEY_S), _key(KEY_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0), _btn(JOY_BUTTON_DPAD_DOWN)]),
		"nav_left": _def([_key(KEY_A), _key(KEY_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0), _btn(JOY_BUTTON_DPAD_LEFT)]),
		"nav_right": _def([_key(KEY_D), _key(KEY_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0), _btn(JOY_BUTTON_DPAD_RIGHT)]),
		"nav_confirm": _def([_key(KEY_ENTER), _key(KEY_KP_ENTER), _key(KEY_SPACE), _btn(JOY_BUTTON_A)]),
		"nav_back": _def([_key(KEY_ESCAPE), _key(KEY_Q), _key(KEY_BACKSPACE), _btn(JOY_BUTTON_B)]),
	}

	var out := "[input]\n\n"
	for name in defs:
		out += "%s=%s\n" % [name, var_to_str(defs[name])]
	var path := ProjectSettings.globalize_path("res://tools/input_section.txt")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(out)
	f.close()
	print("wrote %s (%d actions)" % [path, defs.size()])
	quit()
