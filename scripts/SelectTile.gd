extends Control
## One card on the character-select board.
##
## Race cards paint the REAL race doll (SpriteSheets through Looks.draw_hero), so
## the roster reads as a poster wall instead of a text list. Class cards have no
## art of their own, so they paint a flat Chrome glyph and the trade's tag.
##
## Input: a single left click / tap. Keyboard and pad never touch these - Intake
## owns navigation and only tells the card whether it is selected.

signal picked(id: String)
signal hovered(id: String)

const LooksData := preload("res://scripts/Looks.gd")
const Chrome := preload("res://scripts/Chrome.gd")

var kind := "race"                 # "race" | "class"
var id := ""
var gender := "male"
var look: Dictionary = {}
var sel := false
var locked := false             # shut: not this body, and the menu will not hand it over
var accent := Color(0.95, 0.83, 0.35)
var title := ""
var tag := ""
var glyph_kind := "blade"

var _hover := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true          # a portrait card never leaks art past its own edge
	mouse_entered.connect(_on_enter)
	mouse_exited.connect(_on_exit)

func _on_enter() -> void:
	_hover = true
	queue_redraw()
	hovered.emit(id)

func _on_exit() -> void:
	_hover = false
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	var down := false
	if event is InputEventMouseButton:
		down = event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventScreenTouch:
		down = event.pressed
	if down:
		accept_event()
		picked.emit(id)

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var bg := Color(0.07, 0.075, 0.09)
	var border := Color(0.17, 0.2, 0.23)
	if _hover and not locked:
		bg = Color(0.085, 0.09, 0.115)
		border = Color(0.34, 0.4, 0.45)
	if sel:
		bg = Color(0.115, 0.098, 0.05)
		border = accent
	draw_rect(r, bg, true)
	if sel:
		# a warm wash under the selected card so the pick reads across a room
		draw_rect(r, Color(accent.r, accent.g, accent.b, 0.09), true)
	draw_rect(r, border, false, 2.0 if sel else 1.0)
	if kind == "race":
		_draw_race(r)
	else:
		_draw_class(r)
	if locked:
		# A shut door, not a dead one: the art stays visible under a dark wash so the
		# player still sees what they cannot have.
		draw_rect(r, Color(0.02, 0.025, 0.03, 0.62), true)
		_draw_label("LOCKED", r.size.y * 0.5 + 5.0, 12, r.size.x, Color(0.55, 0.5, 0.48))
	if sel:
		# corner ticks: cheap, and they make the active card unmistakable
		var t := 9.0
		draw_line(Vector2(1, 1), Vector2(1 + t, 1), accent, 2.0)
		draw_line(Vector2(1, 1), Vector2(1, 1 + t), accent, 2.0)
		draw_line(Vector2(size.x - 1, 1), Vector2(size.x - 1 - t, 1), accent, 2.0)
		draw_line(Vector2(size.x - 1, 1), Vector2(size.x - 1, 1 + t), accent, 2.0)

func _draw_race(r: Rect2) -> void:
	var mid := Vector2(r.size.x * 0.5, r.size.y * 0.50)
	# alcove light behind the doll, in the race's own colour
	for i in 4:
		draw_circle(mid, 34.0 - float(i) * 7.0, Color(accent.r, accent.g, accent.b, 0.05))
	# the doll itself: full-colour race art, feet planted above the name plate
	var feet := Vector2(mid.x, r.size.y - 22.0)
	LooksData.draw_hero(self, feet, 1.26, look, Vector2.DOWN, id, 0.0, gender, false)
	# name plate: a scrim under the name so no doll's legs fight the letters
	draw_rect(Rect2(1, r.size.y - 18.0, r.size.x - 2, 17.0), Color(0.0, 0.0, 0.0, 0.55), true)
	_draw_label(title, r.size.y - 5.0, 13, r.size.x,
		accent.lightened(0.45) if sel else Color(0.68, 0.68, 0.74))

func _draw_class(r: Rect2) -> void:
	var cx := r.size.x * 0.5
	var col: Color = accent if sel else Color(accent.r, accent.g, accent.b, 0.82)
	var moved := PackedVector2Array()
	for p in Chrome.glyph_points(glyph_kind, 1.7):
		moved.append(p + Vector2(cx, 30.0))
	draw_colored_polygon(moved, col)
	_draw_label(title, 58.0, 15, r.size.x,
		Color(1.0, 0.9, 0.62) if sel else Color(0.72, 0.72, 0.78))
	if tag != "":
		_draw_label("[" + tag + "]", 76.0, 10, r.size.x,
			Color(accent.r, accent.g, accent.b, 0.85))

## Baseline-anchored, horizontally centred text inside the card.
func _draw_label(text: String, baseline_y: float, px: int, width: float, col: Color) -> void:
	if text == "":
		return
	draw_string(ThemeDB.fallback_font, Vector2(0, baseline_y), text,
		HORIZONTAL_ALIGNMENT_CENTER, width, px, col)
