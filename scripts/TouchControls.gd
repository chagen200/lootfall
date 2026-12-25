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
	# Web on a phone: without these the browser treats a drag on the canvas as a scroll/
	# pull-to-refresh and fires pointercancel mid-gesture, so the stick never sees a move.
	if OS.has_feature("web"):
		var js_code := "(function(){var c=document.getElementById('canvas');if(c){c.style.touchAction='none';}document.documentElement.style.touchAction='none';document.body.style.touchAction='none';document.body.style.overscrollBehavior='none';document.addEventListener('touchmove',function(e){e.preventDefault();},{passive:false});document.addEventListener('gesturestart',function(e){e.preventDefault();});})();"
		JavaScriptBridge.eval(js_code, true)
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	var forced := OS.get_cmdline_user_args().has("--touch") or OS.get_cmdline_args().has("--touch")
	## The player chooses (Options > TOUCH CONTROLS): "off" never shows the pad, "on"
	## always does, "auto" (default) only on a real touchscreen. A change lands live.
	var choice := String(GameState.touch_controls)
	var touch := choice != "off" and (choice == "on" or OS.has_feature("mobile") or DisplayServer.is_touchscreen_available())
	## A phone browser can report no touchscreen at boot - the engine samples
	## navigator.maxTouchPoints once - which shipped a build to a phone with no pad.
	## Ask the page itself instead of trusting that single sample.
	if not touch and choice != "off" and OS.has_feature("web"):
		var js: Variant = JavaScriptBridge.eval(
			"(('ontouchstart' in window) || (navigator.maxTouchPoints > 0) || (navigator.msMaxTouchPoints > 0)) ? 1 : 0", true)
		if js != null and str(js).begins_with("1"):
			touch = true
	GameState.choice_changed.connect(_on_choice)
	_apply(touch, forced)


## Show or hide the pad. `forced` (-- --touch on a desktop) overrides the choice so the
## layout can still be tested here. Built once, then only switched.
func _apply(on: bool, forced: bool) -> void:
	var live: bool = on or forced
	Pad.touch_active = live
	visible = live
	set_process(live)
	set_process_input(live)
	var pad: Control = get_node_or_null("TouchPad")
	if live and pad == null:
		pad = preload("res://scripts/TouchPad.gd").new()
		pad.name = "TouchPad"
		add_child(pad)
	elif pad != null:
		pad.visible = live
		pad.set_process(live)


func _on_choice(key: String, _value) -> void:
	if key != "touch_controls":
		return
	var choice := String(GameState.touch_controls)
	var sensed := OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	_apply(choice != "off" and (choice == "on" or sensed), false)
