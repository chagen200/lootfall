extends CanvasLayer
## Temporary readout of floor / clock / currencies. Real HUD comes later.

var clock: Node
var floor_mgr: Node
var _lbl: Label

func _ready() -> void:
	_lbl = Label.new()
	_lbl.position = Vector2(16, 12)
	add_child(_lbl)

func _process(_delta: float) -> void:
	if _lbl == null:
		return
	var t := 0.0
	if clock:
		t = clock.time_left
	var fl := 0
	if floor_mgr:
		fl = floor_mgr.floor_num
	var mins := int(t) / 60
	var secs := int(t) % 60
	_lbl.text = "Floor %d  |  Clock %02d:%02d  |  Credits %d  |  AP %d" % [
		fl, mins, secs, GameState.credits, GameState.achievement_points]
