extends Node
const Boot := preload("res://scripts/Boot.gd")
func _ready() -> void:
	if Boot.skipped("Pad"): return
## Pad -> keycode translator for the screens that still `match` on KEY_*.
##
## Rewriting nine screens into `nav_*` action checks buys nothing: their match arms are
## already correct, they just want someone to hand them a keycode. k_of() is that
## someone. One changed line per screen -- `var k := Pad.k_of(event)` replacing the old
## input guard and the match header -- and the pad speaks every menu.
##
## Gameplay never comes through here: Player.gd reads actions directly, so a pad moves
## and fights with no translation at all.

## Menus: A confirms, B backs out, X/Y carry the screen verbs, shoulders page sideways,
## d-pad walks the list. B maps to ESCAPE rather than KEY_B so it backs out of the five
## screens that close on ESC and the two that close on Q (see BACK).
## True while the on-screen thumbpad is live: aim follows the stick, not the mouse
static var touch_active := false
## The thumb's vector, authoritative for movement while touch_active. It cannot ride the
## action map: move_* are bound to joypad axes, so a pad poll writes 0.0 into those
## actions every frame and scrubs any Input.action_press a finger just made.
static var touch_move := Vector2.ZERO


## Menu-safe wording for the world verbs, so a touch player is never told to
## press a key the phone does not have.
static func use_verb() -> String:
	return "A" if touch_active else "E"


static func descend_verb() -> String:
	return "HOLD A" if touch_active else "Q"

## One door for movement so keyboard, pad and thumb answer the same question.
static func move_vec() -> Vector2:
	if touch_move != Vector2.ZERO:
		return touch_move
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")

static func as_key(event: InputEvent) -> int:
	if not (event is InputEventJoypadButton):
		return 0
	var jb := event as InputEventJoypadButton
	if not jb.pressed:
		return 0
	match jb.button_index:
		JOY_BUTTON_A:
			return KEY_ENTER
		JOY_BUTTON_B:
			return KEY_ESCAPE
		JOY_BUTTON_X:
			return KEY_X
		JOY_BUTTON_Y:
			return KEY_C
		JOY_BUTTON_BACK:
			return KEY_Q
		JOY_BUTTON_START:
			return KEY_ESCAPE
		JOY_BUTTON_LEFT_SHOULDER:
			return KEY_LEFT
		JOY_BUTTON_RIGHT_SHOULDER:
			return KEY_RIGHT
		JOY_BUTTON_DPAD_UP:
			return KEY_UP
		JOY_BUTTON_DPAD_DOWN:
			return KEY_DOWN
		JOY_BUTTON_DPAD_LEFT:
			return KEY_LEFT
		JOY_BUTTON_DPAD_RIGHT:
			return KEY_RIGHT
	return 0

## Out in the dungeon the verbs are different: take the stairs, use the thing you are
## standing on, open the bank, talk to the house, read the ticker, call the roster.
## A separate table so B can mean "descend" here and "back out" in a screen.
static func as_world_key(event: InputEvent) -> int:
	if not (event is InputEventJoypadButton):
		return 0
	var jb := event as InputEventJoypadButton
	if not jb.pressed:
		return 0
	match jb.button_index:
		JOY_BUTTON_A:
			return KEY_E
		JOY_BUTTON_B:
			return KEY_Q
		JOY_BUTTON_X:
			return KEY_P
		JOY_BUTTON_Y:
			return KEY_H
		JOY_BUTTON_BACK:
			return KEY_B
		JOY_BUTTON_START:
			return KEY_T
		JOY_BUTTON_LEFT_SHOULDER:
			return KEY_G            # the switchboard: the host's rule desk, mid-floor
	return 0

## Keys pass through untouched (echo filtered), pad buttons get translated, everything
## else -- mouse, stick motion -- returns 0 so the screen ignores it.
static func k_of(event: InputEvent) -> int:
	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return 0
		return int(ke.physical_keycode) if ke.physical_keycode != 0 else int(ke.keycode)
	return as_key(event)

static func world_k_of(event: InputEvent) -> int:
	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return 0
		return int(ke.physical_keycode)
	return as_world_key(event)

## True while any full-screen sheet is up, so the stick and the touch overlay know
## whether a tap is a menu tap or a swing. Screens join "menu_open" in _ready.
static func menu_open(tree: SceneTree) -> bool:
	if tree == null:
		return false
	if tree.paused:
		return true
	return not tree.get_nodes_in_group("menu_open").is_empty()

## Feeds a synthetic key press+release into the real input pipeline. Both keycode and
## physical_keycode are set because the screens disagree about which one they read.
static func send_key(key: int) -> void:
	var down := InputEventKey.new()
	down.keycode = key
	down.physical_keycode = key
	down.pressed = true
	Input.parse_input_event(down)
	var up := InputEventKey.new()
	up.keycode = key
	up.physical_keycode = key
	up.pressed = false
	Input.parse_input_event(up)
