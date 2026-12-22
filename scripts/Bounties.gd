class_name Bounties
## per-floor contract board: three offers, same board every time you load a floor.
## the depth curve lives in pay_mult() so targets and payouts can never drift apart.

const KINDS := ["kill_count", "haul_gold", "no_damage", "claim_house", "find_exit"]

const TITLES := {
	"kill_count": "Clear the halls",
	"haul_gold": "Carry it out",
	"no_damage": "Untouched",
	"claim_house": "Take the door",
	"find_exit": "Back way",
}

const BASE_GOLD := {
	"kill_count": 24,
	"haul_gold": 30,
	"no_damage": 45,
	"claim_house": 60,
	"find_exit": 26,
}

const BASE_XP := {
	"kill_count": 30,
	"haul_gold": 25,
	"no_damage": 45,
	"claim_house": 40,
	"find_exit": 22,
}

## floor 1 pays x1.0, floor 10 pays x4.6. every reward multiplies through here.
static func pay_mult(floor_num: int) -> float:
	return 1.0 + 0.4 * float(maxi(floor_num, 1) - 1)

## floor 1 targets stay tiny so a new delver can actually close one; floor 10 hurts.
static func target_for(kind: String, floor_num: int) -> int:
	var f: int = maxi(floor_num, 1)
	match kind:
		"kill_count":
			return 3 + f          # 4 on floor 1, 13 on floor 10
		"haul_gold":
			return 40 + 25 * f    # 65 on floor 1, 290 on floor 10
		_:
			return 1

static func desc_for(kind: String, target: int) -> String:
	match kind:
		"kill_count":
			return "Put down %d things on this floor." % target
		"haul_gold":
			return "Carry %dg of run gold at once." % target
		"no_damage":
			return "Reach the stairs without taking a single hit."
		"claim_house":
			return "Claim the safehouse on this floor."
		"find_exit":
			return "Leave through the side route."
		_:
			return ""

static func contract(kind: String, floor_num: int) -> Dictionary:
	var f: int = maxi(floor_num, 1)
	var t: int = target_for(kind, f)
	var m: float = pay_mult(f)
	return {
		"id": "%s.%d" % [kind, f],
		"kind": kind,
		"title": TITLES.get(kind, kind),
		"target": t,
		"reward_gold": int(round(float(BASE_GOLD.get(kind, 10)) * m)),
		"reward_xp": int(round(float(BASE_XP.get(kind, 10)) * m)),
		"floor": f,
		"desc": desc_for(kind, t),
	}

## three distinct kinds, chosen by hand-shuffling the pool on a seeded rng so the
## order never depends on anything but (seed, floor).
static func board(seed: int, floor_num: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + maxi(floor_num, 1) * 104729
	var pool: Array = KINDS.duplicate()
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	var out: Array = []
	for i in 3:
		out.append(contract(pool[i], floor_num))
	return out


## live progress for one floor's board. cheap enough to rebuild on every load.
class Board extends RefCounted:
	var floor_num: int = 1
	var contracts: Array = []
	var progress: Dictionary = {}
	var done: Dictionary = {}
	var broken: Dictionary = {}
	var claimed: Dictionary = {}

	## takes the finished offer list, never builds one: an inner class cannot see
	## its own outer statics, so board() stays a caller-side concern.
	func _init(p_floor: int, offers: Array = []) -> void:
		floor_num = maxi(p_floor, 1)
		contracts = offers.duplicate(true)
		for c in contracts:
			progress[c.id] = 0

	func find(id: String) -> Dictionary:
		for c in contracts:
			if c.id == id:
				return c
		return {}

	func is_done(id: String) -> bool:
		return done.has(id)

	func is_broken(id: String) -> bool:
		return broken.has(id)

	## returns the contracts that just closed. "damage" spoils a no_damage run
	## instead of deleting it, so the board can show you what you lost.
	func note(kind: String, amount: int = 1) -> Array:
		var finished: Array = []
		for c in contracts:
			var id: String = c.id
			if done.has(id) or broken.has(id) or claimed.has(id):
				continue
			if kind == "damage":
				if c.kind == "no_damage":
					broken[id] = true
				continue
			var counts: bool = (c.kind == "no_damage" and kind == "floor_clear") or c.kind == kind
			if not counts:
				continue
			if c.kind == "haul_gold":
				# a haul is a high-water mark, not a running total you lose on spending
				progress[id] = maxi(int(progress.get(id, 0)), amount)
			else:
				progress[id] = int(progress.get(id, 0)) + amount
			if int(progress[id]) >= int(c.target):
				done[id] = true
				finished.append(c)
		return finished

	## pays once. anything not finished, broken, unknown or already paid returns {}.
	func claim(id: String) -> Dictionary:
		var c := find(id)
		if c.is_empty() or not done.has(id) or claimed.has(id) or broken.has(id):
			return {}
		claimed[id] = true
		return {"gold": int(c.reward_gold), "xp": int(c.reward_xp)}

	func to_dict() -> Dictionary:
		return {
			"floor": floor_num,
			"contracts": contracts.duplicate(true),
			"progress": progress.duplicate(),
			"done": done.keys(),
			"broken": broken.keys(),
			"claimed": claimed.keys(),
		}

	## rebuild from to_dict(); contract list comes back with it so a save never
	## re-rolls a board you already looked at.
	func adopt(d: Dictionary) -> void:
		floor_num = int(d.get("floor", 1))
		contracts = (d.get("contracts", []) as Array).duplicate(true)
		progress = (d.get("progress", {}) as Dictionary).duplicate()
		done.clear()
		for id in (d.get("done", []) as Array):
			done[str(id)] = true
		broken.clear()
		for id in (d.get("broken", []) as Array):
			broken[str(id)] = true
		claimed.clear()
		for id in (d.get("claimed", []) as Array):
			claimed[str(id)] = true
		for c in contracts:
			if not progress.has(c.id):
				progress[c.id] = 0
