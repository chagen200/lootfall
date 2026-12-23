extends Node2D
## The walkable inside of your own safehouse - the payoff the doorstep promised.
## E at the door of a claimed house opens this room: plank floor, stone walls,
## a hearth, a strongbox, the forge, the shrine, the bunk and the lantern - each
## one a real station you stand at and use (E). Veterans wait along the right
## wall. Everything is code-drawn; nothing here is an asset.

const Safehouse := preload("res://scripts/Safehouse.gd")

const ROOM := Rect2(-190.0, -150.0, 380.0, 290.0)  # local walkable area
const DOOR_POS := Vector2(0.0, 140.0)              # bottom-center door
const ENTER_POS := Vector2(0.0, 112.0)             # where you step in
const VET_ANCHOR := Vector2(118.0, 86.0)           # veteran cluster centre

## Station anchors (local space). Only owned add-ons answer to E.
const STATIONS := {
	"hearth": Vector2(-140.0, -104.0),
	"strongbox": Vector2(140.0, -104.0),
	"forge": Vector2(140.0, 26.0),
	"shrine": Vector2(-140.0, 26.0),
	"bunk": Vector2(0.0, -118.0),
	"lantern": Vector2(0.0, -34.0),
}

const STATION_NAMES := {
	"hearth": "HEARTH",
	"strongbox": "STRONGBOX",
	"forge": "FORGE",
	"shrine": "SHRINE",
	"bunk": "BUNK",
	"lantern": "LANTERN",
}

var _focus := ""            # hotspot id under the player (set by the game)
var _t := 0.0               # fire/lantern flicker clock
var _acc := 0.0             # redraw throttle

## The walkable rect in world space - the player clamps to this while inside.
func room_rect_global() -> Rect2:
	return Rect2(position + ROOM.position, ROOM.size)

## Which station (if any) is the player standing at? World pos -> id or "".
func hotspot_at(gpos: Vector2) -> String:
	var lp := gpos - position
	if lp.distance_to(DOOR_POS) < 46.0:
		return "door"
	for id in STATIONS:
		if not Safehouse.has(GameState.safehouse_addons, String(id)):
			continue
		if lp.distance_to(STATIONS[id]) < 48.0:
			return String(id)
	if not GameState.veterans.is_empty() and lp.distance_to(VET_ANCHOR) < 54.0:
		return "veteran"
	return ""

func set_focus(id: String) -> void:
	if _focus != id:
		_focus = id
		queue_redraw()

func _process(delta: float) -> void:
	_t += delta
	_acc += delta
	if _acc >= 0.12:
		_acc = 0.0
		queue_redraw()

func _draw() -> void:
	var f := ThemeDB.fallback_font
	var wall := Color(0.13, 0.12, 0.15)
	var wall_edge := Color(0.22, 0.20, 0.26)

	# --- floor: warm planks with seams
	draw_rect(ROOM, Color(0.17, 0.13, 0.10))
	for i in range(1, 9):
		var y := ROOM.position.y + float(i) * (ROOM.size.y / 9.0)
		draw_line(Vector2(ROOM.position.x, y), Vector2(ROOM.end.x, y), Color(0.11, 0.085, 0.065), 1.0)
	# --- rug in the middle of the room
	draw_rect(Rect2(-64.0, -26.0, 128.0, 84.0), Color(0.24, 0.13, 0.15))
	draw_rect(Rect2(-58.0, -20.0, 116.0, 72.0), Color(0.30, 0.17, 0.19))

	# --- walls: four slabs around the room, door gap cut in the bottom slab
	var t := 26.0
	draw_rect(Rect2(ROOM.position - Vector2(t, t), Vector2(ROOM.size.x + t * 2.0, t)), wall)   # top
	draw_rect(Rect2(ROOM.position - Vector2(t, 0.0), Vector2(t, ROOM.size.y)), wall)            # left
	draw_rect(Rect2(ROOM.end, Vector2(t, ROOM.size.y)), wall)                                   # right
	var gap := 64.0
	draw_rect(Rect2(Vector2(ROOM.position.x - t, ROOM.end.y), Vector2(ROOM.size.x / 2.0 - gap / 2.0 + t, t)), wall)  # bottom L
	draw_rect(Rect2(Vector2(DOOR_POS.x + gap / 2.0, ROOM.end.y), Vector2(ROOM.size.x / 2.0 - gap / 2.0 + t, t)), wall)  # bottom R
	# wall inner edge highlight
	draw_line(Vector2(ROOM.position.x, ROOM.position.y), Vector2(ROOM.end.x, ROOM.position.y), wall_edge, 2.0)
	# --- moon window on the top wall
	draw_rect(Rect2(-30.0, ROOM.position.y - t + 6.0, 60.0, 14.0), Color(0.10, 0.13, 0.22))
	draw_rect(Rect2(-26.0, ROOM.position.y - t + 9.0, 52.0, 8.0), Color(0.16, 0.21, 0.34))
	# --- door mat + threshold
	draw_rect(Rect2(DOOR_POS.x - 26.0, ROOM.end.y - 18.0, 52.0, 16.0), Color(0.24, 0.18, 0.12))
	draw_string(f, Vector2(DOOR_POS.x - 30.0, ROOM.end.y + 18.0), "DOOR", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, Color(0.55, 0.50, 0.42))

	# --- stations (only the owned ones exist as furniture)
	var flick := 0.5 + 0.5 * sin(_t * 7.0)
	for id in STATIONS:
		if not Safehouse.has(GameState.safehouse_addons, String(id)):
			continue
		var p: Vector2 = STATIONS[id]
		var focused: bool = _focus == String(id)
		var col := Color(0.85, 0.78, 0.55) if focused else Color(0.45, 0.42, 0.38)
		_draw_station(String(id), p, flick)
		draw_string(f, p + Vector2(-40.0, 34.0), String(STATION_NAMES[id]), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, col)
		if focused:
			draw_string(f, p + Vector2(-8.0, -44.0), "E", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, Color(1.0, 0.92, 0.55))

	# --- veterans along the right wall
	var vi := 0
	for v in GameState.veterans:
		var vp := Vector2(70.0 + float(vi) * 34.0, VET_ANCHOR.y)
		var hue: float = fposmod(float(vi) * 0.21, 1.0)
		var body := Color.from_hsv(hue, 0.45, 0.55)
		draw_circle(vp + Vector2(0, -14.0), 5.0, Color(0.85, 0.70, 0.55))     # head
		draw_rect(Rect2(vp - Vector2(5.0, 8.0), Vector2(10.0, 14.0)), body)   # torso
		if _focus == "veteran":
			draw_string(f, vp + Vector2(-6.0, -28.0), "E", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, Color(1.0, 0.92, 0.55))
		vi += 1
		if vi >= 6:
			break

	# --- door focus hint
	if _focus == "door":
		draw_string(f, DOOR_POS + Vector2(-10.0, -34.0), "E", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, Color(1.0, 0.92, 0.55))

## One piece of furniture, drawn in local space around its anchor.
func _draw_station(id: String, p: Vector2, flick: float) -> void:
	match id:
		"hearth":
			draw_rect(Rect2(p - Vector2(26.0, 20.0), Vector2(52.0, 40.0)), Color(0.24, 0.22, 0.24))  # stone
			draw_rect(Rect2(p - Vector2(18.0, 4.0), Vector2(36.0, 24.0)), Color(0.08, 0.06, 0.06))    # mouth
			draw_circle(p + Vector2(0, 14.0), 7.0 + flick * 3.0, Color(1.0, 0.55, 0.15, 0.9))          # flame
			draw_circle(p + Vector2(0, 16.0), 3.5 + flick * 2.0, Color(1.0, 0.85, 0.35))               # core
		"strongbox":
			draw_rect(Rect2(p - Vector2(20.0, -12.0), Vector2(40.0, 26.0)), Color(0.30, 0.22, 0.12))   # chest
			draw_rect(Rect2(p - Vector2(20.0, -18.0), Vector2(40.0, 8.0)), Color(0.38, 0.28, 0.15))   # lid
			draw_rect(Rect2(p - Vector2(4.0, -6.0), Vector2(8.0, 10.0)), Color(0.75, 0.62, 0.25))     # lock
		"forge":
			draw_rect(Rect2(p - Vector2(22.0, -6.0), Vector2(44.0, 18.0)), Color(0.20, 0.20, 0.23))    # base
			draw_rect(Rect2(p - Vector2(14.0, -16.0), Vector2(28.0, 12.0)), Color(0.13, 0.13, 0.16))   # anvil
			draw_circle(p + Vector2(0, -20.0), 5.0 + flick * 2.5, Color(1.0, 0.45, 0.12, 0.85))        # embers
		"shrine":
			draw_rect(Rect2(p - Vector2(12.0, 2.0), Vector2(24.0, 22.0)), Color(0.26, 0.26, 0.32))     # pedestal
			var bob := sin(_t * 2.2) * 3.0
			draw_circle(p + Vector2(0, -12.0 + bob), 7.0, Color(0.45, 0.75, 1.0, 0.85))                # orb
			draw_circle(p + Vector2(0, -12.0 + bob), 3.0, Color(0.85, 0.95, 1.0))                      # core
		"bunk":
			draw_rect(Rect2(p - Vector2(30.0, -10.0), Vector2(60.0, 22.0)), Color(0.28, 0.20, 0.14))   # frame
			draw_rect(Rect2(p - Vector2(26.0, -14.0), Vector2(18.0, 10.0)), Color(0.55, 0.52, 0.48))   # pillow
			draw_rect(Rect2(p - Vector2(6.0, -10.0), Vector2(34.0, 18.0)), Color(0.32, 0.24, 0.30))    # blanket
		"lantern":
			draw_rect(Rect2(p - Vector2(2.0, -26.0), Vector2(4.0, 40.0)), Color(0.20, 0.17, 0.14))     # post
			draw_circle(p + Vector2(0, -30.0), 6.0 + flick * 2.0, Color(1.0, 0.80, 0.35, 0.9))         # flame
			draw_circle(p + Vector2(0, -30.0), 14.0, Color(1.0, 0.75, 0.30, 0.10))                     # glow