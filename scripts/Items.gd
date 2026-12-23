extends RefCounted
## Gear catalog. Everything is a small additive bundle on the same stat axes the
## rank ladders use, so a purchase shows up immediately in damage / HP / gold.
## Slots: weapon (also swaps the weapon family), armor, trinket.

const SLOTS := ["weapon", "armor", "trinket"]

const ITEMS := {
    # ---- weapons: set the family you fight with
    "scrap_blade": {"name": "Scrap Blade", "slot": "weapon", "tier": 1, "price": 60,
        "family": "sword", "per": {"sword": 0.15}, "blurb": "+15% sword damage"},
    "warcleaver": {"name": "Warcleaver", "slot": "weapon", "tier": 2, "price": 230,
        "family": "sword", "per": {"sword": 0.32, "dmg": 0.06}, "blurb": "+32% sword, +6% all damage"},
    "pipe_pistol": {"name": "Pipe Pistol", "slot": "weapon", "tier": 1, "price": 75,
        "family": "gun", "per": {"gun": 0.16}, "blurb": "+16% gun damage"},
    "hand_cannon": {"name": "Hand Cannon", "slot": "weapon", "tier": 2, "price": 250,
        "family": "gun", "per": {"gun": 0.30, "cd": -0.06}, "blurb": "+30% gun, -6% cooldown"},
    "hex_focus": {"name": "Hex Focus", "slot": "weapon", "tier": 1, "price": 80,
        "family": "magic", "per": {"magic": 0.18}, "blurb": "+18% magic damage"},
    "void_lens": {"name": "Void Lens", "slot": "weapon", "tier": 3, "price": 420,
        "family": "magic", "per": {"magic": 0.42, "cd": -0.05}, "blurb": "+42% magic, -5% cooldown"},
    "toothpicker": {"name": "Toothpicker", "slot": "weapon", "tier": 2, "price": 265,
        "family": "gun", "per": {"gun": 0.34, "cd": -0.03}, "blurb": "+34% gun, -3% cooldown"},
    "grave_morse": {"name": "Grave Morse", "slot": "weapon", "tier": 3, "price": 440,
        "family": "magic", "per": {"magic": 0.45, "cd": -0.06}, "blurb": "+45% magic, -6% cooldown"},
    "world_breaker": {"name": "World Breaker", "slot": "weapon", "tier": 3, "price": 470,
        "family": "sword", "per": {"sword": 0.48, "dmg": 0.05}, "blurb": "+48% sword, +5% all damage"},
    # ---- armor
    "padded_vest": {"name": "Padded Vest", "slot": "armor", "tier": 1, "price": 50,
        "per": {"hp": 20, "taken": -0.05}, "blurb": "+20 HP, -5% damage taken"},
    "carapace": {"name": "Carapace", "slot": "armor", "tier": 2, "price": 210,
        "per": {"hp": 45, "taken": -0.12}, "blurb": "+45 HP, -12% damage taken"},
    "spiked_plate": {"name": "Spiked Plate", "slot": "armor", "tier": 2, "price": 240,
        "per": {"hp": 30, "taken": -0.06, "sword": 0.10}, "blurb": "+30 HP, -6% taken, +10% sword"},
    "jinx_plate": {"name": "Jinx Plate", "slot": "armor", "tier": 2, "price": 250,
        "per": {"hp": 30, "taken": -0.07, "magic": 0.10}, "blurb": "+30 HP, -7% taken, +10% magic"},
    "void_aegis": {"name": "Void Aegis", "slot": "armor", "tier": 3, "price": 430,
        "per": {"hp": 70, "taken": -0.18}, "blurb": "+70 HP, -18% damage taken"},
    # ---- trinkets
    "lucky_coin": {"name": "Lucky Coin", "slot": "trinket", "tier": 1, "price": 70,
        "per": {"gold": 0.25}, "blurb": "+25% gold found"},
    "blood_charm": {"name": "Blood Charm", "slot": "trinket", "tier": 1, "price": 120,
        "per": {"heal_on_kill": 2}, "blurb": "+2 HP per kill"},
    "quickstep_boots": {"name": "Quickstep Boots", "slot": "trinket", "tier": 1, "price": 95,
        "per": {"speed": 22.0}, "blurb": "+22 speed"},
    "spore_sac": {"name": "Spore Sac", "slot": "trinket", "tier": 2, "price": 190,
        "per": {"burst": 8.0}, "blurb": "+8 burst damage"},
    "vanguard_badge": {"name": "Vanguard Badge", "slot": "trinket", "tier": 2, "price": 215,
        "per": {"hp": 25, "dmg": 0.08}, "blurb": "+25 HP, +8% damage"},
    "executioner_sigil": {"name": "Executioner Sigil", "slot": "trinket", "tier": 3, "price": 380,
        "per": {"dmg": 0.18}, "blurb": "+18% all damage"},
    "hair_trigger": {"name": "Hair Trigger", "slot": "trinket", "tier": 1, "price": 110,
        "per": {"speed": 26.0, "cd": -0.04}, "blurb": "+26 speed, -4% cooldown"},
    "graves_lantern": {"name": "Grave Lantern", "slot": "trinket", "tier": 2, "price": 235,
        "per": {"burst": 14.0, "heal_on_kill": 1}, "blurb": "+14 burst damage, +1 HP per kill"},
    "midas_core": {"name": "Midas Core", "slot": "trinket", "tier": 3, "price": 400,
        "per": {"gold": 0.50}, "blurb": "+50% gold found"},
}

static func ids() -> Array:
    return ITEMS.keys()

static func get_item(id: String) -> Dictionary:
    return ITEMS.get(id, {})

## Depth-priced: the same kit costs more the deeper the vendor is hiding.
static func price_at(id: String, floor_no: int) -> int:
    var it: Dictionary = ITEMS.get(id, {})
    if it.is_empty():
        return 0
    var base := float(it["price"])
    var mult := 1.0 + 0.12 * float(maxi(1, floor_no) - 1)
    return int(round(base * mult / 5.0)) * 5

static func max_tier(floor_no: int) -> int:
    return clampi(1 + floor_no / 3, 1, 3)

## Six deterministic offers per floor: affordable tier band, stable ordering, so
## the vendor is predictable inside a run but different floor to floor.
static func offers(floor_no: int, count: int = 6) -> Array[String]:
    var cap := max_tier(floor_no)
    var pool: Array[String] = []
    for id in ITEMS.keys():
        if int(ITEMS[id]["tier"]) <= cap:
            pool.append(String(id))
    pool.sort()
    var out: Array[String] = []
    if pool.is_empty():
        return out
    var n := mini(count, pool.size())
    var start := (maxi(1, floor_no) * 3) % pool.size()
    for i in n:
        out.append(pool[(start + i) % pool.size()])
    return out

## slot -> item dict, ready for Player.set_gear()
static func gear_from(equipped: Dictionary, levels: Dictionary = {}) -> Dictionary:
    var out := {}
    for slot in equipped.keys():
        var id := String(equipped[slot])
        var it := get_item(id)
        if not it.is_empty():
            out[String(slot)] = with_level(it, clampi(int(levels.get(id, 1)), 1, 5))
    return out

## Forge level: each level past the first adds 25% to the item's per-stat
## multipliers. Levels live in GameState.gear_levels and survive death.
static func with_level(it: Dictionary, lv: int) -> Dictionary:
    var out := it.duplicate(true)
    var l := clampi(lv, 1, 5)
    out["level"] = l
    if l <= 1:
        return out
    var mult := 1.0 + 0.25 * float(l - 1)
    var per: Dictionary = out.get("per", {})
    if typeof(per) == TYPE_DICTIONARY:
        for k in per.keys():
            per[k] = float(per[k]) * mult
    return out
