extends Node
const Boot := preload("res://scripts/Boot.gd")
## Left stick as a d-pad while a menu is up.
##
## Drivers only report an axis when its value *changes*, so a held stick produces no
## event stream to repeat off -- the repeat has to be driven per frame. We synthesise
## real key presses into the input pipeline instead of touching the screens: the match
## arms, the touch overlay and the action map all see exactly what a keyboard would send.

const DEADZONE := 0.55
const FIRST_DELAY := 0.30
const REPEAT := 0.09

var _dir := 0
var _timer := 0.0
var _pad: Node

func _ready() -> void:
	if Boot.skipped("PadNav"): return
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pad = get_node_or_null("/root/Pad")

func _process(delta: float) -> void:
	if not is_instance_valid(_pad) or not _pad.menu_open(get_tree()):
		_reset()
		return
	var dir := _read_dir()
	if dir == 0:
		_reset()
		return
	if dir != _dir:
		_dir = dir
		_timer = FIRST_DELAY
		_pad.send_key(dir)
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = REPEAT
		_pad.send_key(dir)

func _reset() -> void:
	_dir = 0
	_timer = 0.0

## Dominant axis wins, so a diagonal push does not oscillate between two rows.
func _read_dir() -> int:
	var best := Vector2.ZERO
	for d in Input.get_connected_joypads():
		var v := Vector2(
			Input.get_joy_axis(d, JOY_AXIS_LEFT_X),
			Input.get_joy_axis(d, JOY_AXIS_LEFT_Y))
		if v.length() > best.length():
			best = v
	if absf(best.y) > DEADZONE and absf(best.y) >= absf(best.x):
		return KEY_DOWN if best.y > 0.0 else KEY_UP
	if absf(best.x) > DEADZONE:
		return KEY_RIGHT if best.x > 0.0 else KEY_LEFT
	return 0
