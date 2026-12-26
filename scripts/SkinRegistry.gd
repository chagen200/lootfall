extends RefCounted
## Every body a hero can wear, keyed by race and class.
##
## The art ids are the same silhouette folders Looks.STYLES points at; here they
## are grouped into themed sets, so a vampire's kits read as vampire kits instead
## of one global list. The base body ("") is always free. A class special is the
## one body only that class wears - a Gunner's Quickdraw is not a Warden's.
##
## Data first, logic second. No autoload dependency; safe to preload anywhere.
## An entry is [art id, label, gate] where gate == "" means free from the start and
## anything else is an achievement id that hands the body over when earned.

const RACE_SKINS := {
	"vampire": [
		["ashen", "PALE BLOOD", ""],
		["spectral", "WRAITHFORM", "race_acts_50"],
		["ashenblack", "NIGHTBLOOD", "no_blood"],
		["gilded", "CRIMSON COURT", "bosses_10"],
		["revenant", "NOSFERATU", "floor_10"],
		["undead", "GRAVE THRALL", "kills_100"],
		["fallen", "FALLEN", "death50"],          # die fifty times: the dungeon keeps your wings
	],
	"catfolk": [
		["ranger", "NIGHTSTALKER", ""],
		["catfolk", "STALKER HIDE", "depth_8"],
		["ember", "HEARTHCAT", "kills_100"],
		["ashenblack", "NINE LIVES", "extracts_10"],
		["mimic", "SCAVENGER", "no_blood"],
		["ashen", "PALE PELT", "floor_10"],
	],
	"automaton": [
		["tinkerer", "RUIN FRAME", ""],
		["automaton", "IRON SENTINEL", "bosses_3"],
		["colossus", "ARCHON CORE", "bosses_10"],
		["gilded", "COPPER GUARD", "extracts_10"],
		["rimeglass", "CHRONO FRAME", "floor_10"],
		["bonewrought", "BONE-CHASSIS", "no_blood"],
		["nutcracker", "TOY SOLDIER", "depth_8"],       # a wind-up soldier for the eighth floor down
	],
	"fungal": [
		["ooze", "ROOTBLOOM", ""],
		["fungal", "SPORE KING", "extracts_10"],
		["bonewrought", "MYCOTIC", "kills_100"],
		["cultist", "BLIGHT ROSE", "no_blood"],
		["revenant", "DEATHCAP", "floor_10"],
		["spectral", "SPORE WRAITH", "race_acts_50"],
		["plague", "PLAGUE DOCTOR", "loot_250"],       # scoop 250 drops: nothing left behind
	],
	"goblin": [
		["mimic", "SCRAPPER", ""],
		["goblin", "WARCHIEF", "bosses_3"],
		["tinkerer", "TINKER", "extracts_10"],
		["cultist", "SABOTEUR", "kills_100"],
		["ooze", "SLUDGE", "no_blood"],
		["ashenblack", "NIGHT GOBLIN", "floor_10"],
		["jester", "JESTER", "shops_10"],              # the peddler's favourite customer
	],
	"human": [
		["duelist", "MILITIA", ""],
		["human", "MERCENARY", "extracts_10"],
		["ranger", "JUSTICAR", "bosses_3"],
		["warden", "ASCENDANT", "bosses_10"],
		["tinkerer", "FIELD ENGINEER", "kills_100"],
		["cultist", "ZEALOT", "floor_10"],
	],
	"incubus": [
		["vampire", "SEDUCER", ""],
		["incubus", "DUSKBORN", "spells_100"],
		["spectral", "NIGHTWING", "race_acts_50"],
		["ember", "ARCHFIEND", "bosses_10"],
		["revenant", "SHADE", "floor_10"],
		["gilded", "DEMON PRINCE", "no_blood"],
	],
	"undead": [
		["revenant", "REVENANT", ""],
		["undead", "SHAMBLER", "no_blood"],
		["bonewrought", "LICH", "spells_100"],
		["spectral", "DEATH KNIGHT", "bosses_3"],
		["ashenblack", "GHOUL", "floor_10"],
		["colossus", "ABOMINATION", "bosses_10"],
	],
	"mimic": [
		["ooze", "MIMIC CHEST", ""],
		["incubus", "DOPPELGANGER", "race_acts_50"],
		["rimeglass", "SHADESHAPE", "floor_10"],
		["colossus", "APEX FORM", "bosses_10"],
		["bonewrought", "MIMIC BONES", "kills_100"],
		["human", "SKINWALKER", "no_blood"],
	],
}

## class -> [art id, label, gate] for the signature body that class alone wears.
const CLASS_SKINS := {
	"wretch": ["ashenblack", "SCARRED START", "kills_100"],
	"warden": ["warden", "OATHBLADE", "bosses_3"],
	"gunner": ["duelist", "QUICKDRAW", "extracts_10"],
	"hexer": ["spectral", "GRIMOIRE BODY", "spells_100"],
	"ravager": ["colossus", "RIPWARDEN", "kills_100"],
	"mimic": ["mimic", "PERFECT COPY", "race_acts_50"],
	"peddler": ["tinkerer", "GILDED PEDDLER", "extracts_10"],
	"chanter": ["rimeglass", "LITANY", "spells_100"],
	"hexblade": ["revenant", "CURSED EDGE", "bosses_10"],
}

static func race_label(race: String) -> String:
	return race.to_upper() if race != "" else "HERO"

static func _race_rows(race: String) -> Array:
	return RACE_SKINS.get(race, []) as Array
static func _class_row(cls: String) -> Array:
	return CLASS_SKINS.get(cls, []) as Array
static func _open(gate: String, unlocked) -> bool:
	if gate == "" or unlocked == null:
		return true
	return (unlocked as Array).has(gate)
static func _entry(art: String, label: String, gate: String, unlocked) -> Dictionary:
	return {"art": art, "label": label, "gate": gate, "open": _open(gate, unlocked)}

## The full body list for this hero: base race body, race skins, then the class
## special (unless the class art already appears in the race set).
static func skins_for(race: String, cls: String, unlocked = null) -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	out.append(_entry("", race_label(race) + " BODY", "", unlocked))
	seen[""] = true
	for row in _race_rows(race):
		var art := String(row[0])
		if seen.has(art):
			continue
		seen[art] = true
		out.append(_entry(art, String(row[1]), String(row[2]), unlocked))
	var crow: Array = _class_row(cls)
	if not crow.is_empty():
		var cart := String(crow[0])
		if not seen.has(cart):
			out.append(_entry(cart, String(crow[1]), String(crow[2]), unlocked))
	return out

static func count_for(race: String, cls: String) -> int:
	return skins_for(race, cls, null).size()

static func open_count_for(race: String, cls: String, unlocked = null) -> int:
	var n := 0
	for e in skins_for(race, cls, unlocked):
		if e["open"] == true:
			n += 1
	return n

static func label_for(race: String, cls: String, art: String) -> String:
	for e in skins_for(race, cls, null):
		if String(e["art"]) == art:
			return String(e["label"])
	return race_label(race) + " BODY"

static func gate_for(race: String, cls: String, art: String) -> String:
	for e in skins_for(race, cls, null):
		if String(e["art"]) == art:
			return String(e["gate"])
	return ""

## One step around this hero's body list, skipping anything still locked. Writes
## the chosen art id into look["style"] - the same slot the rest of the game reads.
static func cycle_skin(look: Dictionary, race: String, cls: String, dir: int, unlocked = null) -> Dictionary:
	var out: Dictionary = look.duplicate()
	var list: Array = skins_for(race, cls, unlocked)
	var n: int = list.size()
	if n == 0:
		out["style"] = ""
		return out
	var cur: String = String(look.get("style", ""))
	var idx := 0
	for i in n:
		if String(list[i]["art"]) == cur and list[i]["open"] == true:
			idx = i
			break
	var step: int = -1 if dir < 0 else 1
	for _k in n:
		idx = posmod(idx + step, n)
		if list[idx]["open"] == true:
			out["style"] = String(list[idx]["art"])
			return out
	out["style"] = ""
	return out

## Everything still locked on this hero, as [[label, gate id], ...] for the sheet.
static func locked_in(race: String, cls: String, unlocked = null) -> Array:
	var out: Array = []
	for e in skins_for(race, cls, unlocked):
		if e["open"] != true:
			out.append([String(e["label"]), String(e["gate"])])
	return out
