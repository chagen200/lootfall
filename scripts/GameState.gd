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

func save_game() -> void:
	var d := {
		"credits": credits,
		"achievement_points": achievement_points,
		"unlocked_races": unlocked_races,
		"unlocked_classes": unlocked_classes,
		"power_budget": power_budget,
		"best_floor": best_floor,
		"floors_cleared": floors_cleared,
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
	return true

func reset() -> void:
	credits = 0
	achievement_points = 0
	unlocked_races = ["Human"]
	unlocked_classes = ["Wretch"]
	power_budget = 1.0
	best_floor = 0
	floors_cleared = 0
