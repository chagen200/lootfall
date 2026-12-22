extends CharacterBody2D
## Placeholder hero. Combat model is an OPEN FORK — this is movement only.

var speed := 220.0

func _physics_process(_delta: float) -> void:
	var dir := Vector2.ZERO
	if Input.is_action_pressed("ui_left"):
		dir.x -= 1
	if Input.is_action_pressed("ui_right"):
		dir.x += 1
	if Input.is_action_pressed("ui_up"):
		dir.y -= 1
	if Input.is_action_pressed("ui_down"):
		dir.y += 1
	velocity = dir.normalized() * speed
	move_and_slide()
