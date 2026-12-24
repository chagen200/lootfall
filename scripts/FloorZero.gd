extends Node2D
## FLOOR ZERO - the surface. The town every crawler leaves from: a training yard,
## the loot market, your own house, a perk shrine, and the stair down into the crawl.
##
## Code-drawn like the house interior (no assets, one dark palette), and it answers
## the same questions the interior does -- room_rect_global() for the player clamp and
## hotspot_at() for the E key -- so the Game wires it with the exact code path the
## safehouse already uses. Nothing in here carries a stat, a clock or a rule: Floor
## Zero is outside the dungeon, so there is no collapse and nothing to fight but straw.

signal dummy_down          # a training dummy took its last hit (the board listens)
signal training_started    # the yard went live
signal dashed              # the crawler dashed (a verb the surface board teaches)

const Chrome := preload("res://scripts/Chrome.gd")

const AREA := Rect2(-840.0, -300.0, 1680.0, 900.0)    # walkable plaza (local), y -300..600
const SPAWN := Vector2(0.0, 230.0)                    # where a crawler lands
const BOUNDS := Rect2(-1200.0, -600.0, 2400.0, 1500.0) # the drawn world; always covers the frame

## Station anchors (local space). Ids are the same words the Game's surface handler
## switches on, so a new station is one entry here + one arm there. Held down at
## y ~90 (building tops ~y-38) so the tutorial board in the top-right corner never
## sits on a building or hides its focus glyph.
const STATIONS := {
	"tutorial": Vector2(-750.0, 90.0),
	"market": Vector2(-450.0, 90.0),
	"bounty": Vector2(-150.0, 90.0),
	"house": Vector2(150.0, 90.0),
	"tailor": Vector2(450.0, 90.0),
	"perks": Vector2(750.0, 90.0),
	"kennel": Vector2(-560.0, 330.0),
	"stairs": Vector2(0.0, 340.0),
	"scrapyard": Vector2(560.0, 330.0),
}

const STATION_NAMES := {
	"tutorial": "TRAINING YARD",
	"market": "LOOT MARKET",
	"bounty": "BOUNTY BOARD",
	"house": "YOUR HOUSE",
	"tailor": "THE TAILOR",
	"perks": "PERK SHRINE",
	"kennel": "THE KENNEL",
	"stairs": "THE STAIRS DOWN",
	"scrapyard": "THE SCRAPYARD",
}

## One-line blurb printed under the focused station's name.
const STATION_BLURB := {
	"tutorial": "learn the verbs before the dark teaches you",
	"market": "buy gear and draughts with banked credits",
	"bounty": "repeatable contracts that pay into your level",
	"house": "claim it once, keep it every floor, every dive",
	"tailor": "paint your body, cloak, accent and blade - free",
	"perks": "permanent upgrades that follow you down",
	"kennel": "adopt a body that walks beside you into the dark",
	"stairs": "step down and the crawl begins",
	"scrapyard": "smelt what you outgrew, or reforge the slot at your depth",
}

## The flat glyph that floats over a focused station (Chrome.glyph_points kinds).
const STATION_GLYPH := {
	"tutorial": "blade",
	"market": "coin",
	"bounty": "chevron",
	"house": "house",
	"tailor": "diamond",
	"perks": "spark",
	"kennel": "chevron",
	"stairs": "chevron",
	"scrapyard": "spark",
}

const REACH := 92.0        # how close a crawler must stand to use a station
const DUMMY_HP := 3

var _focus := ""
var _t := 0.0
var _acc := 0.0
var _stars: Array = []                  # fixed star field (seeded once, never moves)
var _dummies: Array = []                # [{pos, hp, down, respawn}]
var _respawn := 0.0
var training := false
var trained := 0                        # dummies flattened this session
var _atk_latch := false                 # swing edge-detect (is_action_pressed + latch, not just_pressed)
var _dash_latch := false                # dash edge-detect, same reason
var notice := ""                        # one-line banner under the plaza (surface messages)
var _notice_t := 0.0

func _ready() -> void:
	z_index = -5                        # ground draws under the hero; the game adds the player after
	_seed_stars()
	_seed_dummies()

## --- the two questions the Game asks every frame (same surface as HouseInterior) ---

func room_rect_global() -> Rect2:
	return Rect2(position + AREA.position, AREA.size)

## Which station (if any) is the crawler standing at? World pos -> id or "".
func hotspot_at(gpos: Vector2) -> String:
	var lp := gpos - position
	var best := ""
	var best_d := REACH
	for id in STATIONS:
		var d: float = lp.distance_to(STATIONS[id])
		if d < best_d:
			best_d = d
			best = String(id)
	return best

func set_focus(id: String) -> void:
	if _focus != id:
		_focus = id
		queue_redraw()

## A one-line caption along the bottom of the plaza (the surface has no HUD).
func say(text: String) -> void:
	notice = text
	_notice_t = 5.0
	queue_redraw()

## --- training yard ---------------------------------------------------------

func _seed_dummies() -> void:
	_dummies.clear()
	var xs := [-830.0, -750.0, -670.0]
	for x in xs:
		_dummies.append({"pos": Vector2(x, 190.0), "hp": DUMMY_HP, "down": false, "respawn": 0.0})

func start_training() -> void:
	if training:
		return
	training = true
	for d in _dummies:
		d["hp"] = DUMMY_HP
		d["down"] = false
		d["respawn"] = 0.0
	training_started.emit()
	queue_redraw()

## Called each frame by the Game while the crawler is on the surface. Counts real
## swings: Player.attack_hits() is the SAME facing-arc query the live combat uses, so
## a swing that would miss a monster misses a dummy too - the yard cannot teach a lie.
func tick_train(player, delta: float) -> void:
	if not is_instance_valid(player):
		return
	# Dash is a plaza-wide verb - it counts wherever the crawler stands, training or not,
	# so the board can teach it before the crawler ever wanders into the yard.
	var dash: bool = Input.is_action_pressed("dash")
	if dash and not _dash_latch:
		_dash_latch = true
		dashed.emit()
	elif not dash:
		_dash_latch = false
	if not training:
		return
	if _respawn > 0.0:
		_respawn = maxf(0.0, _respawn - delta)
		if _respawn == 0.0:
			for d in _dummies:
				if bool(d["down"]):
					d["down"] = false
					d["hp"] = DUMMY_HP
			queue_redraw()
	var atk: bool = Input.is_action_pressed("attack")
	if atk and not _atk_latch:
		_atk_latch = true
		var struck := false
		for d in _dummies:
			if bool(d["down"]) or int(d["hp"]) <= 0:
				continue
			if player.attack_hits(position + Vector2(d["pos"]), 16.0):
				d["hp"] = int(d["hp"]) - 1
				struck = true
				if int(d["hp"]) <= 0:
					d["down"] = true
					trained += 1
					_respawn = 2.5
					dummy_down.emit()
		if struck:
			if Sfx != null:
				Sfx.play("hit", -6.0)
			queue_redraw()
	elif not atk:
		_atk_latch = false

func _process(delta: float) -> void:
	_t += delta
	_acc += delta
	if _notice_t > 0.0:
		_notice_t = maxf(0.0, _notice_t - delta)
		if _notice_t == 0.0 and notice != "":
			notice = ""
			queue_redraw()
	if _acc >= 0.10:
		_acc = 0.0
		queue_redraw()

## --- star field (deterministic: one seeded roll, kept forever) --------------

func _seed_stars() -> void:
	_stars.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261224
	for i in 120:
		var x := rng.randf_range(AREA.position.x, AREA.end.x)
		var y := rng.randf_range(AREA.position.y - 110.0, AREA.position.y - 6.0)
		_stars.append({"p": Vector2(x, y), "s": rng.randf_range(0.8, 2.0), "a": rng.randf_range(0.25, 0.9)})

## --- draw ------------------------------------------------------------------

func _draw() -> void:
	var f := ThemeDB.fallback_font
	_sky(f)
	_ground()
	# station buildings + labels
	for id in STATIONS:
		_draw_station(String(id), STATIONS[id])
	_stairs()
	_header(f)
	if notice != "":
		draw_rect(Rect2(AREA.position.x + 150.0, AREA.end.y - 50.0, AREA.size.x - 300.0, 34.0), Color(0.05, 0.05, 0.07, 0.74))
		draw_string(f, Vector2(AREA.position.x + 170.0, AREA.end.y - 27.0), notice,
			HORIZONTAL_ALIGNMENT_LEFT, AREA.size.x - 340.0, 16, Color(0.93, 0.95, 0.99))

## The band across the top of the plaza: the place name and the crawler's wallet.
func _header(f: Font) -> void:
	var top: float = AREA.position.y + 8.0
	draw_rect(Rect2(AREA.position.x, top, AREA.size.x, 36.0), Color(0.05, 0.05, 0.07, 0.72))
	draw_string(f, Vector2(AREA.position.x + 20.0, top + 25.0), "FLOOR ZERO  -  THE SURFACE",
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, 19, Color(0.98, 0.84, 0.44))
	draw_string(f, Vector2(AREA.position.x + 470.0, top + 25.0),
		"LEVEL %d       %dc BANKED       DEEPEST FLOOR %d" % [GameState.level(), GameState.credits, GameState.best_floor],
		HORIZONTAL_ALIGNMENT_LEFT, 520.0, 15, Color(0.70, 0.78, 0.84))

func _sky(_f: Font) -> void:
	draw_rect(BOUNDS, Color(0.04, 0.05, 0.09))
	# a moon in the sliver of sky above the plaza, left of centre
	draw_circle(Vector2(-560.0, -365.0), 30.0, Color(0.72, 0.78, 0.92, 0.16))
	draw_circle(Vector2(-560.0, -365.0), 19.0, Color(0.86, 0.90, 0.98, 0.85))
	draw_circle(Vector2(-540.0, -359.0), 16.0, Color(0.04, 0.05, 0.09, 0.9))
	# stars
	for s in _stars:
		draw_circle(s["p"], float(s["s"]), Color(0.85, 0.90, 1.0, float(s["a"]) * 0.7))
	# distant ruin silhouettes along the skyline
	var base := AREA.position.y
	var j := 0
	var x := AREA.position.x
	while x < AREA.end.x:
		var w := 44.0 + float((j * 37) % 46)
		var h := 30.0 + float((j * 53) % 58)
		draw_rect(Rect2(x, base - h, w, h), Color(0.07, 0.075, 0.11))
		x += w + 18.0
		j += 1

func _ground() -> void:
	# plaza slabs: a grid of subtly varied dark stones
	draw_rect(AREA, Color(0.09, 0.10, 0.13))
	var cell := 96.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var gx := AREA.position.x
	while gx < AREA.end.x:
		var gy := AREA.position.y
		while gy < AREA.end.y:
			var k := rng.randf()
			var c := Color(0.10 + k * 0.03, 0.11 + k * 0.03, 0.145 + k * 0.03)
			draw_rect(Rect2(gx + 2.0, gy + 2.0, cell - 4.0, cell - 4.0), c)
			gy += cell
		gx += cell
	# a worn path from the plaza centre to the stairs
	draw_rect(Rect2(-70.0, AREA.position.y + 40.0, 140.0, AREA.size.y), Color(0.125, 0.135, 0.165))
	# edge walls
	var t := 30.0
	draw_rect(Rect2(AREA.position.x - t, AREA.position.y - t, AREA.size.x + t * 2.0, t), Color(0.12, 0.125, 0.15))
	draw_rect(Rect2(AREA.position.x - t, AREA.end.y, AREA.size.x + t * 2.0, t), Color(0.12, 0.125, 0.15))

## One station: a building drawn above its anchor, then the sign + focus glyph below.
func _draw_station(id: String, p: Vector2) -> void:
	var lit := _focus == id
	_building(id, p, lit)
	var f := ThemeDB.fallback_font
	var name_col := Color(0.98, 0.84, 0.44) if lit else Color(0.62, 0.66, 0.74)
	draw_string(f, p + Vector2(-120.0, 40.0), String(STATION_NAMES[id]), HORIZONTAL_ALIGNMENT_CENTER, 240.0, 14, name_col)
	draw_string(f, p + Vector2(-129.0, 60.0), String(STATION_BLURB[id]), HORIZONTAL_ALIGNMENT_CENTER, 258.0, 11, Color(0.44, 0.50, 0.58))
	if lit:
		var g: PackedVector2Array = Chrome.glyph_points(String(STATION_GLYPH.get(id, "spark")), 1.1)
		var pts := PackedVector2Array()
		for v in g:
			pts.append(p + Vector2(0.0, -96.0) + v)
		draw_polygon(pts, PackedColorArray([Color(1.0, 0.92, 0.55)]))
		draw_string(f, p + Vector2(-6.0, -110.0), "E", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, Color(1.0, 0.92, 0.55))

func _building(id: String, p: Vector2, lit: bool) -> void:
	var flick := 0.5 + 0.5 * sin(_t * 6.0)
	var wall := Color(0.16, 0.16, 0.20)
	var roof := Color(0.12, 0.12, 0.16)
	match id:
		"tutorial":
			draw_rect(Rect2(p + Vector2(-70.0, -78.0), Vector2(140.0, 70.0)), wall)
			draw_rect(Rect2(p + Vector2(-80.0, -96.0), Vector2(160.0, 22.0)), roof)
			# a rack of straw dummies behind the shed
			for i in 3:
				var dx := -60.0 + float(i) * 30.0
				draw_rect(Rect2(p + Vector2(dx - 5.0, -66.0), Vector2(10.0, 26.0)), Color(0.52, 0.44, 0.26))
				draw_circle(p + Vector2(dx, -70.0), 7.0, Color(0.60, 0.52, 0.32))
		"market":
			draw_rect(Rect2(p + Vector2(-76.0, -70.0), Vector2(152.0, 62.0)), wall)
			# a striped awning
			for i in 6:
				var cx := -76.0 + float(i) * 25.4
				var col := Color(0.55, 0.22, 0.22) if i % 2 == 0 else Color(0.80, 0.72, 0.50)
				draw_rect(Rect2(p + Vector2(cx, -88.0), Vector2(25.4, 20.0)), col)
			# crates + a gold coin mark
			draw_rect(Rect2(p + Vector2(-58.0, -8.0), Vector2(20.0, 20.0)), Color(0.30, 0.22, 0.12))
			draw_rect(Rect2(p + Vector2(-34.0, -6.0), Vector2(16.0, 18.0)), Color(0.34, 0.25, 0.14))
			draw_circle(p + Vector2(30.0, -30.0), 12.0, Color(0.95, 0.80, 0.35))
		"house":
			# a cottage with a pitched roof and a lit window
			draw_rect(Rect2(p + Vector2(-84.0, -74.0), Vector2(168.0, 66.0)), wall)
			var pt := PackedVector2Array([p + Vector2(-96.0, -74.0), p + Vector2(0.0, -128.0), p + Vector2(96.0, -74.0)])
			draw_colored_polygon(pt, roof)
			draw_rect(Rect2(p + Vector2(-18.0, -8.0), Vector2(36.0, 34.0)), Color(0.22, 0.16, 0.11))   # door
			draw_rect(Rect2(p + Vector2(44.0, -56.0), Vector2(26.0, 24.0)), Color(0.24, 0.18, 0.10))
			draw_rect(Rect2(p + Vector2(47.0, -53.0), Vector2(20.0, 18.0)), Color(1.0, 0.72, 0.28, 0.35 + flick * 0.3))
			if bool(GameState.safehouse_owned):
				draw_rect(Rect2(p + Vector2(-70.0, -56.0), Vector2(26.0, 24.0)), Color(1.0, 0.72, 0.28, 0.30 + flick * 0.25))
		"perks":
			# a stone shrine with a floating orb
			draw_rect(Rect2(p + Vector2(-40.0, -60.0), Vector2(80.0, 52.0)), Color(0.20, 0.20, 0.26))
			draw_rect(Rect2(p + Vector2(-26.0, -78.0), Vector2(52.0, 20.0)), Color(0.26, 0.26, 0.32))
			var bob := sin(_t * 2.0) * 4.0
			draw_circle(p + Vector2(0.0, -104.0 + bob), 13.0, Color(0.55, 0.80, 1.0, 0.30))
			draw_circle(p + Vector2(0.0, -104.0 + bob), 8.0, Color(0.62, 0.86, 1.0, 0.9))
			draw_circle(p + Vector2(0.0, -104.0 + bob), 3.5, Color(0.92, 0.98, 1.0))
		"bounty":
			# a pinned notice board on two posts
			draw_rect(Rect2(p + Vector2(-10.0, -66.0), Vector2(8.0, 66.0)), Color(0.24, 0.18, 0.12))
			draw_rect(Rect2(p + Vector2(2.0, -66.0), Vector2(8.0, 66.0)), Color(0.24, 0.18, 0.12))
			draw_rect(Rect2(p + Vector2(-64.0, -62.0), Vector2(128.0, 56.0)), Color(0.30, 0.23, 0.14))
			draw_rect(Rect2(p + Vector2(-58.0, -56.0), Vector2(116.0, 44.0)), Color(0.38, 0.30, 0.19))
			for i in 4:
				var cx := -44.0 + float(i) * 26.0
				var cy := -50.0 + float(i % 2) * 18.0
				draw_rect(Rect2(p + Vector2(cx, cy), Vector2(18.0, 14.0)), Color(0.86, 0.82, 0.68))
				draw_circle(p + Vector2(cx + 9.0, cy + 1.0), 1.6, Color(0.62, 0.20, 0.18))
		"tailor":
			# a drapers' shop: striped awning, hanging bolts in bright dyes, a dress form
			draw_rect(Rect2(p + Vector2(-72.0, -66.0), Vector2(144.0, 58.0)), wall)
			for i in 5:
				var ax := -72.0 + float(i) * 28.8
				var ac := Color(0.42, 0.30, 0.60) if i % 2 == 0 else Color(0.72, 0.62, 0.78)
				draw_rect(Rect2(p + Vector2(ax, -84.0), Vector2(28.8, 18.0)), ac)
			var dyes := [Color(0.70, 0.24, 0.30), Color(0.24, 0.54, 0.62), Color(0.78, 0.62, 0.24)]
			for i in 3:
				draw_rect(Rect2(p + Vector2(-56.0 + float(i) * 20.0, -6.0), Vector2(14.0, 30.0)), dyes[i])
			draw_circle(p + Vector2(42.0, -34.0), 7.0, Color(0.82, 0.78, 0.70))
			var form := PackedVector2Array([p + Vector2(36.0, -28.0), p + Vector2(48.0, -28.0), p + Vector2(52.0, -2.0), p + Vector2(32.0, -2.0)])
			draw_colored_polygon(form, Color(0.50, 0.40, 0.62))
		"kennel":
			# a low hutch with a round burrow-door and a fenced pen out front
			draw_rect(Rect2(p + Vector2(-58.0, -58.0), Vector2(116.0, 50.0)), wall)
			var gable := PackedVector2Array([p + Vector2(-68.0, -58.0), p + Vector2(0.0, -96.0), p + Vector2(68.0, -58.0)])
			draw_colored_polygon(gable, roof)
			draw_circle(p + Vector2(0.0, -18.0), 15.0, Color(0.07, 0.08, 0.11))       # burrow door
			draw_circle(p + Vector2(0.0, -18.0), 15.0, Color(0.16, 0.16, 0.20), false, 3.0)
			# pen fence: short posts and rails to the near side
			for i in 5:
				var fx := -70.0 + float(i) * 34.0
				draw_rect(Rect2(p + Vector2(fx, 6.0), Vector2(6.0, 24.0)), Color(0.30, 0.24, 0.16))
			draw_rect(Rect2(p + Vector2(-72.0, 12.0), Vector2(148.0, 4.0)), Color(0.36, 0.29, 0.19))
			draw_rect(Rect2(p + Vector2(-72.0, 22.0), Vector2(148.0, 4.0)), Color(0.32, 0.26, 0.17))
			var wag := sin(_t * 4.0) * 6.0
			draw_rect(Rect2(p + Vector2(84.0, -8.0), Vector2(16.0, 16.0)), Color(0.62, 0.48, 0.28))  # a feeding bowl
			draw_circle(p + Vector2(92.0, 0.0), 5.0, Color(0.90, 0.86, 0.72, 0.5 + 0.3 * absf(sin(_t * 3.0))))
			draw_rect(Rect2(p + Vector2(-96.0, -22.0 + wag * 0.2), Vector2(3.0, 14.0)), Color(0.55, 0.42, 0.24)) # a tail thumping by the door

		"scrapyard":
			# a squat brick foundry: chimney, a glowing furnace mouth, an anvil on the apron
			draw_rect(Rect2(p + Vector2(-64.0, -62.0), Vector2(128.0, 54.0)), Color(0.20, 0.14, 0.12))
			draw_rect(Rect2(p + Vector2(-74.0, -78.0), Vector2(148.0, 18.0)), roof)
			draw_rect(Rect2(p + Vector2(34.0, -132.0), Vector2(22.0, 56.0)), Color(0.17, 0.13, 0.12))
			draw_rect(Rect2(p + Vector2(30.0, -80.0), Vector2(30.0, 10.0)), Color(0.24, 0.18, 0.15))
			var hearth := 0.5 + 0.5 * sin(_t * 5.0)
			draw_rect(Rect2(p + Vector2(-26.0, -34.0), Vector2(52.0, 30.0)), Color(0.06, 0.05, 0.05))
			draw_rect(Rect2(p + Vector2(-20.0, -28.0), Vector2(40.0, 22.0)), Color(1.0, 0.52, 0.20, 0.55 + hearth * 0.35))
			draw_circle(p + Vector2(0.0, -18.0), 12.0, Color(1.0, 0.72, 0.34, 0.30 + hearth * 0.25))
			draw_rect(Rect2(p + Vector2(-92.0, -2.0), Vector2(34.0, 20.0)), Color(0.30, 0.26, 0.22))
			draw_rect(Rect2(p + Vector2(-84.0, -16.0), Vector2(16.0, 16.0)), Color(0.34, 0.30, 0.26))
			draw_rect(Rect2(p + Vector2(62.0, -6.0), Vector2(30.0, 22.0)), Color(0.28, 0.24, 0.20))
			draw_rect(Rect2(p + Vector2(70.0, -20.0), Vector2(14.0, 16.0)), Color(0.32, 0.28, 0.24))
			draw_rect(Rect2(p + Vector2(56.0, 14.0), Vector2(44.0, 8.0)), Color(0.20, 0.20, 0.24))
			draw_rect(Rect2(p + Vector2(66.0, 6.0), Vector2(24.0, 10.0)), Color(0.36, 0.36, 0.40))
			for i in 3:
				var sx := -40.0 + float(i) * 22.0
				draw_rect(Rect2(p + Vector2(sx, 16.0), Vector2(10.0, 8.0)), Color(0.26, 0.22, 0.18))
		"stairs":
			# a stone stairwell dropping out of the plaza, with a warm glow from below
			draw_rect(Rect2(p + Vector2(-120.0, -36.0), Vector2(240.0, 96.0)), Color(0.06, 0.06, 0.08))
			for i in 5:
				var sy := p.y - 30.0 + float(i) * 17.0
				var sw := 200.0 - float(i) * 22.0
				draw_rect(Rect2(p.x - sw * 0.5, sy, sw, 14.0), Color(0.16 + float(i) * 0.02, 0.16, 0.19))
			var glow := 0.35 + 0.15 * sin(_t * 3.0)
			draw_rect(Rect2(p + Vector2(-84.0, 8.0), Vector2(168.0, 44.0)), Color(1.0, 0.72, 0.30, glow * 0.24))
			var f := ThemeDB.fallback_font
			draw_string(f, p + Vector2(-120.0, 116.0), "DOWN TO THE CRAWL", HORIZONTAL_ALIGNMENT_CENTER, 240.0, 13, Color(0.95, 0.72, 0.40))

func _stairs() -> void:
	# training dummies stand in the plaza once the yard is armed
	if not training:
		return
	for d in _dummies:
		var dp: Vector2 = position + Vector2(d["pos"])
		if bool(d["down"]):
			draw_line(dp + Vector2(-14.0, 6.0), dp + Vector2(14.0, 6.0), Color(0.32, 0.26, 0.16), 3.0)
			continue
		draw_rect(Rect2(dp + Vector2(-9.0, -22.0), Vector2(18.0, 40.0)), Color(0.50, 0.42, 0.24))
		draw_circle(dp + Vector2(0.0, -28.0), 10.0, Color(0.60, 0.52, 0.30))
		draw_line(dp + Vector2(-16.0, -18.0), dp + Vector2(16.0, -18.0), Color(0.40, 0.33, 0.18), 3.0)
		var hp := int(d["hp"])
		if hp < DUMMY_HP:
			draw_rect(Rect2(dp + Vector2(-20.0, -40.0), Vector2(40.0, 4.0)), Color(0.20, 0.10, 0.10))
			draw_rect(Rect2(dp + Vector2(-20.0, -40.0), Vector2(40.0 * float(hp) / float(DUMMY_HP), 4.0)), Color(0.85, 0.40, 0.30))
