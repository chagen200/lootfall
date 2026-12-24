extends Node2D
## ATMOSPHERE - the air of a place: sand off the dunes, spores and fireflies in
## the growth, embers climbing out of the foundry floor.
##
## Cosmetic only, and camera-anchored: every particle is recycled inside a box
## around the camera, so a 3800px arena costs exactly what a 900px one does.
## The numbers all come out of Themes.gd ("atmos"), which means the air belongs
## to the same table as the palette and the props - a theme owns its weather.
##
## Drawn as plain circles/lines in _draw(): no textures, no particle systems,
## and one node for the whole layer.

const Themes := preload("res://scripts/Themes.gd")

const BOX := Vector2(1700.0, 1000.0)     # recycle box, wider than any viewport
const KINDS := ["motes", "ash", "sand", "ember", "firefly"]

var theme_id := Themes.DEFAULT
var alive := true                        # the DRESSING switch turns the air off

var _kind := "motes"
var _tint := Color(0.70, 0.75, 0.92)
var _wind := Vector2.ZERO
var _base_size := 1.5
var _clock := 0.0
var _anchored := false                   # first frame snaps the box onto the camera
var _parts: Array = []                   # [pos, vel, phase, radius, speed]
var _acc := 0.0                          # redraw throttle

## Rebuild the air for a theme. Deterministic for a given seed, like dressing.
func apply_theme(id: String, seed_v: int = 1337) -> void:
	theme_id = id
	var a: Dictionary = Themes.get_theme(id).get("atmos", {})
	_kind = String(a.get("kind", "motes"))
	if not KINDS.has(_kind):
		_kind = "motes"
	_tint = a.get("color", Color(0.70, 0.75, 0.92))
	_wind = a.get("wind", Vector2.ZERO)
	_base_size = float(a.get("size", 1.5))
	_anchored = false
	_parts.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var n: int = int(a.get("n", 60))
	for i in n:
		_parts.append([
			Vector2(rng.randf_range(-BOX.x, BOX.x) * 0.5, rng.randf_range(-BOX.y, BOX.y) * 0.5),
			Vector2(rng.randf_range(-6.0, 6.0), rng.randf_range(-6.0, 6.0)),
			rng.randf() * TAU,
			rng.randf_range(0.65, 1.85) * _base_size,
			rng.randf_range(0.5, 1.5),
		])
	queue_redraw()

## How many particles a theme claims - the harness asserts this is honest.
func count() -> int:
	return _parts.size()

func kind() -> String:
	return _kind

func _process(delta: float) -> void:
	if not alive or _parts.is_empty():
		return
	_clock += delta
	var cam := Vector2.ZERO
	var c2d := get_viewport().get_camera_2d()
	if c2d != null:
		cam = c2d.global_position
	if not _anchored and cam != Vector2.ZERO:
		# a floor is built far from the origin: drag the whole box to the camera
		# in one step, or the air sits off-screen until it drifts in
		_anchored = true
		for p in _parts:
			p[0] = (p[0] as Vector2) + cam
	var half := BOX * 0.5
	for p in _parts:
		var pos: Vector2 = p[0]
		var vel: Vector2 = p[1]
		var ph: float = p[2]
		var sp: float = p[4]
		match _kind:
			"sand":
				# a wind that gusts: the same gale, now harder, now easing
				var gust := 0.55 + 0.45 * sin(_clock * 0.9 + ph * 0.3)
				pos += (_wind * gust + vel * 0.15) * delta * sp
			"ember":
				pos.y -= (22.0 + 26.0 * sp) * delta
				pos.x += sin(_clock * 1.6 + ph) * 16.0 * delta
			"firefly":
				pos += vel * delta * 0.6
				pos.x += sin(_clock * 0.8 + ph) * 9.0 * delta
				pos.y += cos(_clock * 1.1 + ph * 1.3) * 7.0 * delta
			"ash":
				pos.y += (10.0 + 12.0 * sp) * delta
				pos.x += sin(_clock * 0.7 + ph) * 12.0 * delta
			_:
				pos.y += (6.0 + 8.0 * sp) * delta
				pos.x += sin(_clock * 0.5 + ph) * 5.0 * delta
		# recycle inside the box so density never drifts as the camera travels
		if pos.x < cam.x - half.x:
			pos.x += BOX.x
		elif pos.x > cam.x + half.x:
			pos.x -= BOX.x
		if pos.y < cam.y - half.y:
			pos.y += BOX.y
		elif pos.y > cam.y + half.y:
			pos.y -= BOX.y
		p[0] = pos
	# Air drifts slower than a frame: re-emit at ~24 fps instead of the display rate.
	# Large soft halos are pure fill-rate, so this is the single cheapest win here.
	_acc += delta
	if _acc >= 0.042:
		_acc = 0.0
		queue_redraw()

func _draw() -> void:
	var t := _clock
	for p in _parts:
		var pos: Vector2 = p[0]
		var ph: float = p[2]
		var r: float = p[3]
		match _kind:
			"sand":
				# short streaks, so motion reads at a glance
				var gust := 0.55 + 0.45 * sin(t * 0.9 + ph * 0.3)
				var dir := _wind.normalized() if _wind.length() > 0.0 else Vector2.RIGHT
				var ln := 9.0 + 20.0 * gust * r
				draw_line(pos, pos - dir * ln, Color(_tint, 0.36 + 0.24 * gust), 1.7)
			"ember":
				var flick := 0.55 + 0.45 * sin(t * 5.0 + ph * 3.0)
				draw_circle(pos, r * 3.4, Color(_tint, 0.07 + 0.09 * flick))
				draw_circle(pos, r * 2.0, Color(_tint, 0.14 + 0.16 * flick))
				draw_circle(pos, r * 0.9, Color(1.0, 0.88, 0.62, 0.55 + 0.42 * flick))
			"firefly":
				# long dark beat, then a bright pulse - that is what sells a firefly
				var blink := pow(maxf(0.0, sin(t * 1.7 + ph)), 2.0)
				draw_circle(pos, r * 4.0, Color(_tint, 0.05 + 0.12 * blink))
				draw_circle(pos, r * 1.7, Color(_tint, 0.10 + 0.45 * blink))
				draw_circle(pos, r * 0.7, Color(_tint.lightened(0.5), 0.15 + 0.65 * blink))
			"ash":
				var sway := 0.8 + 0.2 * sin(t * 0.7 + ph)
				draw_circle(pos, r * 1.35, Color(_tint, 0.20 * sway))
				draw_circle(pos, r * 0.75, Color(_tint.lightened(0.25), 0.34 * sway))
			_:
				var pulse := 0.55 + 0.45 * sin(t * 0.8 + ph)
				draw_circle(pos, r * 1.8, Color(_tint, 0.07 * pulse))
				draw_circle(pos, r, Color(_tint, 0.34 * pulse))
