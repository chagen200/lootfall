extends RefCounted
## The Vault - permanent upgrades bought with banked credits in the lobby.
## Pure data + pure math. Ranks live in GameState.vault so they survive death;
## the stat keys here are read by Player._apply_ranks(), so vault power rides
## the exact same axis as race/class ranks and gear.

const LIST := [
	{"id": "vitality", "name": "Vitality", "desc": "+8 max HP per rank",
		"max": 8, "cost": 120, "step": 90, "key": "hp", "per": 8.0},
	{"id": "edge", "name": "Edge", "desc": "+5% weapon damage per rank",
		"max": 8, "cost": 150, "step": 110, "key": "dmg", "per": 0.05},
	{"id": "greed", "name": "Greed", "desc": "+8% gold found per rank",
		"max": 6, "cost": 110, "step": 100, "key": "gold", "per": 0.08},
	{"id": "hide", "name": "Hide", "desc": "-1 damage taken per rank",
		"max": 6, "cost": 130, "step": 100, "key": "armor", "per": 1.0},
	{"id": "tempo", "name": "Tempo", "desc": "+4% move speed per rank",
		"max": 5, "cost": 140, "step": 120, "key": "speed", "per": 0.04},
	{"id": "headstart", "name": "Headstart", "desc": "+25 starting gold per rank",
		"max": 6, "cost": 100, "step": 90, "key": "startgold", "per": 25.0},
]

static func count() -> int:
	return LIST.size()

static func find(id: String) -> Dictionary:
	for e in LIST:
		if String(e["id"]) == id:
			return e
	return {}

static func max_of(id: String) -> int:
	var e := find(id)
	return int(e.get("max", 0))

## Cost of the NEXT rank (rank = ranks already owned).
static func cost_for(id: String, rank: int) -> int:
	var e := find(id)
	if e.is_empty():
		return -1
	if rank >= int(e["max"]):
		return -1
	return int(e["cost"]) + int(e["step"]) * rank

static func bonus_for(id: String, rank: int) -> float:
	var e := find(id)
	if e.is_empty():
		return 0.0
	return float(e["per"]) * float(maxi(0, rank))

## Sum every owned rank's contribution for one stat key.
static func stat_total(ranks: Dictionary, key: String) -> float:
	var total := 0.0
	for e in LIST:
		if String(e["key"]) != key:
			continue
		var id := String(e["id"])
		total += bonus_for(id, int(ranks.get(id, 0)))
	return total

## "3/8" style rank tag for UI.
static func rank_tag(id: String, rank: int) -> String:
	return "%d/%d" % [clampi(rank, 0, max_of(id)), max_of(id)]
