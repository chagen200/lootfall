extends Node

const Looks := preload("res://scripts/Looks.gd")
## Meta-progression + persistent save. Autoload singleton.

const Vault := preload("res://scripts/Vault.gd")
const SAVE_PATH := "user://save.json"
const ID_PATH := "user://player_id.json"   # this install's permanent id, never reset by a wipe
var saved_at := 0.0                  # stamp of the copy now in play
var _id := ""

var credits: int = 0
var achievement_points: int = 0
var achievements: Array = []   # unlocked ids, see Achievements.gd
var stats: Dictionary = {}     # lifetime counters (kills, gold_banked, depth...)
var unlocked_races: Array = ["Human"]
var unlocked_classes: Array = ["Wretch"]
var power_budget: float = 1.0
var best_floor: int = 0
var prestige_unlocked: bool = false   # floor 10 beaten -> floors 11-18 open
var safehouse_owned: bool = false      # claimed a safehouse once -> permanent, every floor, every dive
var safehouse_addons: Dictionary = {}  # addon id -> true, permanent
var safehouse_depth: int = 0           # deepest floor a house was claimed on (shrine tally)
var floors_cleared: int = 0
var owned: Array = []          # item ids bought at least once
var xp_bank: int = 0           # persistent bounty XP (levels the meta track)
var bounties: Array = []        # accepted contracts
var bounty_prog: Dictionary = {}  # contract id -> progress
var bounties_done: int = 0
var equipped: Dictionary = {}  # slot -> item id
var vault: Dictionary = {}     # vault upgrade id -> permanent rank
## Draughts bought at the lobby Quartermaster, waiting for the next dive. They are
## spent the moment a run starts - the pack is loaded once, not lent.
var stash: Dictionary = {}     # consumable id -> count
## WHO WENT DOWN. Race and trade are the character, not the menu: once a body has
## taken its first step into the dark, the pick closes behind it. Only a NEW
## CHARACTER reopens it - the vault rank, the level and the contracts stay banked,
## because they were never the body's to begin with.
var char_race := ""
var char_cls := ""
var char_gender := "male"
var descents := 0              # dives started, survived or not - the lock's counter
var reforges := 0             # scrapyard re-rolls: monotonic, so a reload cannot replay a pull

var sound_off := false         # audio preference, survives death and save reloads but not a reset
## Player-facing feel options (O key). Lives in the save so the rig's preferences
## outlive the run. reset() deliberately leaves it alone - these belong to the
## player's machine, not to their progress.
var settings := {"shake": true, "numbers": true, "dressing": true, "tracker": true}

## The rig flipped a feel switch - live listeners (floor dressing, the air) rebuild.
signal settings_changed(key: String, value: bool)
## A named choice (not a bool) changed: "crew_size" or "touch_controls".
signal choice_changed(key: String, value)

## AI crewmates that drop with you offline: 0 by default - a crawler drops ALONE
## unless the player fills the team (0..3, so a team is 1..4).
var crew_size := 0
const CREW_MAX := 3
## On-screen pad: "auto" (touchscreen only), "on" (always), "off" (never).
var touch_controls := "auto"
const TOUCH_CHOICES := ["auto", "on", "off"]

func set_crew_size(n: int) -> void:
	crew_size = clampi(n, 0, CREW_MAX)
	save_game()
	choice_changed.emit("crew_size", crew_size)

func set_touch_controls(v: String) -> void:
	touch_controls = String(TOUCH_CHOICES[maxi(TOUCH_CHOICES.find(String(v).to_lower()), 0)])
	save_game()
	choice_changed.emit("touch_controls", touch_controls)

func setting(key: String) -> bool:
	return bool(settings.get(key, true))

func set_setting(key: String, v: bool) -> void:
	settings[key] = v
	save_game()
	settings_changed.emit(key, v)

## The verb list on the HUD. Off keeps the frame slim. A save that has never been
## asked keeps the list up through its first dive (descents counts dives started, so
## 2 = the second dive), so the keys are learned before they go quiet.
## --hints=off / --hints=on on a capture flips it for that run only; it is never saved.
static var qa_hints := -1


func hud_hints() -> bool:
	if qa_hints >= 0:
		return qa_hints == 1
	if settings.has("hud_hints"):
		return bool(settings["hud_hints"])
	return descents < 2
var first_run_done := false    # FIRST DIVE objectives shown once, then never again
var look: Dictionary = {}      # cosmetic slots (body/cloak/accent/glow) -> palette index

# --- THE LONG CRAWL: survivors + the forge ---
var veterans: Array = []       # {name, race, cls, gender, crawls} - NPC survivors who wait in the deep
var gear_levels: Dictionary = {}  # item id -> forge level (1..5), bought with banked credits at the house forge
var pets_owned: Array = []        # companion ids adopted at the kennel (the roster in Pets.gd)
var pet: String = ""              # the companion walking beside the hero (empty = alone)

const Pets := preload("res://scripts/Pets.gd")

const Items := preload("res://scripts/Items.gd")
const MAX_BOUNTIES := 3
const XP_PER_LEVEL := 120

# --- THE LONG CRAWL constants ---
const MAX_VETERANS := 24        # the crowd that waits in the deep: 8 delvers + 24 survivors = 32 bodies
const PRESTIGE_FLOOR := 11     # floors 11+ are the endgame gauntlet (floor 10 is the escape gate)
const VETERAN_GATE_FLOOR := 10  # extract at/under this floor and surviving fill NPCs join the roster
const GEAR_MAX_LEVEL := 5      # forge cap per item

## A body that has gone down keeps its shape. A brand-new crawler (nothing
## descended yet) is free to pick.
func identity_locked() -> bool:
	return descents > 0 and char_race != ""

func lock_identity(race_id: String, cls_id: String, g: String) -> void:
	if char_race == "":
		char_race = race_id
		char_cls = cls_id
		char_gender = g if g != "" else "male"
	# a body that has already gone down keeps its shape; only the dive count moves
	descents += 1
	save_game()

## The menu reopens, the meta does not: this is a new character, not a wipe.
func clear_identity() -> void:
	char_race = ""
	char_cls = ""
	char_gender = "male"
	descents = 0
	save_game()

func level() -> int:
	return 1 + int(xp_bank / XP_PER_LEVEL)

func xp_into_level() -> int:
	return xp_bank % XP_PER_LEVEL

## Meta level pays a flat body bonus; the run applies it when the player spawns.
func level_hp_bonus() -> int:
	return 6 * (level() - 1)

func has_bounty(id: String) -> bool:
	for q in bounties:
		if String(q.get("id", "")) == id:
			return true
	return false

func accept_bounty(q: Dictionary) -> bool:
	var id := String(q.get("id", ""))
	if id == "" or bounties.size() >= MAX_BOUNTIES or has_bounty(id):
		return false
	bounties.append(q.duplicate(true))
	if not bounty_prog.has(id):
		bounty_prog[id] = 0
	save_game()
	return true

func abandon_bounty(id: String) -> void:
	for i in range(bounties.size() - 1, -1, -1):
		if String(bounties[i].get("id", "")) == id:
			bounties.remove_at(i)
	bounty_prog.erase(id)
	save_game()

func bounty_progress(q: Dictionary) -> int:
	return int(bounty_prog.get(String(q.get("id", "")), 0))

## Book progress against every active contract of `kind`. `absolute` means the
## amount is a high-water mark (gold banked, deepest floor reached) rather than
## a counter. Returns the contracts this call finished, already paid out.
func book(kind: String, amount: int, absolute: bool = false) -> Array:
	var done: Array = []
	for i in range(bounties.size() - 1, -1, -1):
		var q: Dictionary = bounties[i]
		if String(q.get("kind", "")) != kind:
			continue
		var id := String(q.get("id", ""))
		var cur := int(bounty_prog.get(id, 0))
		var nv: int = maxi(cur, amount) if absolute else cur + amount
		bounty_prog[id] = nv
		if nv >= int(q.get("need", 1)):
			done.append(q.duplicate(true))
			bounties.remove_at(i)
			bounty_prog.erase(id)
			bounties_done += 1
			credits += int(q.get("gold", 0))
			xp_bank += int(q.get("xp", 0))
	if not done.is_empty():
		save_game()
	return done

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

# --- THE SCRAPYARD: smelt what you outgrew, gamble a slot back at your depth ---

## What the furnace pays for a slot's current piece (the pawn price). 0 if empty.
func smelt_value(slot: String) -> int:
	var id := String(equipped.get(slot, ""))
	if id == "":
		return 0
	return Items.pawn_value(id)

## Cash the slot's piece in for its smelt value. Returns the credits gained, or
## -1 if the slot is bare. Moves the reforge counter (one-way, like descents).
func smelt_slot(slot: String) -> int:
	var id := String(equipped.get(slot, ""))
	if id == "":
		return -1
	var gain := Items.pawn_value(id)
	equipped.erase(slot)
	credits += gain
	save_game()
	return gain

## Feed the furnace. Pays the depth-priced cost and rolls a fresh piece for the
## SAME slot out of the deepest floor you have reached. Returns
## {ok, id, spent, kept}, or {ok:false, reason:"empty"|"poor"[, cost]}. The piece
## that went in is never destroyed - it stays in `owned`; the fire only re-rolls
## the SLOT, so a bad pull still leaves your old piece safe in the collection.
func reforge_slot(slot: String) -> Dictionary:
	var kept := String(equipped.get(slot, ""))
	if kept == "":
		return {"ok": false, "reason": "empty"}
	var cost := Items.reforge_cost(best_floor)
	if credits < cost:
		return {"ok": false, "reason": "poor", "cost": cost}
	var new_id := Items.reforge(slot, best_floor, _reforge_seed(slot))
	if new_id == "":
		return {"ok": false, "reason": "empty"}
	credits -= cost
	if not owns(new_id):
		owned.append(new_id)
	equipped[slot] = new_id
	reforges += 1
	save_game()
	return {"ok": true, "id": new_id, "spent": cost, "kept": kept}

## A seed that moves forward every time: two rolls never repeat, and a reload
## cannot replay the same pull because the counter is part of the seed.
func _reforge_seed(slot: String) -> int:
	return int(hash(slot) + reforges * 7919 + best_floor * 131)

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

# --- COMPANIONS: the kennel ---

func owns_pet(id: String) -> bool:
	return id in pets_owned

## Adopts a companion (if needed), paying from banked credits. Returns the cost,
## 0 when already owned, or -1 when the purse is too thin. Adopting also walks it
## out with you - a new body is never left behind on the shelf.
func adopt_pet(id: String) -> int:
	if not Pets.exists(id):
		return -1
	if owns_pet(id):
		pet = id
		save_game()
		return 0
	var cost := Pets.cost_of(id)
	if credits < cost:
		return -1
	credits -= cost
	pets_owned.append(id)
	pet = id
	save_game()
	return cost

## Chooses which companion walks beside the hero ("" = walk alone).
func set_pet(id: String) -> void:
	if id != "" and not owns_pet(id):
		return
	pet = id
	save_game()

# --- THE LONG CRAWL: the veteran roster ---

func veteran_count() -> int:
	return veterans.size()

## A deep-floor survivor joins the roster. Up to 24 wait; when the roster is
## full, the least-traveled veteran makes way for a fresher one.
func add_veteran(nm: String, race_id: String, cls_id: String, gender: String) -> void:
	if nm == "":
		return
	for v in veterans:
		if String(v.get("name", "")) == nm:
			v["crawls"] = int(v.get("crawls", 0)) + 1
			save_game()
			return
	if veterans.size() >= MAX_VETERANS:
		var worst := 0
		for i in veterans.size():
			if int(veterans[i].get("crawls", 0)) < int(veterans[worst].get("crawls", 0)):
				worst = i
		veterans.remove_at(worst)
	veterans.append({"name": nm, "race": race_id, "cls": cls_id, "gender": gender, "crawls": 1})
	save_game()

## Round-robin pick for seating on a prestige floor. Empty when nobody waits.
func veteran_at(i: int) -> Dictionary:
	if veterans.is_empty():
		return {}
	return veterans[i % veterans.size()]

# --- THE LONG CRAWL: the house forge ---

func gear_level(id: String) -> int:
	return clampi(int(gear_levels.get(id, 1)), 1, GEAR_MAX_LEVEL)

## Cost of the NEXT level for an owned item. -1 when maxed or unknown.
func forge_cost(id: String) -> int:
	var it := Items.get_item(id)
	if it.is_empty() or not owns(id):
		return -1
	var lv := gear_level(id)
	if lv >= GEAR_MAX_LEVEL:
		return -1
	return int(it.get("price", 100)) * lv

## Spend banked credits to level an owned item. Returns cost paid, or -1.
func forge_upgrade(id: String) -> int:
	var cost := forge_cost(id)
	if cost < 0 or credits < cost:
		return -1
	credits -= cost
	gear_levels[id] = gear_level(id) + 1
	save_game()
	return cost

# --- Vault: permanent upgrades bought with banked credits ---
func vault_rank(id: String) -> int:
	return int(vault.get(id, 0))

func vault_bonus(key: String) -> float:
	return Vault.stat_total(vault, key)

func vault_cost(id: String) -> int:
	return Vault.cost_for(id, vault_rank(id))

func vault_maxed(id: String) -> bool:
	return vault_rank(id) >= Vault.max_of(id)

## Buy one rank. Returns the cost paid, or -1 when maxed/broke/unknown.
func vault_buy(id: String) -> int:
	if Vault.find(id).is_empty() or vault_maxed(id):
		return -1
	var cost := vault_cost(id)
	if cost < 0 or credits < cost:
		return -1
	credits -= cost
	vault[id] = vault_rank(id) + 1
	save_game()
	return cost

func gear() -> Dictionary:
	return Items.gear_from(equipped, gear_levels)

var hud_layout := "spread"       # HUD preset: spread / focus / cinema (Hud.gd owns the names)

## Which of the pre-made arrangements the HUD uses. Saved, so a crawler who moves
## their cards once keeps them where they put them.
func set_hud_layout(n: String) -> void:
	if n == hud_layout:
		return
	hud_layout = n
	save_game()

func save_game() -> void:
	var d := save_dict()
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "\t"))
	f.close()
	if Net.mode == "client":
		Net.push_save(d)       # server-bound: the host's disk holds the record too

## The whole record as one dict, stamped with who owns it and when.
func save_dict() -> Dictionary:
	saved_at = Time.get_unix_time_from_system()
	var d := {
		"pid": identity(),
		"saved_at": saved_at,
		"credits": credits,
		"achievement_points": achievement_points,
		"achievements": achievements,
		"stats": stats,
		"unlocked_races": unlocked_races,
		"unlocked_classes": unlocked_classes,
		"power_budget": power_budget,
		"best_floor": best_floor,
		"prestige_unlocked": prestige_unlocked,
		"safehouse_owned": safehouse_owned,
		"safehouse_addons": safehouse_addons,
		"safehouse_depth": safehouse_depth,
		"floors_cleared": floors_cleared,
		"owned": owned,
		"equipped": equipped,
		"xp_bank": xp_bank,
		"bounties": bounties,
		"bounty_prog": bounty_prog,
		"bounties_done": bounties_done,
		"vault": vault,
		"stash": stash,
		"char_race": char_race,
		"char_cls": char_cls,
		"char_gender": char_gender,
		"descents": descents,
		"reforges": reforges,
		"look": look,
		"sound_off": sound_off,
		"crew_size": crew_size,
		"touch_controls": touch_controls,
		"settings": settings,
		"first_run_done": first_run_done,
		"hud_layout": hud_layout,
		"veterans": veterans,
		"gear_levels": gear_levels,
		"pets_owned": pets_owned,
		"pet": pet,
	}
	return d

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(d) != TYPE_DICTIONARY:
		return false
	return apply_save(d)

## One reader for the local file and for the host's copy of it (server-bound saves).
func apply_save(d) -> bool:
	saved_at = float(d.get("saved_at", 0.0))
	credits = int(d.get("credits", 0))
	achievement_points = int(d.get("achievement_points", 0))
	achievements = d.get("achievements", [])
	stats = d.get("stats", {})
	unlocked_races = d.get("unlocked_races", ["Human"])
	unlocked_classes = d.get("unlocked_classes", ["Wretch"])
	power_budget = float(d.get("power_budget", 1.0))
	best_floor = int(d.get("best_floor", 0))
	prestige_unlocked = bool(d.get("prestige_unlocked", false))
	safehouse_owned = bool(d.get("safehouse_owned", false))
	safehouse_addons = d.get("safehouse_addons", {})
	safehouse_depth = int(d.get("safehouse_depth", 0))
	floors_cleared = int(d.get("floors_cleared", 0))
	owned = d.get("owned", [])
	equipped = d.get("equipped", {})
	xp_bank = int(d.get("xp_bank", 0))
	bounties = d.get("bounties", [])
	bounty_prog = d.get("bounty_prog", {})
	bounties_done = int(d.get("bounties_done", 0))
	sound_off = bool(d.get("sound_off", false))
	crew_size = clampi(int(d.get("crew_size", 0)), 0, CREW_MAX)
	touch_controls = String(TOUCH_CHOICES[maxi(TOUCH_CHOICES.find(String(d.get("touch_controls", "auto")).to_lower()), 0)])
	# Settings merge over defaults so an old save (no settings key) still boots
	# with every option on, and future keys land at their default instead of nil.
	var saved_settings = d.get("settings", {})
	settings = {"shake": true, "numbers": true, "dressing": true, "autoaim": true}
	if typeof(saved_settings) == TYPE_DICTIONARY:
		for k in saved_settings:
			settings[String(k)] = bool(saved_settings[k])
	first_run_done = bool(d.get("first_run_done", false))
	hud_layout = String(d.get("hud_layout", "spread"))
	vault = d.get("vault", {})
	stash = d.get("stash", {})
	char_race = String(d.get("char_race", ""))
	char_cls = String(d.get("char_cls", ""))
	char_gender = String(d.get("char_gender", "male"))
	descents = int(d.get("descents", 0))
	reforges = int(d.get("reforges", 0))
	# gated by achievements: a colour you have not earned cannot be worn
	look = Looks.sanitize(d.get("look", {}), achievements)
	veterans = d.get("veterans", [])
	gear_levels = d.get("gear_levels", {})
	pets_owned = Pets.sanitize(d.get("pets_owned", []))
	pet = String(d.get("pet", ""))
	if pet != "" and not owns_pet(pet):
		pet = ""
	return true

## This install's permanent id. Made once, kept across wipes and reinstalls of the save.
func identity() -> String:
	if _id == "":
		if FileAccess.file_exists(ID_PATH):
			var f := FileAccess.open(ID_PATH, FileAccess.READ)
			_id = f.get_as_text().strip_edges()
			f.close()
		if _id.length() < 16:
			_id = Crypto.new().generate_random_bytes(16).hex_encode()
			var f := FileAccess.open(ID_PATH, FileAccess.WRITE)
			f.store_string(_id)
			f.close()
	return _id

## The host answered with its copy of this crawler's save. The newer copy wins either
## way: "took" = the host's copy was applied here, "sent" = ours became the server's,
## "fresh" = the host held nothing, so this install's save starts the record.
func reconcile_save(d: Dictionary) -> String:
	var remote_at := float(d.get("saved_at", 0.0))
	if remote_at <= saved_at:
		var verdict := "fresh" if remote_at == 0.0 else "sent"
		save_game()
		return verdict
	apply_save(d)
	save_game()
	return "took"

func reset() -> void:
	vault = {}
	look = Looks.default()
	veterans = []
	gear_levels = {}
	pets_owned = []
	pet = ""
	credits = 0
	achievement_points = 0
	achievements = []
	stats = {}
	unlocked_races = ["Human"]
	unlocked_classes = ["Wretch"]
	power_budget = 1.0
	best_floor = 0
	prestige_unlocked = false
	safehouse_owned = false
	safehouse_addons = {}
	safehouse_depth = 0
	floors_cleared = 0
	owned = []
	equipped = {}
	xp_bank = 0
	bounties = []
	bounty_prog = {}
	bounties_done = 0
	char_race = ""
	char_cls = ""
	char_gender = "male"
	descents = 0
	reforges = 0
	stash = {}
	first_run_done = false
