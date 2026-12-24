extends Node
const Boot := preload("res://scripts/Boot.gd")
## Forty outlandish achievements - a core system, not a menu. Autoload singleton.
## Unlocking grants Achievement Points, which feed meta-progression.
##
## Two ways an achievement fires:
##   * `unlock(id)` for one-shots the game calls directly (first kill, first death).
##   * `note(key, n)` for counters. Every call bumps `GameState.stats[key]`, then
##     every achievement whose `cond` is now satisfied unlocks itself. The game
##     only has to report what happened - the bookkeeping lives here, and a save
##     that predates an achievement still earns it on the next event.

signal achievement_unlocked(id: String, ach_name: String, ap: int)

const CAT_NAMES := {
	"combat": "BLOOD",
	"greed": "GOLD",
	"death": "BAD ENDS",
	"depth": "DEPTH",
	"weird": "ODDITIES",
	"mastery": "MASTERY",
}

## `cond` = { stat_key: threshold }: every listed stat must reach its number.
## No `cond` means the game unlocks it explicitly.
const DEFS := {
	"first_steps": {"name": "Welcome to the Meat Grinder", "desc": "Clear Floor 1.", "ap": 10, "cat": "depth"},
	"boss_hunter": {"name": "Gatekeeper Down", "desc": "Defeat your first floor boss.", "ap": 15, "cat": "combat"},
	"you_have_died": {"name": "You Have Died", "desc": "Die for the first time. It will not be the last.", "ap": 5, "cat": "death"},
	"death2": {"name": "You Have Died II: This Time It's Personal", "desc": "Die 10 times.", "ap": 15, "cat": "death", "cond": {"deaths": 10}},
	"death50": {"name": "The Dungeon Knows Your Name", "desc": "Die 50 times.", "ap": 30, "cat": "death", "cond": {"deaths": 50}},
	## Work that is not murder: hauling, foraging, and leaving with clean hands.
	"courier": {"name": "Special Delivery", "desc": "Haul 5 sealed parcels to a stair pad.", "ap": 15, "cat": "weird", "cond": {"parcels": 5}},
	"ragpicker": {"name": "Ragpicker", "desc": "Forage 50 relic caches out of the halls.", "ap": 20, "cat": "greed", "cond": {"caches": 50}},
	"no_blood": {"name": "No Blood, No Problem", "desc": "Extract from a dive without landing a single kill.", "ap": 25, "cat": "weird", "cond": {"clean_runs": 1}},
	"fast_one": {"name": "Speed Isn't Everything (It Is)", "desc": "Clear a floor with the clock above 50%.", "ap": 20, "cat": "depth"},
	"pacifist": {"name": "Talk Is Cheap", "desc": "Clear a floor without landing a hit.", "ap": 25, "cat": "weird"},
	"two_for_one": {"name": "Two For One", "desc": "Kill two floor keepers in a single run.", "ap": 30, "cat": "combat"},
	"first_blood": {"name": "Everything Bleeds", "desc": "Land your first kill.", "ap": 5, "cat": "combat", "cond": {"kills": 1}},
	"heavy_purse": {"name": "Heavy Purse", "desc": "Extract with 300+ gold in one run.", "ap": 20, "cat": "greed", "cond": {"best_purse": 300}},
	"floor_10": {"name": "Topside Is A Lie", "desc": "Reach Floor 10.", "ap": 100, "cat": "depth", "cond": {"depth": 10}},
	# --- counters: blood
	"kills_25": {"name": "Rent Collector", "desc": "Twenty-five kills, banked.", "ap": 10, "cat": "combat", "cond": {"kills": 25}},
	"kills_100": {"name": "Pest Control", "desc": "A hundred kills.", "ap": 20, "cat": "combat", "cond": {"kills": 100}},
	"kills_250": {"name": "Bad For Business", "desc": "Two hundred fifty kills.", "ap": 30, "cat": "combat", "cond": {"kills": 250}},
	"kills_500": {"name": "The Floor Is Yours", "desc": "Five hundred kills.", "ap": 50, "cat": "combat", "cond": {"kills": 500}},
	"elites_5": {"name": "Problem Child", "desc": "Kill five elites.", "ap": 15, "cat": "combat", "cond": {"elites": 5}},
	"elites_25": {"name": "Elite Problem Solver", "desc": "Kill twenty-five elites.", "ap": 30, "cat": "combat", "cond": {"elites": 25}},
	"bosses_3": {"name": "Serial Locksmith", "desc": "Kill three floor keepers.", "ap": 25, "cat": "combat", "cond": {"bosses": 3}},
	"bosses_10": {"name": "Keeper of Keepers", "desc": "Kill ten floor keepers.", "ap": 45, "cat": "combat", "cond": {"bosses": 10}},
	"spells_25": {"name": "Finger Wiggle", "desc": "Cast twenty-five class spells.", "ap": 10, "cat": "combat", "cond": {"spells": 25}},
	"spells_100": {"name": "Licensed Wizard", "desc": "Cast a hundred class spells.", "ap": 25, "cat": "combat", "cond": {"spells": 100}},
	"race_acts_10": {"name": "Second Nature", "desc": "Use a race active ten times.", "ap": 10, "cat": "combat", "cond": {"race_acts": 10}},
	"race_acts_50": {"name": "That Is Just What I Am", "desc": "Use a race active fifty times.", "ap": 25, "cat": "combat", "cond": {"race_acts": 50}},
	# --- counters: gold
	"gold_banked_100": {"name": "Pocket Change", "desc": "Extract with 100 gold in the bag.", "ap": 10, "cat": "greed", "cond": {"gold_banked": 100}},
	"gold_banked_1000": {"name": "Life Savings", "desc": "Bank a thousand gold, total.", "ap": 20, "cat": "greed", "cond": {"gold_banked": 1000}},
	"gold_banked_10000": {"name": "The House Always Wins", "desc": "Bank ten thousand gold, total.", "ap": 45, "cat": "greed", "cond": {"gold_banked": 10000}},
	"loot_50": {"name": "Pouch Goblin", "desc": "Scoop fifty loot drops.", "ap": 10, "cat": "greed", "cond": {"loot": 50}},
	"loot_250": {"name": "Nothing Left Behind", "desc": "Scoop two hundred fifty drops.", "ap": 25, "cat": "greed", "cond": {"loot": 250}},
	"spent_500": {"name": "A Fair Trade", "desc": "Spend five hundred gold in shops.", "ap": 15, "cat": "greed", "cond": {"credits_spent": 500}},
	"shops_10": {"name": "Window Shopper", "desc": "Open ten floor shops.", "ap": 10, "cat": "greed", "cond": {"shops": 10}},
	"extracts_3": {"name": "Out Alive", "desc": "Extract three times.", "ap": 15, "cat": "greed", "cond": {"extracts": 3}},
	"extracts_10": {"name": "A Professional", "desc": "Extract ten times.", "ap": 30, "cat": "greed", "cond": {"extracts": 10}},
	"gold_lost_500": {"name": "Carry Light", "desc": "Lose five hundred gold to death.", "ap": 15, "cat": "death", "cond": {"gold_lost": 500}},
	# --- counters: descent
	"depth_2": {"name": "Going Down", "desc": "Reach floor two.", "ap": 10, "cat": "depth", "cond": {"depth": 2}},
	"depth_4": {"name": "Not The Stairs", "desc": "Reach floor four.", "ap": 15, "cat": "depth", "cond": {"depth": 4}},
	"depth_6": {"name": "Deep End", "desc": "Reach floor six.", "ap": 20, "cat": "depth", "cond": {"depth": 6}},
	"depth_8": {"name": "Somebody Has To", "desc": "Reach floor eight.", "ap": 30, "cat": "depth", "cond": {"depth": 8}},
	"floors_20": {"name": "Stairmaster", "desc": "Clear twenty floors, total.", "ap": 15, "cat": "depth", "cond": {"floors": 20}},
	"floors_100": {"name": "It Is A Job", "desc": "Clear a hundred floors, total.", "ap": 40, "cat": "depth", "cond": {"floors": 100}},
	# --- counters: oddities + mastery
	"look_5": {"name": "Wardrobe Malfunction", "desc": "Change your look five times.", "ap": 10, "cat": "weird", "cond": {"look_changes": 5}},
	"look_25": {"name": "Fashion Is Armor", "desc": "Change your look twenty-five times.", "ap": 20, "cat": "weird", "cond": {"look_changes": 25}},
	"vault_1": {"name": "Home Improvement", "desc": "Buy your first vault rank.", "ap": 10, "cat": "mastery", "cond": {"vault_buys": 1}},
	"vault_10": {"name": "Interior Decorator", "desc": "Buy ten vault ranks.", "ap": 25, "cat": "mastery", "cond": {"vault_buys": 10}},
	"bounties_10": {"name": "Contractor", "desc": "Complete ten bounties.", "ap": 20, "cat": "mastery", "cond": {"bounties": 10}},
	"runs_10": {"name": "Back For More", "desc": "Start ten runs.", "ap": 15, "cat": "mastery", "cond": {"runs": 10}},
	"kennel_first": {"name": "Not Alone Down Here", "desc": "Adopt your first companion.", "ap": 10, "cat": "mastery", "cond": {"pets": 1}},
	"kennel_three": {"name": "A Strange Family", "desc": "Adopt three companions.", "ap": 20, "cat": "mastery", "cond": {"pets": 3}},
	"scrapyard_first": {"name": "Second Life", "desc": "Reforge a piece at the scrapyard.", "ap": 10, "cat": "mastery", "cond": {"reforges": 1}},
	"scrapyard_ten": {"name": "Furnace Tender", "desc": "Reforge ten pieces at the scrapyard.", "ap": 25, "cat": "mastery", "cond": {"reforges": 10}},
}

func _ready() -> void:
	if Boot.skipped("Achievements"): return
	pass

func all_ids() -> Array:
	var out: Array = DEFS.keys()
	out.sort()
	return out

func count() -> int:
	return GameState.achievements.size()

func total() -> int:
	return DEFS.size()

func is_unlocked(id: String) -> bool:
	return GameState.achievements.has(id)

func def_of(id: String) -> Dictionary:
	return DEFS.get(id, {})

## One-shot unlock, called by the game for events a counter cannot describe.
func unlock(id: String) -> bool:
	if not DEFS.has(id):
		push_warning("Unknown achievement: %s" % id)
		return false
	if is_unlocked(id):
		return false
	GameState.achievements.append(id)
	GameState.achievement_points += int(DEFS[id]["ap"])
	achievement_unlocked.emit(id, String(DEFS[id]["name"]), int(DEFS[id]["ap"]))
	return true

## Report something that happened. `n` is added to the stat, unless `absolute`
## is set, in which case it becomes the stat (used for "deepest floor reached").
## Every counter achievement is re-checked after the bump.
func note(key: String, n: int = 1, absolute: bool = false) -> void:
	if absolute:
		GameState.stats[key] = maxi(int(GameState.stats.get(key, 0)), n)
	else:
		GameState.stats[key] = int(GameState.stats.get(key, 0)) + n
	_scan()

func _scan() -> void:
	for id in DEFS:
		if is_unlocked(id):
			continue
		var d: Dictionary = DEFS[id]
		if not d.has("cond"):
			continue
		var met := true
		for k in d["cond"]:
			if int(GameState.stats.get(k, 0)) < int(d["cond"][k]):
				met = false
				break
		if met:
			unlock(id)

## 0.0 - 1.0 toward the threshold, for the achievement sheet's progress bars.
func progress(id: String) -> float:
	if is_unlocked(id):
		return 1.0
	if not DEFS.has(id):
		return 0.0
	var d: Dictionary = DEFS[id]
	if not d.has("cond"):
		return 0.0
	var worst := 1.0
	for k in d["cond"]:
		var need := float(d["cond"][k])
		if need <= 0.0:
			continue
		worst = minf(worst, float(GameState.stats.get(k, 0)) / need)
	return clampf(worst, 0.0, 1.0)

## "42/100" style line for the sheet; empty when nothing to count.
func progress_text(id: String) -> String:
	if not DEFS.has(id):
		return ""
	var d: Dictionary = DEFS[id]
	if not d.has("cond"):
		return ""
	var parts: Array = []
	for k in d["cond"]:
		parts.append("%d/%d" % [int(GameState.stats.get(k, 0)), int(d["cond"][k])])
	return "  ".join(parts)
