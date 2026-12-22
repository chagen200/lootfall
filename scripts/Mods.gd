extends RefCounted
class_name Mods

# Allowed stat identifiers used in affixes.
const STAT_LIST = ["dmg","rate","crit","hp","speed","range","gold","xp"]

# Rarity configuration: weight (must sum to 1.0) and fixed number of mods per tier.
# common 0 mods, uncommon 1, rare 2, legendary 3.
const RARITY_WEIGHTS = {
    "common": {"weight": 0.55, "mod_count": 0},
    "uncommon": {"weight": 0.30, "mod_count": 1},
    "rare": {"weight": 0.12, "mod_count": 2},
    "legendary": {"weight": 0.03, "mod_count": 3}
}

# Prefix pool – each entry must have id, label, stat, min, max, and min_floor.
const PREFIXES = [
    {"id":"sharp","label":"Sharp","stat":"dmg","min":5,"max":10,"min_floor":1},
    {"id":"quick","label":"Quick","stat":"speed","min":3,"max":7,"min_floor":2},
    {"id":"heavy","label":"Heavy","stat":"hp","min":10,"max":20,"min_floor":3},
    {"id":"steady","label":"Steady","stat":"rate","min":1,"max":5,"min_floor":1},
    {"id":"lucky","label":"Lucky","stat":"gold","min":2,"max":6,"min_floor":1},
    {"id":"voracious","label":"Voracious","stat":"xp","min":5,"max":12,"min_floor":4},
    {"id":"deadly","label":"Deadly","stat":"crit","min":1,"max":3,"min_floor":2},
    {"id":"far-reaching","label":"Far‑reaching","stat":"range","min":1,"max":4,"min_floor":5},
    {"id":"sturdy","label":"Sturdy","stat":"hp","min":8,"max":15,"min_floor":2},
    {"id":"nimble","label":"Nimble","stat":"speed","min":4,"max":9,"min_floor":3},
    {"id":"insightful","label":"Insightful","stat":"xp","min":3,"max":8,"min_floor":2},
    {"id":"piercing","label":"Piercing","stat":"dmg","min":6,"max":12,"min_floor":4},
    {"id":"ferocious","label":"Ferocious","stat":"crit","min":2,"max":5,"min_floor":6},
    {"id":"wealthy","label":"Wealthy","stat":"gold","min":3,"max":8,"min_floor":3}
]

# Suffix pool – same schema as prefixes.
const SUFFIXES = [
    {"id":"of_flames","label":"of Flames","stat":"dmg","min":4,"max":8,"min_floor":1},
    {"id":"of_wind","label":"of the Wind","stat":"speed","min":3,"max":6,"min_floor":2},
    {"id":"of_resilience","label":"of Resilience","stat":"hp","min":10,"max":15,"min_floor":3},
    {"id":"of_swiftness","label":"of Swiftness","stat":"rate","min":2,"max":5,"min_floor":1},
    {"id":"of_riches","label":"of Riches","stat":"gold","min":5,"max":10,"min_floor":2},
    {"id":"of_knowledge","label":"of Knowledge","stat":"xp","min":4,"max":9,"min_floor":3},
    {"id":"of_precision","label":"of Precision","stat":"crit","min":1,"max":3,"min_floor":2},
    {"id":"of_the_deep","label":"of the Deep","stat":"range","min":2,"max":5,"min_floor":5},
    {"id":"of_strength","label":"of Strength","stat":"dmg","min":5,"max":11,"min_floor":4},
    {"id":"of_vitality","label":"of Vitality","stat":"hp","min":12,"max":20,"min_floor":4},
    {"id":"of_haste","label":"of Haste","stat":"speed","min":4,"max":9,"min_floor":3},
    {"id":"of_midas","label":"of Midas","stat":"gold","min":8,"max":14,"min_floor":6},
    {"id":"of_enlightenment","label":"of Enlightenment","stat":"xp","min":7,"max":13,"min_floor":5},
    {"id":"of_luck","label":"of Luck","stat":"crit","min":2,"max":4,"min_floor":4}
]

# Depth scaling: each floor adds 10 % to the rolled value.
# depth_factor = 1.0 + 0.1 * (floor_num - 1)
static func _depth_factor(floor_num:int) -> float:
    return 1.0 + 0.1 * float(floor_num - 1)

static func roll(seed:int, floor_num:int, slot:String, rarity:String) -> Dictionary:
    var result = {
        "slot": slot,
        "rarity": rarity,
        "prefix": null,
        "suffix": null,
        "mods": [],
        "name": ""
    }
    var cfg = RARITY_WEIGHTS.get(rarity, {})
    var mod_count = int(cfg.get("mod_count", 0))
    var rng = RandomNumberGenerator.new()
    # deterministic seed combines supplied seed, floor, and slot hash.
    rng.seed = int(seed) + int(floor_num) + int(hash(slot))
    var prefix = null
    var suffix = null
    var mods = []
    for i in mod_count:
        var is_prefix = (i % 2 == 0)
        var pool = PREFIXES if is_prefix else SUFFIXES
        var eligible = []
        for affix in pool:
            if affix["min_floor"] <= floor_num:
                eligible.append(affix)
        if eligible.is_empty():
            continue
        var idx = rng.randi_range(0, eligible.size() - 1)
        var affix = eligible[idx]
        var raw = rng.randi_range(affix["min"], affix["max"])
        var value = raw * _depth_factor(floor_num)
        var mod = {
            "stat": affix["stat"],
            "value": value,
            "label": affix["label"]
        }
        mods.append(mod)
        if is_prefix:
            prefix = affix
        else:
            suffix = affix
    result["mods"] = mods
    result["prefix"] = prefix
    result["suffix"] = suffix
    # Assemble name: optional prefix, capitalized slot, optional suffix.
    var parts = []
    if prefix != null:
        parts.append(prefix["label"])
    parts.append(slot.capitalize())
    if suffix != null:
        parts.append(suffix["label"])
    var name = " ".join(parts)
    if mods.size() > 0:
        var mod_strs = []
        for m in mods:
            var val = int(round(m["value"]))
            var mod_str = "(" + str(val) + "% " + m["stat"] + ")"
            mod_strs.append(mod_str)
        name += " " + " ".join(mod_strs)
    result["name"] = name
    return result

static func apply(base_stats:Dictionary, mods:Array) -> Dictionary:
    var out = base_stats.duplicate(true)
    for m in mods:
        var stat = m.get("stat", "")
        if out.has(stat):
            out[stat] = out[stat] + m.get("value", 0)
    return out
