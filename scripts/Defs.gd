extends RefCounted
## Race + class data (rank 1 of the ability ladder). Races change how you PLAY,
## not just numbers; every value here is a hook the game reads at spawn or on kill.

const RACE_ORDER := ["vampire", "catfolk", "automaton", "fungal", "goblin", "human", "incubus", "undead", "mimic"]
const CLASS_ORDER := ["wretch", "warden", "gunner", "hexer", "ravager", "mimic", "peddler", "chanter", "hexblade"]

## Gender is a COSMETIC axis only (Chase's shop rule: cosmetics never pay for
## power). Male/female changes the LOOK, never the stats. Every race has both
## forms; the demon's forms are named by gender (incubus / succubus).
const GENDERS := ["male", "female"]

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
    "incubus": {
        "name": "Incubus", "tag": "DEMON",
        "blurb": "Feeder demon -- Drain Life saps a target and feeds you. Charm is a weapon; cruelty is the answer.",
        "hp": 90, "speed": 1.05, "dmg": 1.0, "taken": 1.0,
        "gold": 1.0, "heal_on_kill": 1, "burst": 0.0, "revives": 0,
    },
    "undead": {
        "name": "Undead", "tag": "DEAD ALREADY",
        "blurb": "Pain barely lands on a corpse, and corpses pay extra. Takes less damage, coins richer -- the floor just owes it one more walk.",
        "hp": 85, "speed": 0.98, "dmg": 1.0, "taken": 0.9,
        "gold": 1.25, "heal_on_kill": 1, "burst": 0.0, "revives": 0,
    },
    "mimic": {
        "name": "Mimic", "tag": "CHEST IN THE DARK",
        "blurb": "A chest in the dark wearing a hero shape. Whatever your teeth finish pays double coin -- hunger is a business plan.",
        "hp": 95, "speed": 1.02, "dmg": 1.0, "taken": 1.05,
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
    "mimic": {
        "name": "Mimic", "tag": "DEVOURER",
        "blurb": "Devour -- wear a corpse's shape and copy how it strikes, until the form digests and a fresh kill is owed. GNAW is the closer: in any shape, the maw opens.",
        "weapon": "sword", "hp": -10, "speed": 1.02,
        "mult": {"sword": 1.2, "gun": 0.95, "magic": 0.9},
        "gold": 1.35, "extra_drop": 0.35,
    },
    "peddler": {
        "name": "Peddler", "tag": "ECONOMY",
        "blurb": "Everything is inventory, including you. Coins richer, drops thicker, tongue faster than the gun.",
        "weapon": "gun", "hp": -10, "speed": 1.05,
        "mult": {"sword": 0.8, "gun": 1.15, "magic": 0.95},
        "gold": 1.6, "extra_drop": 0.25,
    },
    "chanter": {
        "name": "Chanter", "tag": "SUSTAIN",
        "blurb": "Hums the floor back to life. A litany stitches wounds between fights; song carries magic further than steel.",
        "weapon": "magic", "hp": 10, "speed": 1.0,
        "mult": {"sword": 0.9, "gun": 0.9, "magic": 1.15},
    },
    "hexblade": {
        "name": "Hexblade", "tag": "HYBRID",
        "blurb": "Rune-etched steel: sword and spell land together on the same body. Guns are an afterthought it never got over.",
        "weapon": "sword", "hp": 0, "speed": 1.03,
        "mult": {"sword": 1.15, "gun": 0.85, "magic": 1.15},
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

## Gendered display name. Most races read the same either way; the demon is the
## exception -- male reads Incubus, female reads Succubus.
static func display_name(race_id: String, gender: String) -> String:
    if race_id == "incubus" and gender == "female":
        return "Succubus"
    return race(race_id)["name"]

static func hero_class(id: String) -> Dictionary:
    if CLASSES.has(id):
        return CLASSES[id]
    return CLASSES["wretch"]

## Which races can smell a way down. Multiplier on the radius at which exits and
## safehouse doors become visible (Exits.reveal_scale). A goblin's nose is the
## closest thing to a map this game has.
const SENSE := {"goblin": 1.8}

static func sense(race_id: String) -> float:
    return float(SENSE.get(race_id, 1.0))

## Apply a race + class to a fresh player node. Gender is cosmetic only: it
## picks which body kit the hero is drawn with, never what they can do.
static func build_player(p, race_id: String, class_id: String, gender: String = "male") -> void:
    var r: Dictionary = race(race_id)
    var c: Dictionary = hero_class(class_id)
    p.gender = gender
    p.weapon_family = String(c["weapon"])
    p.max_health = int(int(r["hp"]) + int(c["hp"]))
    p.health = p.max_health
    p.speed = 240.0 * float(r["speed"]) * float(c["speed"])
    p.dmg_mult = float(r["dmg"])
    p.dmg_taken_mult = float(r["taken"])
    p.heal_on_kill = int(r["heal_on_kill"])
    p.race_burst = float(r["burst"])
    p.revives = int(r["revives"])
    p.gold_mult = float(r["gold"]) * float(c.get("gold", 1.0))
    # classes can trade in extra drop rolls (Mimic eats its kills twice)
    p.extra_drop = float(c.get("extra_drop", 0.0))
    var m: Dictionary = c["mult"]
    p.weapon_mult = {
        "sword": float(m["sword"]),
        "gun": float(m["gun"]),
        "magic": float(m["magic"]),
    }
    p.race_id = race_id
    p.class_id = class_id
    # fresh descent: ranks and XP are per-run, never inherited
    p.xp = 0
    p.race_rank = 1
    p.class_rank = 1
    p.cooldown_mult = 1.0
    # a fresh descent sheds any worn corpse (Mimic's devoured form)
    p.mimic_kind = ""
    p.mimic_time = 0.0
    p.mimic_dmg = 0.0
    p.mimic_attack = {}
    p.mimic_lock = 0.0

# ---------------------------------------------------------------- ability ranks
# Every race line and class line levels IN THE RUN. Rank 1 is what you descend
# with; each extra rank adds the deltas below on top of the base build.
const RANK_XP := [0, 8, 20, 40, 70]  # cumulative kills to reach rank 1..5
const MAX_RANK := 5

const RANKS := {
    "vampire": {"name": "Blood Pact", "desc": "+2 HP per kill, +4 max HP", "per": {"heal_on_kill": 2, "hp": 4}},
    "catfolk": {"name": "Nine Lives", "desc": "+1 revive at rank 3, +12 speed", "per": {"speed": 12.0}, "revive_rank": 3},
    "automaton": {"name": "Plated", "desc": "-4% damage taken, +6 max HP", "per": {"taken": -0.04, "hp": 6}},
    "fungal": {"name": "Spore Burst", "desc": "+5 burst damage, +3 max HP", "per": {"burst": 5.0, "hp": 3}},
    "goblin": {"name": "Green Thumb", "desc": "+12% gold found", "per": {"gold": 0.12}},
    "human": {"name": "Adaptable", "desc": "+6% all weapon damage, +4 max HP", "per": {"sword": 0.06, "gun": 0.06, "magic": 0.06, "hp": 4}},
    "incubus": {"name": "Deep Drain", "desc": "+2 HP per kill, +5 max HP", "per": {"heal_on_kill": 2, "hp": 5}},
    "wretch": {"name": "Scrap Picker", "desc": "+15% gold, +5% damage", "per": {"gold": 0.15, "dmg": 0.05}},
    "warden": {"name": "Shield Wall", "desc": "-4% damage taken, +8 max HP", "per": {"taken": -0.04, "hp": 8}},
    "gunner": {"name": "Marksman", "desc": "+12% gun damage, -5% cooldown", "per": {"gun": 0.12, "cd": -0.05}},
    "hexer": {"name": "Overload", "desc": "+14% magic damage", "per": {"magic": 0.14}},
    "ravager": {"name": "Frenzy", "desc": "+10% damage, -7% cooldown", "per": {"dmg": 0.10, "cd": -0.07}},
    "mimic": {"name": "Devourer's Toll", "desc": "+12% gold, +8% extra-drop, +6 HP", "per": {"gold": 0.12, "drop": 0.08, "hp": 6}},
    "undead": {"name": "Cold Grip", "desc": "-4% damage taken, +6 max HP", "per": {"taken": -0.04, "hp": 6}},
    "peddler": {"name": "Haggler", "desc": "+12% gold, +6% extra-drop", "per": {"gold": 0.12, "drop": 0.06}},
    "chanter": {"name": "Chorus", "desc": "+10% magic, +6 max HP", "per": {"magic": 0.10, "hp": 6}},
    "hexblade": {"name": "Runesmith", "desc": "+8% sword, +8% magic", "per": {"sword": 0.08, "magic": 0.08}},
}

static func rank_info(id: String) -> Dictionary:
    return RANKS.get(id, {"name": "-", "desc": "", "per": {}})

static func rank_for(xp: int) -> int:
    var r := 1
    for i in RANK_XP.size():
        if xp >= int(RANK_XP[i]):
            r = i + 1
    return clampi(r, 1, MAX_RANK)

static func rank_progress(xp: int) -> String:
    var r := rank_for(xp)
    if r >= MAX_RANK:
        return "MAX"
    var lo := int(RANK_XP[r - 1])
    var hi := int(RANK_XP[r])
    return "%d/%d" % [xp - lo, hi - lo]

## Roman numerals for rank display. Nobody wants to read "rank 4".
static func roman(r: int) -> String:
    var out := ""
    var n := r
    var map := [[10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]]
    for pair in map:
        while n >= int(pair[0]):
            out += String(pair[1])
            n -= int(pair[0])
    return out

# ---------------------------------------------------------------- the crew
# Named AI crawlers that fill an empty roster (see scripts/Crew.gd). The lines
# they speak are data, not code: a crew should feel like a party, not a turret.
const CREW_NAMES := ["RAT", "MOLE", "WISP", "ECHO", "BRACK", "SIXX", "MOTE", "VEX"]
# Names for the fill crawlers that pad a short roster to the cap (see Game._fill_floor).
# A crowd needs a crowd of names, so the pool runs deeper than the crew's.
const FILL_NAMES := ["RAT", "MOLE", "WISP", "ECHO", "BRACK", "SIXX", "MOTE", "VEX",
	"ASH", "BONE", "CIND", "DUSK", "FANG", "GLOOM", "HALF", "IRON", "JINX", "KILN",
	"LICH", "MURK", "NIB", "ONYX", "PIKE", "QUILL", "RUST", "SLOM", "THORN", "URN",
	"VOLT", "WYRD", "YAWP", "ZINC", "GRIM", "HUSK", "SLAG", "TAR", "WRECK", "GNAW"]
const CREW_CHAT := {
	"idle": ["keep moving", "gold finds us", "stay sharp", "this floor smells funny"],
	"assist": ["nice shot", "got your back", "one more", "yes - keep them coming"],
	"memory": ["another floor with you?", "we've done this before", "the crew remembers", "same deep, same gold"],
	"outlaw": ["outlaw", "the gold is mine now", "nothing personal", "run while you can"],
	"grudge": ["you again?", "remember me?", "this one's for the gold you took"],
}
