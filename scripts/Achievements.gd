extends Node
## Outlandish achievements — a core system, not a menu. Autoload singleton.
## Unlocking grants Achievement Points, which feed meta-progression.

signal achievement_unlocked(id: String, ach_name: String)

const DEFS := {
	"first_steps": {"name": "Welcome to the Meat Grinder", "desc": "Clear Floor 1.", "ap": 5},
	"you_have_died": {"name": "You Have Died", "desc": "Die for the first time. It will not be the last.", "ap": 5},
	"death2": {"name": "You Have Died II: This Time It's Personal", "desc": "Die 10 times.", "ap": 15},
	"fast_one": {"name": "Speed Isn't Everything (It Is)", "desc": "Clear a floor without the clock dropping below 50%.", "ap": 20},
	"pacifist": {"name": "Talk Is Cheap", "desc": "Complete a floor quest chain without attacking.", "ap": 25},
	"punch_up": {"name": "Punching Above Your Weight Class", "desc": "Kill a gatekeeper 3+ floors above you.", "ap": 30},
	"cat_person": {"name": "The Companion Approves", "desc": "Pet your companion 100 times.", "ap": 10},
	"hoarder": {"name": "I Can Stop Anytime", "desc": "Hold 40 unused items.", "ap": 10},
	"shopaholic": {"name": "Retail Therapy", "desc": "Spend 5,000 credits.", "ap": 15},
	"boss_hunter": {"name": "Gatekeeper Down", "desc": "Defeat your first floor boss.", "ap": 20},
	"backdoor": {"name": "There's Always Another Way", "desc": "Exit a floor via a special condition.", "ap": 25},
	"floor_10": {"name": "Topside Is A Lie", "desc": "Reach Floor 10.", "ap": 100},
}

var unlocked: Dictionary = {}
var log_order: Array = []

func unlock(id: String) -> bool:
	if not DEFS.has(id):
		push_warning("Unknown achievement: %s" % id)
		return false
	if unlocked.has(id):
		return false
	unlocked[id] = true
	log_order.append(id)
	GameState.achievement_points += int(DEFS[id]["ap"])
	achievement_unlocked.emit(id, String(DEFS[id]["name"]))
	return true

func is_unlocked(id: String) -> bool:
	return unlocked.has(id)

func count() -> int:
	return unlocked.size()
