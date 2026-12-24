extends Node
## THE KENNEL ROSTER - the bodies that can walk beside a crawler.
##
## A companion is not gear. It carries no stat card, it is never sold as power.
## It is one small, honest behaviour bolted to the hero: a wisp that bites, a
## hound that works the rubble, a moth that drifts wide. Adopted once at the
## Kennel, owned forever, swapped for free.
##
## Keep the roster short and legible. Every extra body is one more thing the
## surface has to teach, and the surface is already busy.

## role -> the one behaviour that role performs. Roles outside this list are
## refused by sanitize(), so a save can never hold a body this build cannot run.
const ROLES := ["wisp", "hound", "moth"]

const ROSTER := [
	{
		"id": "wisp", "name": "EMBER WISP", "role": "wisp", "cost": 120,
		"tint": [1.00, 0.60, 0.26],
		"blurb": "a stray spark that rides your shoulder",
		"job": "bites the nearest foe for a trickle of damage",
	},
	{
		"id": "hound", "name": "SCRAP HOUND", "role": "hound", "cost": 90,
		"tint": [0.62, 0.74, 0.88],
		"blurb": "nose down, tail up - it works the rubble ahead of you",
		"job": "drags loose loot into your reach",
	},
	{
		"id": "moth", "name": "ASH MOTH", "role": "moth", "cost": 150,
		"tint": [0.90, 0.88, 0.70],
		"blurb": "drawn to the shine of the dead - it drifts wide",
		"job": "sweeps loot from farther out, but does no harm",
	},
]

## How far a body will reach for loot, and how much light it throws on the hero.
## A wisp lights you; the hound and moth fetch. Neither is a stat: both are small
## conveniences that never touch damage, so a pet is never a pay-to-win lever.
const GATHER := {"hound": 300.0, "moth": 480.0}
const LIGHT := {"wisp": 0.25, "moth": 0.10}

static func all() -> Array:
	return ROSTER

static func find(id: String) -> Dictionary:
	for p in ROSTER:
		if String(p["id"]) == id:
			return p
	return {}

static func exists(id: String) -> bool:
	return not find(id).is_empty()

static func name_of(id: String) -> String:
	return String(find(id).get("name", "STRAY"))

static func role_of(id: String) -> String:
	return String(find(id).get("role", ""))

static func cost_of(id: String) -> int:
	return int(find(id).get("cost", 0))

static func blurb_of(id: String) -> String:
	return String(find(id).get("blurb", ""))

static func job_of(id: String) -> String:
	return String(find(id).get("job", ""))

static func tint_of(id: String) -> Color:
	var t: Array = find(id).get("tint", [0.8, 0.8, 0.9])
	return Color(float(t[0]), float(t[1]), float(t[2]))

static func gather_radius(id: String) -> float:
	return float(GATHER.get(role_of(id), 0.0))

static func light_of(id: String) -> float:
	return float(LIGHT.get(role_of(id), 0.0))

## Keep only the ids this build ships; drop unknowns and duplicates. A save that
## names a body we retired comes back clean instead of crashing the hub.
static func sanitize(arr) -> Array:
	var out: Array = []
	if not (arr is Array):
		return out
	for id in arr:
		var s := str(id)
		if not exists(s):
			continue
		if out.has(s):
			continue
		out.append(s)
	return out
