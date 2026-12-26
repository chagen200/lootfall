extends RefCounted
## Hero action poses: the body warp and the weapon in the hand.
##
## The hero used to read as a doll that slid forward when it attacked. This layer
## gives every attack a windup, a strike and a recovery, and puts the family
## weapon (sword / gun / magic) in the hand on all four facings.
##
## build() fills the static scratch below; draw_weapon() reads it. Nothing here
## creates per-frame garbage: no Dictionary, Array or node is built while drawing.

const TEX_DIR := "res://assets/sprites/weapon/"
## The hand, as a fraction of the sheet cell measured from its top-left, per
## facing row (down, left, right, up).
const HAND := [Vector2(0.70, 0.62), Vector2(0.30, 0.62), Vector2(0.70, 0.62), Vector2(0.70, 0.58)]
## Attack clock shared by every family: windup, then strike, then recovery.
const WIND_END := 0.30
const STRIKE_END := 0.62
## Frozen QA pose for cards: {"state": "attack", "prog": 0.5, "family": "sword"}.
static var qa: Dictionary = {}

static var _spec: Dictionary = {}
static var _spec_loaded: bool = false

static var _family: String = ""
static var _rot: float = 0.0
static var _sx: float = 1.0
static var _sy: float = 1.0
static var _alpha: float = 1.0
static var _flash: float = 0.0
static var _hand: Vector2 = Vector2.ZERO
static var _ang: float = 0.0
static var _trail: int = 0
static var _trail_dir: float = 1.0
static var _glow: float = 0.0


static func _ease_out(t: float) -> float:
	return 1.0 - (1.0 - t) * (1.0 - t)


static func _sgn(v: float) -> float:
	return -1.0 if v < 0.0 else 1.0


## Fill the scratch for this frame. Returns true when the weapon must be drawn
## behind the body (the hero is facing away from the camera).
static func build(state: String, prog: float, facing: Vector2, family: String, phase: float, hit_dir: Vector2, cell: float, foot: float, row: int) -> bool:
	if not qa.is_empty():
		state = String(qa.get("state", state))
		prog = float(qa.get("prog", prog))
		family = String(qa.get("family", family))
		hit_dir = Vector2.RIGHT
	_family = family if _spec_has(family) else ""
	var mir: float = -1.0 if row == 1 else 1.0
	var lead: float = _sgn(facing.x)
	var sideways: bool = absf(facing.x) >= absf(facing.y)
	_rot = 0.0
	_sx = 1.0
	_sy = 1.0
	_alpha = 1.0
	_flash = 0.0
	_trail = 0
	_trail_dir = mir
	_glow = 0.0
	# the hand rides the walk cycle: a small rise and fall so the weapon is carried
	var bob: float = sin(phase * TAU * 0.25) * 0.8
	_hand = Vector2((HAND[row].x - 0.5) * cell, (HAND[row].y - foot) * cell + bob)
	# rest angle: the tip leans a little toward the way the hero faces
	var rest: float = 0.45 * mir
	var aim: float = atan2(facing.x, -facing.y)
	var ho := Vector2.ZERO
	var lean: float = 0.0
	var power: float = 0.0
	match state:
		"attack", "cast":
			var thrust: bool = family == "magic" or state == "cast"
			var lo: float = -1.85 * mir
			var hi: float = 2.25 * mir
			if family == "gun":
				rest = 0.55 * mir
				lo = aim
				hi = aim
			elif thrust:
				lo = 0.0
				hi = aim * 0.6
			_ang = rest
			var w: float = 0.0
			var k: float = 0.0
			if prog < WIND_END:
				w = _ease_out(prog / WIND_END)
				_ang = lerpf(rest, lo, w)
				if family == "sword":
					lean = -0.07 * lead * w
					ho = facing * (-2.0 * w) + Vector2(0.0, 2.0 * w)
				elif family == "gun":
					ho = Vector2(0.0, -1.5 * w)
				else:
					ho = Vector2(0.0, 6.0 * w)
					_glow = w
			elif prog < STRIKE_END:
				var u: float = (prog - WIND_END) / (STRIKE_END - WIND_END)
				k = pow(u, 0.55)
				w = 1.0 - k
				_ang = lerpf(lo, hi, k)
				power = sin(u * PI * 0.5)
				if family == "sword":
					_trail = 4
					lean = 0.13 * lead * power
					ho = facing * (4.0 * k) + Vector2(0.0, -3.0 * w)
				elif family == "gun":
					var kick: float = (1.0 - u) * (1.0 - u)
					_ang = aim - 0.12 * kick * mir
					ho = facing * (-3.5 * kick) + Vector2(0.0, -1.0)
					lean = -0.09 * lead * kick
				else:
					lean = 0.10 * lead * power
					ho = facing * (3.5 * sin(u * PI)) + Vector2(0.0, 6.0 * w)
					_glow = 1.0 - u
			else:
				var u: float = (prog - STRIKE_END) / (1.0 - STRIKE_END)
				var e: float = _ease_out(u)
				_ang = lerpf(hi, rest, e)
				power = (1.0 - e) * 0.6
				if family == "magic" or thrust:
					ho = Vector2(0.0, 6.0 * (1.0 - e))
			var stretch: float = 1.0 + 0.07 * power
			var squash: float = 1.0 - 0.05 * power
			if sideways:
				_sx = stretch
				_sy = squash
			else:
				_sx = squash
				_sy = stretch
			_rot = lean
			_hand += ho
		"dash":
			var d: float = sin(prog * PI)
			_rot = 0.20 * lead * d
			if sideways:
				_sx = 1.0 + 0.06 * d
			else:
				_sy = 1.0 + 0.06 * d
			_ang = rest
		"hit":
			var hk: float = sin(prog * PI)
			_rot = 0.26 * hk * _sgn(hit_dir.x)
			_flash = 0.55 * hk
			_hand += hit_dir * (2.0 * hk)
			_ang = rest + 0.35 * hk * _sgn(hit_dir.x)
		"death":
			var fall: float = _ease_out(clampf(prog / 0.6, 0.0, 1.0))
			_rot = -1.5 * fall * lead
			_alpha = 1.0 - 0.45 * clampf((prog - 0.6) / 0.4, 0.0, 1.0)
			_flash = 0.4 * (1.0 - fall)
			_ang = rest
		_:
			_ang = rest
	return row == 3


## Body warp for the sheet: rotation and scale pivot on the feet, at `at`.
static func body_rot() -> float:
	return _rot


static func body_scale_x() -> float:
	return _sx


static func body_scale_y() -> float:
	return _sy


static func body_alpha() -> float:
	return _alpha


static func body_flash() -> float:
	return _flash


## Draw the held weapon in the hand. Call again after the body when build()
## returned false (the hero faces the camera or a side).
static func draw_weapon(ci: CanvasItem, at: Vector2, s: float) -> void:
	if _family == "":
		return
	var sp: Dictionary = _spec_get(_family)
	var tex: Texture2D = sp.tex
	var ws: float = s * float(sp.get("scale", 1.0))
	var body := Transform2D(_rot, Vector2.ZERO).scaled(Vector2(_sx, _sy))
	var hand: Vector2 = at + body.basis_xform(_hand * s)
	var ang: float = _rot + _ang
	var size: Vector2 = tex.get_size()
	var grip: Vector2 = sp.grip
	# swing trail: fading ghosts of the blade a beat behind the strike
	for i in _trail:
		var back: float = _trail_dir * (0.40 + 0.38 * i)
		ci.draw_set_transform(hand, ang - back, Vector2(ws, ws))
		ci.draw_texture_rect(tex, Rect2(-grip, size), false, Color(0.82, 0.93, 1.0, 0.24 - 0.045 * i))
	ci.draw_set_transform(hand, ang, Vector2(ws, ws))
	ci.draw_texture_rect(tex, Rect2(-grip, size), false, Color(1.0, 1.0, 1.0, _alpha))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _glow > 0.0:
		var tip: Vector2 = hand + Transform2D(ang, Vector2.ZERO).scaled(Vector2(ws, ws)).basis_xform(Vector2(sp.tip) - grip)
		ci.draw_circle(tip, 3.0 + 5.0 * _glow, Color(0.55, 0.90, 1.0, 0.22 + 0.30 * _glow))
		ci.draw_arc(tip, 6.0 + 9.0 * _glow, 0.0, TAU, 20, Color(0.70, 0.96, 1.0, 0.75 * _glow), 1.5)


static func _spec_has(family: String) -> bool:
	_load_spec()
	return _spec.has(family)


static func _spec_get(family: String) -> Dictionary:
	_load_spec()
	return _spec[family]


static func _load_spec() -> void:
	if _spec_loaded:
		return
	_spec_loaded = true
	var f := FileAccess.open(TEX_DIR + "weapon.json", FileAccess.READ)
	if f == null:
		push_warning("HeroPose: %sweapon.json missing, heroes fight bare-handed" % TEX_DIR)
		return
	var data: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if data is Dictionary:
		for family in data:
			var tex: Texture2D = load(TEX_DIR + String(family) + ".png")
			if tex == null:
				continue
			_spec[family] = {
				"tex": tex,
				"grip": Vector2(data[family].grip[0], data[family].grip[1]),
				"tip": Vector2(data[family].tip[0], data[family].tip[1]),
				"scale": float(data[family].get("scale", 1.0)),
			}


## Families that have art on disk, for the selftest.
static func families_with_art() -> Array:
	_load_spec()
	return _spec.keys()
