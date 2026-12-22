extends RefCounted
## Bounty board - the grind loop.
##
## Contracts are cheap to take, repeat forever, and pay XP + gold on turn-in.
## They are generated from depth so the reward curve follows the dungeon, and
## every kind maps to a hook the run already fires (kills, pouch pickups, boss
## deaths, extraction gold, floor reached). Nothing here mutates state: the
## board hands out plain dictionaries and the owner books the progress.

const KIND_KILL := "kill"
const KIND_LOOT := "loot"
const KIND_GOLD := "gold"
const KIND_ELITE := "elite"
const KIND_DEPTH := "depth"

const KINDS := [KIND_KILL, KIND_KILL, KIND_LOOT, KIND_GOLD, KIND_ELITE, KIND_DEPTH]

const TITLES := {
	KIND_KILL: ["CULL ORDER", "BODY COUNT", "PEST CONTROL", "MEAT GRINDER"],
	KIND_LOOT: ["SALVAGE RUN", "POUCH SWEEP", "SCRAP DETAIL"],
	KIND_GOLD: ["HEAVY PURSE", "FAT WALLET", "BANK ROLL"],
	KIND_ELITE: ["HEAD HUNT", "CONTRACT: BOSS", "TROPHY HUNT"],
	KIND_DEPTH: ["PRESS ON", "DEEPER", "NO TURNING BACK"],
}

## One contract of `kind` tuned for `depth` (1-based).
static func make(kind: String, depth: int, salt: int = 0) -> Dictionary:
	var d: int = maxi(1, depth)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%d:%d" % [kind, d, salt])
	var titles: Array = TITLES.get(kind, ["CONTRACT"])
	var title: String = String(titles[rng.randi() % titles.size()])
	var need := 1
	var desc := ""
	match kind:
		KIND_KILL:
			need = 8 + 2 * (d - 1) + rng.randi_range(0, 4)
			desc = "Kill %d denizens." % need
		KIND_LOOT:
			need = 5 + 2 * (d - 1) + rng.randi_range(0, 3)
			desc = "Sweep %d gold pouches off the floor." % need
		KIND_GOLD:
			need = 80 * d + rng.randi_range(0, 4) * 10 * d
			desc = "Bank at least %dg in one extraction." % need
		KIND_ELITE:
			need = 1 + int(d / 4)
			desc = "Kill %d floor boss%s." % [need, "" if need == 1 else "es"]
		KIND_DEPTH:
			need = d + 1
			desc = "Reach floor %d." % need
	var xp := 0
	var gold := 0
	match kind:
		KIND_KILL:
			xp = 3 * need + 2 * d
			gold = 10 * d
		KIND_LOOT:
			xp = 4 * need + 2 * d
			gold = 12 * d
		KIND_GOLD:
			xp = int(need * 0.6) + 5 * d
			gold = 8 * d
		KIND_ELITE:
			xp = 45 * d
			gold = 35 * d
		KIND_DEPTH:
			xp = 30 * d
			gold = 20 * d
	return {
		"id": "%s-%d-%d" % [kind, d, salt],
		"kind": kind,
		"title": title,
		"desc": desc,
		"need": need,
		"xp": xp,
		"gold": gold,
		"depth": d,
	}

## A fresh board. `salt` rerolls; depth at the ceiling cannot offer "go deeper".
static func board(depth: int, count: int, salt: int = 0) -> Array:
	var d: int = clampi(depth, 1, 10)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("board:%d:%d" % [d, salt])
	var out: Array = []
	var used: Array = []
	var guard := 0
	while out.size() < count and guard < 200:
		guard += 1
		var kind: String = String(KINDS[rng.randi() % KINDS.size()])
		if kind == KIND_DEPTH and d >= 10:
			kind = KIND_KILL
		var q := make(kind, d, salt * 31 + out.size())
		if used.has(q["id"]):
			continue
		used.append(q["id"])
		out.append(q)
	return out

static func label(q: Dictionary) -> String:
	return String(q.get("title", "CONTRACT"))
