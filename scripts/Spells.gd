extends RefCounted
## Spell book: one signature cast per class, one race active per race.
## Both scale with the run's ability rank, so ranking up sharpens your
## passives (Defs.RANKS) AND your active kit. Pure data + pure math here;
## Cast.gd does the actual damage so this stays headless-testable.

const CLASS_SPELLS := {
	"wretch": {
		"name": "Rusty Hook", "kind": "bolt", "dmg": 16.0, "cd": 2.4,
		"speed": 620.0, "pierce": 1, "color": Color(0.86, 0.62, 0.34),
		"desc": "A hooked chain that drags through one body and keeps going.",
	},
	"warden": {
		"name": "Bulwark Slam", "kind": "nova", "dmg": 22.0, "cd": 3.4,
		"radius": 118.0, "color": Color(0.55, 0.75, 1.0),
		"desc": "Ground slam. Everything close enough regrets standing there.",
	},
	"gunner": {
		"name": "Tracer Line", "kind": "beam", "dmg": 20.0, "cd": 2.6,
		"length": 340.0, "width": 30.0, "color": Color(1.0, 0.85, 0.4),
		"desc": "A straight line of hurt drawn with your muzzle.",
	},
	"hexer": {
		"name": "Void Lance", "kind": "bolt", "dmg": 34.0, "cd": 3.8,
		"speed": 520.0, "pierce": 3, "color": Color(0.7, 0.4, 1.0),
		"desc": "Slow, heavy, punches through a whole queue of monsters.",
	},
	"ravager": {
		"name": "Rend Arc", "kind": "nova", "dmg": 18.0, "cd": 2.2,
		"radius": 96.0, "color": Color(1.0, 0.35, 0.3),
		"desc": "A spinning cleave of raw spite.",
	},
	"mimic": {
		"name": "Vicious Bite", "kind": "bite", "dmg": 30.0, "cd": 2.2,
		"length": 82.0, "arc_deg": 100.0, "leech": 0.5,
		"color": Color(0.95, 0.32, 0.42),
		"desc": "Lunge and tear. Heals you for half of everything it eats.",
	},
	"peddler": {
		"name": "Bulk Rate", "kind": "bolt", "dmg": 14.0, "cd": 2.0,
		"speed": 700.0, "pierce": 2, "color": Color(0.95, 0.8, 0.3),
		"desc": "Throws the coins. They come back. Usually.",
	},
	"chanter": {
		"name": "Litany", "kind": "heal", "amount": 0.14, "cd": 9.0,
		"color": Color(0.75, 0.9, 1.0),
		"desc": "A hum that knits the floor back into your ribs.",
	},
	"hexblade": {
		"name": "Rune Cleave", "kind": "beam", "dmg": 26.0, "cd": 3.0,
		"length": 280.0, "width": 26.0, "color": Color(0.8, 0.5, 1.0),
		"desc": "One stroke of etched steel that burns as it cuts.",
	},
}

const RACE_ACTIVES := {
	"human": {
		"name": "Second Wind", "kind": "heal", "amount": 0.35, "cd": 12.0,
		"color": Color(0.92, 0.92, 0.88),
		"desc": "Stubbornness, weaponised: heal 35% of max HP.",
	},
	"vampire": {
		"name": "Sanguine Gorge", "kind": "heal", "amount": 0.30, "cd": 10.0,
		"color": Color(0.85, 0.18, 0.3),
		"desc": "Drink deep: heal 30% of max HP.",
	},
	"catfolk": {
		"name": "Shadowstep", "kind": "blink", "dist": 170.0, "cd": 6.0,
		"color": Color(0.6, 1.0, 0.8),
		"desc": "Blink through the fight, briefly untouchable.",
	},
	"automaton": {
		"name": "Overclock", "kind": "buff", "dmg": 0.5, "speed": 0.4,
		"time": 5.0, "cd": 14.0, "color": Color(0.7, 0.9, 1.0),
		"desc": "+50% damage and +40% speed for 5 seconds.",
	},
	"fungal": {
		"name": "Spore Cloud", "kind": "nova", "dmg": 14.0, "radius": 150.0,
		"cd": 8.0, "color": Color(0.6, 0.95, 0.5),
		"desc": "A wide, lazy cloud of rot. Hits everything around you.",
	},
	"goblin": {
		"name": "Pocket Sand", "kind": "nova", "dmg": 8.0, "radius": 120.0,
		"stun": 1.2, "cd": 7.0, "color": Color(0.95, 0.85, 0.5),
		"desc": "Grit in the eyes. Cheap, rude, effective.",
	},
	"incubus": {
		"name": "Drain Life", "kind": "bite", "dmg": 22.0, "cd": 3.0,
		"length": 92.0, "arc_deg": 110.0, "leech": 0.65,
		"color": Color(0.85, 0.2, 0.55),
		"desc": "Sink your drain into a target and drink. Heals you for most of what it eats.",
	},
	"undead": {
		"name": "Dead Ringer", "kind": "buff", "dmg": 0.35, "speed": 0.2,
		"time": 4.0, "cd": 13.0, "color": Color(0.6, 0.85, 0.75),
		"desc": "Spite is a fuel source. +35% damage and +20% speed for 4 seconds.",
	},
	"mimic": {
		"name": "GNAW", "kind": "maw", "dmg": 90.0, "cd": 16.0,
		"length": 150.0, "arc_deg": 140.0, "leech": 0.3, "maw": true,
		"color": Color(0.95, 0.55, 0.3),
		"desc": "The finisher. Whatever shape you wear, the maw opens: a colossal bite that drinks a share of everything it tears.",
	},
}

## Rank 1 is the baseline; each rank adds damage and trims cooldown.
static func scale(def: Dictionary, rank: int) -> Dictionary:
	var d := def.duplicate(true)
	var steps := maxi(0, rank - 1)
	d["rank"] = rank
	d["dmg"] = float(d.get("dmg", 0.0)) * (1.0 + 0.18 * steps)
	d["amount"] = float(d.get("amount", 0.0)) * (1.0 + 0.08 * steps)
	d["cd"] = maxf(0.5, float(d.get("cd", 1.0)) * (1.0 - 0.06 * steps))
	if d.has("radius"):
		d["radius"] = float(d["radius"]) + 8.0 * steps
	if d.has("length"):
		d["length"] = float(d["length"]) + 14.0 * steps
	if d.has("time"):
		d["time"] = float(d["time"]) + 0.4 * steps
	return d

static func class_cast(class_id: String, rank: int) -> Dictionary:
	if not CLASS_SPELLS.has(class_id):
		return scale(CLASS_SPELLS["wretch"], rank)
	return scale(CLASS_SPELLS[class_id], rank)

static func race_cast(race_id: String, rank: int) -> Dictionary:
	if not RACE_ACTIVES.has(race_id):
		return scale(RACE_ACTIVES["human"], rank)
	return scale(RACE_ACTIVES[race_id], rank)

static func class_ids() -> Array:
	return CLASS_SPELLS.keys()

static func race_ids() -> Array:
	return RACE_ACTIVES.keys()
