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

## Distance at which an exit becomes visible on the radar. The floor is big and
## the dark is bigger: without a lantern, a keen sense or the Grave Lantern you
## have to walk the whole deck to find a way down. (Chase, 2026-12-23.)
static func reveal_at(f: int) -> float:
	if f <= 2:
		return 300.0
	if f <= 5:
		return 220.0
	if f <= 8:
		return 170.0
	return 130.0

## How much further a crawler can spot a way down. Base eyes are nearly blind on
## a floor this size; the things that actually find the stairs are the house
## Lantern fitting, the Grave Lantern trinket, and a race that can smell them.
static func reveal_scale(has_lantern: bool, has_graves_lantern: bool, sense: float) -> float:
	var m := clampf(sense, 1.0, 2.5)
	if has_graves_lantern:
		m *= 2.5
	if has_lantern:
		m *= 3.5
	return m

## Deterministic layout for a floor: same seed + floor = same exits.
## `scale` shrinks the whole layout toward the drop point so routes stay inside
## a tighter deep-floor arena (FloorManager.arena_extent / 1100). The default
## keeps every historical layout byte-identical.
static func plan(f: int, floor_seed: int, scale := 1.0) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(floor_seed) * 7919 + f * 104729 + 13
	var total := count(f)
	# The outer half of the deck (Chase, 2026-12-25: "exits should not be so close to find").
	# In layout units (scaled by extent / 1100): the main stair is never nearer than
	# ~half the deck, bonuses ring the rim. Deeper = further out, so you have to hunt.
	var t := clampf(float(f - 1) / 9.0, 0.0, 1.0)
	var r_min := lerpf(520.0, 600.0, t)
	var r_max := lerpf(920.0, 1000.0, t)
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
			"found": false,
		})
	return out

## Distance of the main stair from the drop on a deck of `extent` half-width.
static func main_min_distance(f: int, extent: float) -> float:
	var p := plan(f, 12345, extent / 1100.0)
	for e in p:
		if bool(e.get("main", false)):
			return (e["pos"] as Vector2).length()
	return 0.0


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
