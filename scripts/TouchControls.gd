extends CanvasLayer
const Boot := preload("res://scripts/Boot.gd")
## Puts the thumbpad on screen: on anything with a touchscreen, or when asked with
## `-- --touch` (handy for testing the layout on this desktop).
##
## Nothing else in the game knows this exists. The overlay presses the same actions the
## pad does, and synthesises key presses while a menu is up, so the whole input story
## stays in one place: actions for play, keycodes for the old screens.

func _ready() -> void:
	if Boot.skipped("Touch"): return
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	var forced := OS.get_cmdline_user_args().has("--touch") or OS.get_cmdline_args().has("--touch")
	var touch := forced or OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	if not touch:
		visible = false
		set_process(false)
		set_process_input(false)
		return
	Pad.touch_active = true
	var pad: Control = preload("res://scripts/TouchPad.gd").new()
	pad.name = "TouchPad"
	add_child(pad)
