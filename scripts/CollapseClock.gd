extends Node
## The collapse clock: a per-floor time budget. Soft pressure, not a guillotine.

signal expired

var time_left: float = 0.0
var running: bool = false

func start(seconds: float) -> void:
	time_left = seconds
	running = true

func add_time(seconds: float) -> void:
	time_left += seconds

func drain(seconds: float) -> void:
	time_left -= seconds

func _process(delta: float) -> void:
	if not running:
		return
	time_left -= delta
	if time_left <= 0.0:
		time_left = 0.0
		running = false
		expired.emit()
