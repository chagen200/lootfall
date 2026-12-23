extends Control
## The character-select stage: one lit alcove that shows the crawler you are about
## to become, at four times the size they will stand on the floor.
##
## Everything is code-drawn (no assets): a pool of the race's own colour behind
## the doll, a stacked stone pedestal, drifting motes and a slow turn so the sheet
## reads as a living body instead of a decal.

const LooksData := preload("res://scripts/Looks.gd")

var race := "human"
var gender := "male"
var look: Dictionary = {}
var accent := Color(0.95, 0.83, 0.35)

var _t := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.038, 0.042, 0.058), true)
	# the alcove: stacked soft pools of the race colour, brightest at the heart
	var mid := Vector2(w * 0.5, h * 0.46)
	for i in 14:
		var rad := 20.0 + float(i) * 9.5
		var a := 0.032 * (1.0 - float(i) / 14.0)
		draw_circle(mid, rad, Color(accent.r, accent.g, accent.b, a))
	_draw_pedestal(w, h)
	_draw_motes(w, h)
	var feet := Vector2(w * 0.5, h * 0.80 + sin(_t * 1.4) * 1.6)
	var facing := Vector2.RIGHT.rotated(sin(_t * 0.55) * 1.15)
	LooksData.draw_hero(self, feet, 4.4, look, facing, race, 0.0, gender)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.17, 0.21, 0.25), false, 1.0)

## Three stacked stone plates. Squashed with a transform so they read as discs
## seen from the game's high angle rather than as flat circles.
func _draw_pedestal(w: float, h: float) -> void:
	var base := Vector2(w * 0.5, h * 0.80)
	for i in 3:
		var rad := 116.0 - float(i) * 16.0
		var y := base.y + 5.0 + float(i) * 7.0
		draw_set_transform(Vector2(base.x, y), 0.0, Vector2(1.0, 0.30))
		draw_circle(Vector2.ZERO, rad, Color(0.10, 0.105, 0.13).lightened(0.03 * float(2 - i)))
		draw_arc(Vector2.ZERO, rad, 0.0, TAU, 48,
			Color(accent.r, accent.g, accent.b, 0.34 - float(i) * 0.08), 1.4)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_motes(w: float, h: float) -> void:
	var mid := Vector2(w * 0.5, h * 0.50)
	for i in 16:
		var a := _t * 0.5 + TAU * float(i) / 16.0
		var p := mid + Vector2(cos(a) * 128.0, sin(a) * 46.0)
		var pulse := 0.5 + 0.5 * sin(_t * 2.2 + float(i) * 1.7)
		draw_circle(p, 1.6 + 1.0 * pulse, Color(accent.r, accent.g, accent.b, 0.18 + 0.45 * pulse))
