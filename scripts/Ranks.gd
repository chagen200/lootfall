extends RefCounted
class_name Ranks
# RANKS: data‑driven ability system (16 signature abilities)
# Thresholds for cumulative uses that promote a rank. All abilities share these values.
const THRESHOLDS = [0, 40, 150]  # mirrored in RankTracker.NEED, which owns the logic
const MAX_RANK = 3

# Ability table. Each entry defines name, owner (race or class id), kind, description,
# and three rank objects with cumulative need and growth values.
const ABILITIES = {
    "vampire_blood": {
        "name": "Vampire Blood",
        "owner": "vampire",
        "kind": "race",
        "desc": "Drain life from enemies.",
        "ranks": [
            {"need": 0, "dmg": 10, "cd": 5, "radius": 2, "tag": "blood"},
            {"need": 40, "dmg": 12, "cd": 6, "radius": 3, "tag": "blood"},
            {"need": 150, "dmg": 15, "cd": 7, "radius": 4, "tag": "blood"}
        ]
    },
    "catfolk_reflex": {
        "name": "Catfolk Reflex",
        "owner": "catfolk",
        "kind": "race",
        "desc": "Quick dash for evasion.",
        "ranks": [
            {"need": 0, "dmg": 0, "cd": 3, "radius": 0, "tag": "reflex"},
            {"need": 40, "dmg": 0, "cd": 4, "radius": 0, "tag": "reflex"},
            {"need": 150, "dmg": 0, "cd": 5, "radius": 0, "tag": "reflex"}
        ]
    },
    "automaton_plate": {
        "name": "Automaton Plate",
        "owner": "automaton",
        "kind": "race",
        "desc": "Reinforced plating reduces damage taken.",
        "ranks": [
            {"need": 0, "dmg": 0, "cd": 6, "radius": 0, "tag": "plate"},
            {"need": 40, "dmg": 0, "cd": 7, "radius": 0, "tag": "plate"},
            {"need": 150, "dmg": 0, "cd": 8, "radius": 0, "tag": "plate"}
        ]
    },
    "fungal_spore": {
        "name": "Fungal Spore",
        "owner": "fungal",
        "kind": "race",
        "desc": "Explosive spore burst.",
        "ranks": [
            {"need": 0, "dmg": 8, "cd": 5, "radius": 2, "tag": "spore"},
            {"need": 40, "dmg": 10, "cd": 6, "radius": 3, "tag": "spore"},
            {"need": 150, "dmg": 13, "cd": 7, "radius": 4, "tag": "spore"}
        ]
    },
    "goblin_scavenge": {
        "name": "Goblin Scavenge",
        "owner": "goblin",
        "kind": "race",
        "desc": "Find extra loot on kills.",
        "ranks": [
            {"need": 0, "dmg": 0, "cd": 4, "radius": 0, "tag": "scavenge"},
            {"need": 40, "dmg": 0, "cd": 5, "radius": 0, "tag": "scavenge"},
            {"need": 150, "dmg": 0, "cd": 6, "radius": 0, "tag": "scavenge"}
        ]
    },
    "human_adapt": {
        "name": "Human Adapt",
        "owner": "human",
        "kind": "race",
        "desc": "Adapt to any combat style.",
        "ranks": [
            {"need": 0, "dmg": 5, "cd": 5, "radius": 1, "tag": "adapt"},
            {"need": 40, "dmg": 7, "cd": 6, "radius": 2, "tag": "adapt"},
            {"need": 150, "dmg": 9, "cd": 7, "radius": 3, "tag": "adapt"}
        ]
    },
    "vampire_cry": {
        "name": "Vampire Cry",
        "owner": "vampire",
        "kind": "race",
        "desc": "Terrifying howl.",
        "ranks": [
            {"need": 0, "dmg": 6, "cd": 8, "radius": 3, "tag": "cry"},
            {"need": 40, "dmg": 8, "cd": 9, "radius": 4, "tag": "cry"},
            {"need": 150, "dmg": 11, "cd": 10, "radius": 5, "tag": "cry"}
        ]
    },
    "human_spirit": {
        "name": "Human Spirit",
        "owner": "human",
        "kind": "race",
        "desc": "Boost morale.",
        "ranks": [
            {"need": 0, "dmg": 0, "cd": 7, "radius": 0, "tag": "spirit"},
            {"need": 40, "dmg": 0, "cd": 8, "radius": 0, "tag": "spirit"},
            {"need": 150, "dmg": 0, "cd": 9, "radius": 0, "tag": "spirit"}
        ]
    },
    "wretch_dash": {
        "name": "Wretch Dash",
        "owner": "wretch",
        "kind": "class",
        "desc": "Quick forward dash.",
        "ranks": [
            {"need": 0, "dmg": 0, "cd": 4, "radius": 0, "tag": "dash"},
            {"need": 40, "dmg": 0, "cd": 5, "radius": 0, "tag": "dash"},
            {"need": 150, "dmg": 0, "cd": 6, "radius": 0, "tag": "dash"}
        ]
    },
    "warden_shield": {
        "name": "Warden Shield",
        "owner": "warden",
        "kind": "class",
        "desc": "Raise a protective shield.",
        "ranks": [
            {"need": 0, "dmg": 0, "cd": 6, "radius": 0, "tag": "shield"},
            {"need": 40, "dmg": 0, "cd": 7, "radius": 0, "tag": "shield"},
            {"need": 150, "dmg": 0, "cd": 8, "radius": 0, "tag": "shield"}
        ]
    },
    "gunner_barrage": {
        "name": "Gunner Barrage",
        "owner": "gunner",
        "kind": "class",
        "desc": "Rapid fire burst.",
        "ranks": [
            {"need": 0, "dmg": 9, "cd": 5, "radius": 0, "tag": "barrage"},
            {"need": 40, "dmg": 12, "cd": 6, "radius": 0, "tag": "barrage"},
            {"need": 150, "dmg": 15, "cd": 7, "radius": 0, "tag": "barrage"}
        ]
    },
    "hexer_mana": {
        "name": "Hexer Mana",
        "owner": "hexer",
        "kind": "class",
        "desc": "Channel magical energy.",
        "ranks": [
            {"need": 0, "dmg": 8, "cd": 6, "radius": 3, "tag": "mana"},
            {"need": 40, "dmg": 10, "cd": 7, "radius": 4, "tag": "mana"},
            {"need": 150, "dmg": 13, "cd": 8, "radius": 5, "tag": "mana"}
        ]
    },
    "ravager_frenzy": {
        "name": "Ravager Frenzy",
        "owner": "ravager",
        "kind": "class",
        "desc": "Unleash a furious melee onslaught.",
        "ranks": [
            {"need": 0, "dmg": 11, "cd": 5, "radius": 1, "tag": "frenzy"},
            {"need": 40, "dmg": 14, "cd": 6, "radius": 2, "tag": "frenzy"},
            {"need": 150, "dmg": 18, "cd": 7, "radius": 3, "tag": "frenzy"}
        ]
    },
    "warden_charge": {
        "name": "Warden Charge",
        "owner": "warden",
        "kind": "class",
        "desc": "Heavy forward charge.",
        "ranks": [
            {"need": 0, "dmg": 7, "cd": 8, "radius": 0, "tag": "charge"},
            {"need": 40, "dmg": 9, "cd": 9, "radius": 0, "tag": "charge"},
            {"need": 150, "dmg": 12, "cd": 10, "radius": 0, "tag": "charge"}
        ]
    },
    "gunner_sniper": {
        "name": "Gunner Sniper",
        "owner": "gunner",
        "kind": "class",
        "desc": "Focused long‑range shot.",
        "ranks": [
            {"need": 0, "dmg": 13, "cd": 9, "radius": 0, "tag": "sniper"},
            {"need": 40, "dmg": 16, "cd": 10, "radius": 0, "tag": "sniper"},
            {"need": 150, "dmg": 20, "cd": 11, "radius": 0, "tag": "sniper"}
        ]
    },
    "hexer_curse": {
        "name": "Hexer Curse",
        "owner": "hexer",
        "kind": "class",
        "desc": "Apply a weakening curse.",
        "ranks": [
            {"need": 0, "dmg": 0, "cd": 7, "radius": 2, "tag": "curse"},
            {"need": 40, "dmg": 0, "cd": 8, "radius": 3, "tag": "curse"},
            {"need": 150, "dmg": 0, "cd": 9, "radius": 4, "tag": "curse"}
        ]
    }
}

# --- static helpers -------------------------------------------------------
static func rank_for(uses:int) -> int:
    return RankTracker.rank(uses)

static func uses_to_next(uses:int) -> int:
    var r = RankTracker.rank(uses)
    if r >= MAX_RANK:
        return 0
    # next threshold is NEED[r] because r is 1-based index
    return RankTracker.NEED[r] - uses

static func growth_at(id:String, rank:int) -> Dictionary:
    if not ABILITIES.has(id):
        push_warning("unknown ability %s" % id)
        return {}
    var ranks = ABILITIES[id]["ranks"]
    if rank < 1 or rank > ranks.size():
        push_warning("rank %d out of range for %s" % [rank, id])
        return {}
    return ranks[rank - 1].duplicate(true)

static func maxed(id:String, uses:int) -> bool:
    return RankTracker.rank(uses) >= MAX_RANK

# --- RankTracker helper class --------------------------------------------
class RankTracker:
    extends RefCounted

    # an inner class cannot see the outer file's consts or statics, so the rank
    # curve lives here and the outer helpers just delegate to it
    const NEED = [0, 40, 150]

    static func rank(uses:int) -> int:
        if uses >= NEED[2]:
            return 3
        elif uses >= NEED[1]:
            return 2
        return 1

    var use_counts: Dictionary = {}

    func note_use(id:String) -> Dictionary:
        if not ABILITIES.has(id):
            push_warning("unknown ability %s" % id)
            return {"rank_before": -1, "rank_after": -1, "ranked_up": false}
        var prev = use_counts.get(id, 0)
        var rank_before = rank(prev)
        var new = prev + 1
        use_counts[id] = new
        var rank_after = rank(new)
        var ranked_up = rank_after > rank_before
        return {"rank_before": rank_before, "rank_after": rank_after, "ranked_up": ranked_up}

    func to_dict() -> Dictionary:
        return use_counts.duplicate(true)

    static func from_dict(d:Dictionary) -> RankTracker:
        var t = RankTracker.new()
        t.use_counts = d.duplicate(true)
        return t
