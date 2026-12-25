extends Node2D
## A safehouse is found on every floor: a squat door set into the seam of the
## wall, one per floor, always in the same place for a given floor seed.
##
## Claim it once with gold and it is PERMANENT - it shows up on every future
## dive, on every floor, for the whole party. Add-ons are bought later with
## gold, also permanent, also party-wide. Inside the house the collapse clock
## stops and nothing follows you in.
##
## Layout rules live in static funcs so the headless harness can assert them
## without building a scene.

const RADIUS := 62.0           # how close you must stand to use it
const DISCOVER := 170.0        # how close you must come before the door is even drawn
const WARD := 96.0             # monsters are thrown back to this ring
const REST_HP := 4.0           # hp per second while resting in your own house
const CLAIM_PRICE := 300       # one-time, permanent, paid in run gold
const MAX_ADDONS := 6

## A safehouse is not signposted. The Game flips this the first time the crawler
## comes near (radius scaled by whatever they can see with), and until then the
## house does not exist on the floor.
var revealed := false

## Where the yard's veterans stand, in show order. All inside the ward ring,
## clear of the door approach and the walls.
const VET_SLOTS := [Vector2(-70, 52), Vector2(70, 52), Vector2(-88, 14),
	Vector2(88, 14), Vector2(-58, 66), Vector2(58, 66)]

## Order matters: the HUD lists these by index and 1..5 buy them.
const ADDONS := [
	{"id": "hearth",  "name": "Hearth",    "price": 150, "blurb": "heals to full and burns off curses when you step inside"},
	{"id": "strongbox", "name": "Strongbox", "price": 250, "blurb": "bank carried gold from inside the house, no stair needed"},
	{"id": "lantern", "name": "Lantern",  "price": 200, "blurb": "lights every way down on the floor you are standing on"},
	{"id": "bunk",    "name": "Bunk",     "price": 350, "blurb": "one free revive per floor for a fallen delver"},
	{"id": "forge",   "name": "Forge",     "price": 450, "blurb": "press F inside to spend banked credits on permanent gear levels"},
	{"id": "shrine",  "name": "Shrine",   "price": 500, "blurb": "cosmetic: keeps a tally of the deepest run in the house"},
]

## Which add-ons the save actually owns, in build order. Static so the
## headless harness can assert the filter without a scene.
static func addons_built(addons: Dictionary) -> Array:
	var out: Array = []
	for a in ADDONS:
		if bool(addons.get(String(a["id"]), false)):
			out.append(String(a["id"]))
	return out


## The yard shows at most this many veterans - the roster can grow to 24,
## the yard cannot.
static func veterans_shown(count: int) -> int:
	return clampi(count, 0, VET_SLOTS.size())


## Deterministic spot: hashed off the floor so the door is always in the same
## place on the same floor, but never in the same place twice in a row.
## `scale` pulls the door toward the middle so it stays inside a tighter arena.
static func spot(floor_num: int, seed_v: int, scale := 1.0) -> Vector2:
	var h: int = (floor_num * 7919) ^ (seed_v * 104729)
	h = absi(h)
	var x: float = (float(h % 1200) - 600.0) * scale
	var y: float = (float((h / 13) % 900) - 450.0) * scale
	# keep clear of the spawn ring so you never spawn on top of the door - and on a
	# big deck the door sits a real walk from the drop (Chase, 2026-12-25)
	var v := Vector2(x, y)
	var near: float = maxf(210.0, 300.0 * scale)
	if v.length() < near:
		v = v.normalized() * (near + 50.0)
	return v

static func claim_price() -> int:
	return CLAIM_PRICE

static func addon(id: String) -> Dictionary:
	for a in ADDONS:
		if String(a["id"]) == id:
			return a
	return {}

## Buying rules, in one place. Returns "" when the purchase is legal,
## otherwise the line the HUD shows.
static func can_buy(addons: Dictionary, id: String, gold: int, owned_house: bool) -> String:
	if not owned_house:
		return "claim the house first"
	var a := addon(id)
	if a.is_empty():
		return "no such fitting"
	if bool(addons.get(id, false)):
		return "already fitted"
	var price := int(a["price"])
	if gold < price:
		return "%s costs %dg (carrying %dg)" % [String(a["name"]), price, gold]
	return ""

static func price_of(id: String) -> int:
	var a := addon(id)
	return int(a.get("price", 0))

static func has(addons: Dictionary, id: String) -> bool:
	return bool(addons.get(id, false))

## The clock only stops for a house you actually own, and only while you are
## standing in it. Nobody else can claim a house you already own.
static func clock_paused(inside: bool, owned_house: bool) -> bool:
	return inside and owned_house

## --- sanctuary rules ------------------------------------------------------
## Any house is a shelter: a doorway is a doorway, claimed or not, and nothing
## lands a hit on you while you stand in it. That alone makes a found house an
## easier place to breathe on a floor you have no business surviving yet.
static func shelter(inside: bool) -> bool:
	return inside

## A house you own is a proper sanctuary: it stops the collapse, tops you up
## over time, and throws monsters back off its ward ring.
static func sanctuary(inside: bool, owned_house: bool) -> bool:
	return inside and owned_house

## How far off the house monsters are held. 0 = no ward, they walk right in.
static func ward_of(inside: bool, owned_house: bool) -> float:
	return WARD if sanctuary(inside, owned_house) else 0.0

## Co-op: a claimed house belongs to the party, so every member can use it.
static func shared_with(members: int) -> int:
	return maxi(1, members)

func _draw() -> void:
	if not revealed:
		return          # unfound: the wall shows nothing until you get close
	var owned_now: bool = bool(GameState.safehouse_owned)
	var lit := owned_now
	var t := float(Time.get_ticks_msec())
	# --- ward ring: only a house you own holds monsters off (Safehouse.WARD)
	if lit:
		var pulse: float = 0.16 + 0.05 * sin(t / 700.0)
		draw_arc(Vector2.ZERO, WARD, 0.0, TAU, 48, Color(0.85, 0.72, 0.42, pulse * 0.75), 2.0)
		draw_arc(Vector2.ZERO, WARD - 3.0, 0.0, TAU, 48, Color(0.55, 0.42, 0.22, pulse * 0.4), 1.0)
	# ground shadow + a worn path up to the door
	draw_circle(Vector2(0, 26), 62.0, Color(0.0, 0.0, 0.0, 0.30))
	draw_rect(Rect2(-16, 26, 32, 46), Color(0.30, 0.27, 0.22, 0.35), true)
	# --- walls
	var wall := Rect2(-56, -34, 112, 76)
	draw_rect(wall, Color(0.12, 0.13, 0.16, 1.0), true)
	draw_rect(wall.grow(-3.0), Color(0.40, 0.31, 0.24, 1.0), true)
	# brick courses
	for i in range(1, 5):
		var yy: float = wall.position.y + 14.0 * float(i)
		draw_line(Vector2(wall.position.x + 4.0, yy), Vector2(wall.end.x - 4.0, yy), Color(0.31, 0.24, 0.18, 0.7), 1.0)
	# --- roof: two pitched slabs with an overhang
	var roof := PackedVector2Array([
		Vector2(-70, -34), Vector2(70, -34), Vector2(52, -74), Vector2(-52, -74),
	])
	draw_colored_polygon(roof, Color(0.24, 0.20, 0.24, 1.0))
	draw_polyline(PackedVector2Array([Vector2(-70, -34), Vector2(-52, -74), Vector2(52, -74), Vector2(70, -34)]),
		Color(0.14, 0.12, 0.15, 1.0), 3.0)
	draw_rect(Rect2(-52, -78, 104, 6), Color(0.16, 0.14, 0.17, 1.0), true)
	# chimney
	draw_rect(Rect2(30, -96, 16, 26), Color(0.26, 0.22, 0.24, 1.0), true)
	draw_rect(Rect2(28, -100, 20, 6), Color(0.18, 0.16, 0.19, 1.0), true)
	# --- doorway
	draw_rect(Rect2(-20, -6, 40, 48), Color(0.09, 0.08, 0.09, 1.0), true)
	draw_rect(Rect2(-17, -3, 34, 45), Color(0.46, 0.32, 0.20, 1.0), true)
	draw_rect(Rect2(-17, -3, 34, 5), Color(0.56, 0.40, 0.25, 1.0), true)
	draw_circle(Vector2(10, 20), 2.6, Color(0.88, 0.74, 0.38, 1.0))
	# door step
	draw_rect(Rect2(-26, 40, 52, 7), Color(0.32, 0.30, 0.28, 1.0), true)
	# --- window
	var pane := Rect2(-46, 4, 20, 20)
	draw_rect(pane, Color(0.10, 0.10, 0.12, 1.0), true)
	if lit:
		draw_rect(pane.grow(-3.0), Color(1.0, 0.86, 0.48, 0.95), true)
		draw_circle(Vector2(-36, 14), 26.0, Color(1.0, 0.84, 0.48, 0.10))
	else:
		draw_rect(pane.grow(-3.0), Color(0.20, 0.23, 0.28, 0.95), true)
	draw_line(Vector2(-36, 4), Vector2(-36, 24), Color(0.14, 0.12, 0.13, 1.0), 2.0)
	draw_line(Vector2(-46, 14), Vector2(-26, 14), Color(0.14, 0.12, 0.13, 1.0), 2.0)
	# --- sign over the door
	var board := Rect2(-34, -32, 68, 13)
	draw_rect(board, Color(0.13, 0.15, 0.18, 1.0), true)
	draw_rect(board.grow(-2.0), Color(0.20, 0.24, 0.30, 1.0), true)
	var label := "SAFEHOUSE" if lit else "VACANT"
	draw_string(ThemeDB.fallback_font, Vector2(-30, -22), label, HORIZONTAL_ALIGNMENT_LEFT, -1,
		10, Color(0.98, 0.88, 0.62) if lit else Color(0.62, 0.74, 0.92))
	if lit:
		# lanterns either side of the door + warm spill across the floor
		draw_circle(Vector2(0, 44), 78.0, Color(0.98, 0.78, 0.42, 0.07))
		for sx in [-26.0, 26.0]:
			draw_circle(Vector2(sx, 2), 5.0, Color(1.0, 0.86, 0.52, 0.95))
			draw_circle(Vector2(sx, 2), 13.0, Color(1.0, 0.80, 0.42, 0.12))
		# hearth smoke
		for i in range(3):
			var k: float = fmod(t / 900.0 + float(i) * 0.33, 1.0)
			draw_circle(Vector2(38.0 + 6.0 * sin(k * 6.28 + float(i)), -104.0 - 34.0 * k),
				5.0 - 3.0 * k, Color(0.75, 0.75, 0.78, 0.22 * (1.0 - k)))
	else:
		# unclaimed: a cold beacon, readable from a distance
		var p := 0.55 + 0.35 * sin(t / 420.0)
		draw_circle(Vector2(0, -118), 7.0, Color(0.62, 0.84, 1.0, p))
		draw_line(Vector2(0, -110), Vector2(0, -100), Color(0.62, 0.84, 1.0, p * 0.8), 2.0)
	_draw_addons(t)
	_draw_veterans(t)


## --- owned add-ons: the house grows what it bought -------------------------
func _draw_addons(t: float) -> void:
	if not bool(GameState.safehouse_owned):
		return
	var owned: Dictionary = GameState.safehouse_addons
	# hearth: the window burns warmer and the chimney works harder
	if bool(owned.get("hearth", false)):
		var glow := 0.75 + 0.25 * sin(t / 260.0)
		draw_rect(Rect2(-43, 7, 14, 14), Color(1.0, 0.62 + 0.2 * glow, 0.25, 0.5 * glow), true)
		for i in range(2):
			var k := fmod(t / 1100.0 + float(i) * 0.5, 1.0)
			draw_circle(Vector2(38.0 + 8.0 * sin(k * 6.28 + float(i) * 2.0), -104.0 - 46.0 * k),
				6.0 - 4.0 * k, Color(0.85, 0.62, 0.42, 0.16 * (1.0 - k)))
	# strongbox: a chest against the left wall
	if bool(owned.get("strongbox", false)):
		var c := Vector2(-74, 34)
		draw_circle(c + Vector2(2, 5), 11.0, Color(0, 0, 0, 0.30))
		draw_rect(Rect2(c + Vector2(-10, -7), Vector2(20, 13)), Color(0.30, 0.22, 0.15, 1.0), true)
		draw_rect(Rect2(c + Vector2(-10, -7), Vector2(20, 5)), Color(0.38, 0.28, 0.19, 1.0), true)
		draw_rect(Rect2(c + Vector2(-2, -7), Vector2(4, 13)), Color(0.20, 0.20, 0.23, 1.0), true)
		draw_circle(c + Vector2(0, 1), 1.8, Color(0.88, 0.74, 0.38, 1.0))
	# lantern: a lamp post lighting the yard
	if bool(owned.get("lantern", false)):
		var c := Vector2(74, 30)
		var fl := 0.8 + 0.2 * sin(t / 180.0)
		draw_rect(Rect2(c + Vector2(-1.5, -14), Vector2(3, 30)), Color(0.20, 0.18, 0.20, 1.0), true)
		draw_circle(c + Vector2(0, -16), 9.0, Color(1.0, 0.82, 0.45, 0.10 * fl))
		draw_circle(c + Vector2(0, -16), 4.0, Color(1.0, 0.86, 0.52, 0.95 * fl))
	# bunk: a cot leaning on the left wall
	if bool(owned.get("bunk", false)):
		var c := Vector2(-78, 2)
		draw_rect(Rect2(c + Vector2(-9, -14), Vector2(18, 30)), Color(0.24, 0.19, 0.14, 1.0), true)
		draw_rect(Rect2(c + Vector2(-7, -12), Vector2(14, 26)), Color(0.34, 0.30, 0.38, 1.0), true)
		draw_rect(Rect2(c + Vector2(-7, -12), Vector2(14, 8)), Color(0.55, 0.53, 0.58, 1.0), true)
	# forge: anvil and live fire on the right
	if bool(owned.get("forge", false)):
		var c := Vector2(76, -8)
		var fl := 0.7 + 0.3 * sin(t / 150.0) + 0.15 * sin(t / 61.0)
		draw_circle(c + Vector2(0, -2), 20.0, Color(1.0, 0.55, 0.20, 0.08 * fl))
		draw_rect(Rect2(c + Vector2(-11, -6), Vector2(22, 14)), Color(0.16, 0.15, 0.17, 1.0), true)
		draw_circle(c + Vector2(0, -4), 6.0 * fl, Color(1.0, 0.52, 0.15, 0.9))
		draw_circle(c + Vector2(0, -5), 3.4 * fl, Color(1.0, 0.80, 0.35, 0.95))
		draw_rect(Rect2(c + Vector2(-7, 10), Vector2(14, 4)), Color(0.25, 0.26, 0.30, 1.0), true)
		draw_rect(Rect2(c + Vector2(-3, 14), Vector2(6, 5)), Color(0.20, 0.21, 0.24, 1.0), true)
		var k := fmod(t / 700.0, 1.0)
		if k < 0.6:
			draw_circle(c + Vector2(4.0 * sin(k * 9.0), -10.0 - 14.0 * k), 1.2,
				Color(1.0, 0.7, 0.3, 0.9 * (1.0 - k / 0.6)))
	# shrine: an obelisk keeping the tally of the deepest run
	if bool(owned.get("shrine", false)):
		var c := Vector2(-84, -38)
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(-7, 12), c + Vector2(7, 12), c + Vector2(3, -18), c + Vector2(-3, -18),
		]), Color(0.22, 0.23, 0.28, 1.0))
		var rune := 0.5 + 0.4 * sin(t / 800.0)
		draw_circle(c + Vector2(0, -4), 6.0, Color(0.55, 0.75, 1.0, 0.10 * rune))
		draw_arc(c + Vector2(0, -4), 3.4, 0.0, TAU, 12, Color(0.62, 0.84, 1.0, 0.8 * rune), 1.4)
		draw_string(ThemeDB.fallback_font, c + Vector2(-4, 9), str(maxi(GameState.safehouse_depth, 0)),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.62, 0.84, 1.0, 0.75))


## --- the veterans: NPC survivors who wait in the deep ----------------------
func _draw_veterans(t: float) -> void:
	if not bool(GameState.safehouse_owned):
		return
	var shown := veterans_shown(GameState.veterans.size())
	for i in range(shown):
		var v: Dictionary = GameState.veterans[i]
		var p: Vector2 = VET_SLOTS[i]
		var bob := 1.6 * sin(t / 640.0 + float(i) * 1.31)
		var c := p + Vector2(0, bob)
		var hue := fposmod(float(String(v.get("cls", "")).hash()) / 97.0, 1.0)
		var hood := Color.from_hsv(hue, 0.42, 0.72)
		draw_circle(Vector2(p.x, p.y + 12), 8.0, Color(0, 0, 0, 0.30))
		draw_rect(Rect2(c + Vector2(-5, -4), Vector2(10, 14)), Color(0.16, 0.15, 0.18, 1.0), true)
		draw_circle(c + Vector2(0, -8), 5.5, hood)
		draw_circle(c + Vector2(0, -7), 3.4, Color(0.07, 0.06, 0.08, 1.0))
		draw_line(c + Vector2(6, 8), c + Vector2(9, -10), Color(0.35, 0.30, 0.24, 1.0), 1.6)
		# crawls earned: embers over the head, capped at five
		var embers: int = clampi(int(v.get("crawls", 1)), 1, 5)
		for e in range(embers):
			var ex: float = c.x - (float(embers) - 1.0) * 2.6 + float(e) * 5.2
			draw_circle(Vector2(ex, c.y - 17 - 1.2 * sin(t / 500.0 + float(e))), 1.3,
				Color(1.0, 0.72, 0.35, 0.85))


func _process(_delta: float) -> void:
	queue_redraw()
