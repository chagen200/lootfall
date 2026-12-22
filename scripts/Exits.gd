extends RefCounted
## Floor exits: many ways down, fewer and meaner the deeper you go.
##
## Every floor has ONE main exit (the Gatekeeper's stair) plus bonus routes.
## Bonus routes are free on the earliest floors, then cost gold out of what you
## are carrying, then cost elite kills — and they spawn further out (and stay
## hidden until you get close) the deeper you are, so "just find the exit"
## stops being automatic around floor 6.
##
## Pure data + pure predicates: the Game owns gold/boss/elite state and asks.

const FLOOR_MAX := 10
const PRESTIGE_MAX := 18

## Bonus (non-main) exits per floor: plenty early, none on the bottom floor.
const BONUS := {1: 4, 2: 4, 3: 3, 4: 3, 5: 2, 6: 2, 7: 2, 8: 2, 9: 2, 10: 2}

## Bonus-exit lock per floor band.
static func bonus_rule(f: int) -> Dictionary:
	if f <= 2:
		return {"kind": "free"}
	if f <= 5:
		return {"kind": "toll", "gold": 15 * f}
	if f <= 8:
		return {"kind": "elite", "elites": 2}
	return {"kind": "toll", "gold": 120}

## The main exit needs the Gatekeeper dead on every floor; 9-10 add a lock.
static func main_rule(f: int) -> Dictionary:
	if f >= 10:
		return {"kind": "elite", "elites": 3}
	if f >= 9:
		return {"kind": "toll", "gold": 60}
	return {"kind": "free"}

static func count(f: int) -> int:
	return 1 + int(BONUS.get(f, 0))

## How many floors exist right now: 10 normally, 18 once prestige is open.
static func cap(prestige_unlocked: bool) -> int:
	return PRESTIGE_MAX if prestige_unlocked else FLOOR_MAX

## Distance at which an exit becomes visible on the radar.
static func reveal_at(f: int) -> float:
	if f <= 4:
		return 99999.0   # early floors: all routes are on the map from the drop
	if f <= 6:
		return 460.0
	return 300.0

## Deterministic layout for a floor: same seed + floor = same exits.
## `scale` shrinks the whole layout toward the drop point so routes stay inside
## a tighter deep-floor arena (FloorManager.arena_extent / 1100). The default
## keeps every historical layout byte-identical.
static func plan(f: int, floor_seed: int, scale := 1.0) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(floor_seed) * 7919 + f * 104729 + 13
	var total := count(f)
	# deeper = further out, so you have to actually hunt
	var t := clampf(float(f - 1) / 9.0, 0.0, 1.0)
	var r_min := lerpf(340.0, 700.0, t)
	var r_max := lerpf(640.0, 1010.0, t)
	var base_ang := rng.randf_range(0.0, TAU)
	var reveal := reveal_at(f)
	var out: Array = []
	for i in range(total):
		var is_main: bool = i == 0
		var ang := base_ang + TAU * float(i) / float(total) + rng.randf_range(-0.26, 0.26)
		var rad := (r_min + 30.0) if is_main else rng.randf_range(r_min, r_max)
		var rule: Dictionary = main_rule(f) if is_main else bonus_rule(f)
		out.append({
			"id": i,
			"main": is_main,
			"pos": Vector2(cos(ang), sin(ang)) * rad * scale,
			"kind": String(rule.get("kind", "free")),
			"gold": int(rule.get("gold", 0)),
			"elites": int(rule.get("elites", 0)),
			"need_boss": is_main,
			"reveal": reveal,
			"found": f <= 4,
		})
	return out

## Human-readable requirement, for the HUD line and the proximity prompt.
static func label(e: Dictionary) -> String:
	var parts: Array = []
	if bool(e.get("need_boss", false)):
		parts.append("Gatekeeper down")
	var g := int(e.get("gold", 0))
	if g > 0:
		parts.append("%dg toll" % g)
	var n := int(e.get("elites", 0))
	if n > 0:
		parts.append("%d elite%s broken" % [n, "" if n == 1 else "s"])
	if parts.is_empty():
		return "open"
	return ", ".join(parts)
