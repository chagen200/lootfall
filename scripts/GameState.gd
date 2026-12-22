extends Node
## Meta-progression + persistent save. Autoload singleton.

const SAVE_PATH := "user://save.json"

var credits: int = 0
var achievement_points: int = 0
var unlocked_races: Array = ["Human"]
var unlocked_classes: Array = ["Wretch"]
var power_budget: float = 1.0
var best_floor: int = 0
var floors_cleared: int = 0
var owned: Array = []          # item ids bought at least once
var equipped: Dictionary = {}  # slot -> item id

const Items := preload("res://scripts/Items.gd")

func owns(id: String) -> bool:
	return owned.has(id)

## Equip an item you already own (the shop charges the purse itself).
func equip_item(id: String) -> bool:
	var it := Items.get_item(id)
	if it.is_empty():
		return false
	if not owns(id):
		owned.append(id)
	equipped[String(it["slot"])] = id
	save_game()
	return true

## Equip without charging (the caller already took the gold out of a purse).
func grant_and_equip(id: String) -> bool:
	var it := Items.get_item(id)
	if it.is_empty():
		return false
	if not owns(id):
		owned.append(id)
	equipped[String(it["slot"])] = id
	return true

## Extraction commit: whatever gear the run is carrying becomes permanent.
func commit_run(gear_map: Dictionary, ids: Array) -> void:
	for raw in ids:
		var id := String(raw)
		if Items.get_item(id).is_empty():
			continue
		if not owned.has(id):
			owned.append(id)
	for slot in gear_map.keys():
		var gid := String(gear_map[slot])
		if Items.get_item(gid).is_empty():
			continue
		equipped[String(slot)] = gid
	save_game()

## Buys (if needed) and equips, paying from banked credits. Returns cost, or -1.
func buy_and_equip(id: String, floor_no: int) -> int:
	var it := Items.get_item(id)
	if it.is_empty():
		return -1
	var cost := 0
	if not owns(id):
		cost = Items.price_at(id, floor_no)
		if credits < cost:
			return -1
		credits -= cost
	equip_item(id)
	return cost

func gear() -> Dictionary:
	return Items.gear_from(equipped)

func save_game() -> void:
	var d := {
		"credits": credits,
		"achievement_points": achievement_points,
		"unlocked_races": unlocked_races,
		"unlocked_classes": unlocked_classes,
		"power_budget": power_budget,
		"best_floor": best_floor,
		"floors_cleared": floors_cleared,
		"owned": owned,
		"equipped": equipped,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "\t"))
	f.close()

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(d) != TYPE_DICTIONARY:
		return false
	credits = int(d.get("credits", 0))
	achievement_points = int(d.get("achievement_points", 0))
	unlocked_races = d.get("unlocked_races", ["Human"])
	unlocked_classes = d.get("unlocked_classes", ["Wretch"])
	power_budget = float(d.get("power_budget", 1.0))
	best_floor = int(d.get("best_floor", 0))
	floors_cleared = int(d.get("floors_cleared", 0))
	owned = d.get("owned", [])
	equipped = d.get("equipped", {})
	return true

func reset() -> void:
	credits = 0
	achievement_points = 0
	unlocked_races = ["Human"]
	unlocked_classes = ["Wretch"]
	power_budget = 1.0
	best_floor = 0
	floors_cleared = 0
	owned = []
	equipped = {}
