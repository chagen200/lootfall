extends RefCounted
## Race + class data (rank 1 of the ability ladder). Races change how you PLAY,
## not just numbers; every value here is a hook the game reads at spawn or on kill.

const RACE_ORDER := ["vampire", "catfolk", "automaton", "fungal", "goblin", "human"]
const CLASS_ORDER := ["wretch", "warden", "gunner", "hexer", "ravager"]

const RACES := {
    "vampire": {
        "name": "Vampire", "tag": "UNDEAD",
        "blurb": "Blood Pact -- every kill feeds you. Fragile flesh, endless hunger.",
        "hp": 80, "speed": 1.0, "dmg": 1.0, "taken": 1.0,
        "gold": 1.0, "heal_on_kill": 3, "burst": 0.0, "revives": 0,
    },
    "catfolk": {
        "name": "Catfolk", "tag": "NINE LIVES",
        "blurb": "Nine Lives -- one free death per run, back on your feet at 45% HP. Quick paws.",
        "hp": 95, "speed": 1.08, "dmg": 1.0, "taken": 1.0,
        "gold": 1.0, "heal_on_kill": 0, "burst": 0.0, "revives": 1,
    },
    "automaton": {
        "name": "Automaton", "tag": "PLATED",
        "blurb": "Riveted Plate -- 15% less damage taken, but the servos are slow.",
        "hp": 110, "speed": 0.92, "dmg": 1.0, "taken": 0.85,
        "gold": 1.0, "heal_on_kill": 0, "burst": 0.0, "revives": 0,
    },
    "fungal": {
        "name": "Fungal", "tag": "BLOOM",
        "blurb": "Spore Burst -- everything you kill pops, scorching whatever stands nearby.",
        "hp": 100, "speed": 0.97, "dmg": 1.0, "taken": 1.0,
        "gold": 1.0, "heal_on_kill": 0, "burst": 7.0, "revives": 0,
    },
    "goblin": {
        "name": "Goblin", "tag": "SCAVENGER",
        "blurb": "Scavenger -- everything in your pockets is worth half again as much.",
        "hp": 90, "speed": 1.05, "dmg": 1.0, "taken": 1.0,
        "gold": 1.5, "heal_on_kill": 0, "burst": 0.0, "revives": 0,
    },
    "human": {
        "name": "Human", "tag": "BASELINE",
        "blurb": "No tricks, no excuses. What you see is exactly what you get.",
        "hp": 100, "speed": 1.0, "dmg": 1.0, "taken": 1.0,
        "gold": 1.0, "heal_on_kill": 0, "burst": 0.0, "revives": 0,
    },
}

const CLASSES := {
    "wretch": {
        "name": "Wretch", "tag": "STARTER",
        "blurb": "Nothing special. A body and a blade. Everything after this is earned.",
        "weapon": "sword", "hp": 0, "speed": 1.0,
        "mult": {"sword": 1.0, "gun": 1.0, "magic": 1.0},
    },
    "warden": {
        "name": "Warden", "tag": "BLADE",
        "blurb": "Sword and shield-wall. Heavy steel, heavy swing.",
        "weapon": "sword", "hp": 20, "speed": 0.98,
        "mult": {"sword": 1.25, "gun": 0.8, "magic": 1.0},
    },
    "gunner": {
        "name": "Gunner", "tag": "RANGED",
        "blurb": "Rounds downrange. Keep them at arm's length and they never touch you.",
        "weapon": "gun", "hp": -5, "speed": 1.04,
        "mult": {"sword": 0.7, "gun": 1.3, "magic": 1.0},
    },
    "hexer": {
        "name": "Hexer", "tag": "ARCANA",
        "blurb": "Magic answers louder than steel. You are not built to take hits.",
        "weapon": "magic", "hp": -15, "speed": 1.0,
        "mult": {"sword": 0.75, "gun": 0.9, "magic": 1.4},
    },
    "ravager": {
        "name": "Ravager", "tag": "GLASS CANNON",
        "blurb": "All offense, no apologies. Fast, vicious, and made of paper.",
        "weapon": "sword", "hp": -20, "speed": 1.15,
        "mult": {"sword": 1.45, "gun": 0.8, "magic": 0.8},
    },
}

static func race_ids() -> Array:
    return RACE_ORDER.duplicate()

static func class_ids() -> Array:
    return CLASS_ORDER.duplicate()

static func race(id: String) -> Dictionary:
    if RACES.has(id):
        return RACES[id]
    return RACES["human"]

static func hero_class(id: String) -> Dictionary:
    if CLASSES.has(id):
        return CLASSES[id]
    return CLASSES["wretch"]

## Apply a race + class to a fresh player node.
static func build_player(p, race_id: String, class_id: String) -> void:
    var r: Dictionary = race(race_id)
    var c: Dictionary = hero_class(class_id)
    p.weapon_family = String(c["weapon"])
    p.max_health = int(int(r["hp"]) + int(c["hp"]))
    p.health = p.max_health
    p.speed = 240.0 * float(r["speed"]) * float(c["speed"])
    p.dmg_mult = float(r["dmg"])
    p.dmg_taken_mult = float(r["taken"])
    p.heal_on_kill = int(r["heal_on_kill"])
    p.race_burst = float(r["burst"])
    p.revives = int(r["revives"])
    p.gold_mult = float(r["gold"])
    var m: Dictionary = c["mult"]
    p.weapon_mult = {
        "sword": float(m["sword"]),
        "gun": float(m["gun"]),
        "magic": float(m["magic"]),
    }
    p.race_id = race_id
    p.class_id = class_id
