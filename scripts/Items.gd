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

## ---- the pack: consumables you carry and lose -------------------------------
##
## Everything above is gear you fit or bank. A consumable is the one thing the
## collapse takes outright: nothing here is fitted, nothing survives a death, so
## the whole decision is "drink it now or gamble it to the door".
const CONSUMABLES := {
    "heal_potion": {"name": "Heal Potion", "effect": "heal", "amount": 30, "price": 25,
        "color": Color(0.42, 0.92, 0.52), "blurb": "mend 30 HP"},
    "greater_potion": {"name": "Greater Potion", "effect": "heal", "amount": 75, "price": 70,
        "color": Color(0.30, 1.00, 0.45), "blurb": "mend 75 HP"},
    "speed_draught": {"name": "Speed Draught", "effect": "speed", "amount": 0.28, "seconds": 14.0,
        "price": 45, "color": Color(0.45, 0.86, 1.00), "blurb": "+28% speed for 14s"},
    "reveal_scroll": {"name": "Reveal Scroll", "effect": "reveal", "amount": 1.6, "seconds": 18.0,
        "price": 60, "color": Color(1.00, 0.90, 0.45), "blurb": "spot ways down 60% further for 18s"},
    "ward_scroll": {"name": "Ward Scroll", "effect": "ward", "amount": 0.5, "seconds": 9.0,
        "price": 65, "color": Color(0.72, 0.65, 1.00), "blurb": "halve damage taken for 9s"},
    "haste_draught": {"name": "Haste Draught", "effect": "speed", "amount": 0.50, "seconds": 8.0,
        "price": 80, "color": Color(0.60, 0.95, 1.00), "blurb": "+50% speed for 8s"},
    "flare_globe": {"name": "Flare Globe", "effect": "reveal", "amount": 1.6, "seconds": 30.0,
        "price": 95, "color": Color(1.00, 0.72, 0.35), "blurb": "spot ways down 60% further for 30s"},
    "giant_potion": {"name": "Giant Potion", "effect": "heal", "amount": 150, "price": 140,
        "color": Color(0.22, 0.95, 0.55), "blurb": "mend 150 HP"},
}

static func consumable(id: String) -> Dictionary:
    return CONSUMABLES.get(id, {})

static func consumable_ids() -> Array:
    var out: Array = CONSUMABLES.keys()
    out.sort()
    return out

## The stall stocks by depth, and the same draught costs more coin the deeper you
## are: a shallow shelf sells only what a shallow pack can use, while a deep floor
## charges real money for a top-up. The pack is meant to be a running expense.
## depth -> what the stall will stock once you reach it. One table so the shelf,
## the teaser rows and the tests all read the same unlock numbers.
const SHELF_DEPTH := [
    ["heal_potion", 1], ["speed_draught", 1],
    ["reveal_scroll", 3], ["ward_scroll", 3],
    ["haste_draught", 4],
    ["greater_potion", 5],
    ["flare_globe", 6], ["giant_potion", 7],
]

static func shelf_for(floor_no: int) -> Array:
    var f := maxi(1, floor_no)
    var out: Array = []
    for row in SHELF_DEPTH:
        if f >= int(row[1]):
            out.append(String(row[0]))
    return out

## What the stall will sell later, and from which depth - the rows that are not
## on the shelf yet. Lets the shelf say "locked" out loud instead of looking empty.
static func shelf_locked(floor_no: int) -> Array:
    var f := maxi(1, floor_no)
    var out: Array = []
    for row in SHELF_DEPTH:
        if f < int(row[1]):
            out.append(String(row[0]))
    return out

static func shelf_unlock(id: String) -> int:
    for row in SHELF_DEPTH:
        if String(row[0]) == id:
            return int(row[1])
    return 1

static func consumable_price(id: String, floor_no: int = 1) -> int:
    var base := int(consumable(id).get("price", 25))
    var f := maxi(1, floor_no)
    if f <= 2:
        return base
    var mult := minf(1.9, 1.0 + 0.14 * float(f - 2))
    return maxi(5, int(floor(float(base) * mult / 5.0)) * 5)   # round DOWN to 5g: never past 1.9x

## What the stall pays to take a good back off your hands: half its SHELF price,
## floored, never under 1g. Deliberately NOT depth-scaled - a deep vendor pays the
## same book price, so walking down a floor to inflate a buy-back is not a money loop.
static func pawn_value(id: String) -> int:
    var it := get_item(id)
    if it.is_empty():
        return 0
    return maxi(1, int(float(it["price"]) * 0.5))

static func draught_pawn_value(id: String) -> int:
    var c := consumable(id)
    if c.is_empty():
        return 0
    return maxi(1, int(float(c.get("price", 25)) * 0.5))

static func consumable_name(id: String) -> String:
    var c := consumable(id)
    return String(c.get("name", id))

## A corpse sometimes leaves a draught behind - the floor's only way to refill a
## pack between stalls. Pure given the seed, so the selftest can prove the rate
## and the floor weighting without a live run.
##   normal kill 5%, elite kill 35%
##   floors 1-2 hand out cheap speed/heals; 3+ unlock reveal and ward; 5+ swap the
##   small heal for the greater potion so deep floors never waste a drop on 30 HP.
static func roll_draught(floor_no: int, seed_v: int, elite: bool = false) -> Dictionary:
    var rng := RandomNumberGenerator.new()
    rng.seed = int(seed_v)
    var f := maxi(1, floor_no)
    var chance := 0.35 if elite else 0.05
    if rng.randf() >= chance:
        return {}
    var pool: Array = []
    if f >= 5:
        pool.append("greater_potion")
    else:
        pool.append("heal_potion")
        pool.append("heal_potion")          # heals stay the common find
    pool.append("speed_draught")
    if f >= 3:
        pool.append("reveal_scroll")
        pool.append("ward_scroll")
    var id := String(pool[rng.randi_range(0, pool.size() - 1)])
    return {"id": id, "floor": f}

## A Gatekeeper's box, opened. Pure given the seed, so a selftest can prove the
## distribution and the floor-tier rule without a live run. Gear comes out in the
## tier band of the floor it was earned on; one box in ten beats the band.
static func roll_box(floor_no: int, seed_v: int) -> Dictionary:
    var rng := RandomNumberGenerator.new()
    rng.seed = int(seed_v)
    var f := maxi(1, floor_no)
    if rng.randf() < 0.62:
        var pool := consumable_ids()
        return {"kind": "consumable", "id": String(pool[rng.randi_range(0, pool.size() - 1)]), "floor": f}
    var tier := clampi(1 + int(f / 4), 1, 3)
    if rng.randf() < 0.10:
        tier = clampi(tier + 1, 1, 3)          # a strongbox: one band above the floor
    var slot := String(SLOTS[rng.randi_range(0, SLOTS.size() - 1)])
    var pool2: Array = []
    for id in ITEMS.keys():
        var it: Dictionary = ITEMS[id]
        if String(it.get("slot", "")) == slot and int(it.get("tier", 1)) == tier:
            pool2.append(String(id))
    if pool2.is_empty():
        return {"kind": "consumable", "id": "heal_potion", "floor": f}
    return {"kind": "gear", "id": String(pool2[rng.randi_range(0, pool2.size() - 1)]), "floor": f}

## What the scrapyard's furnace charges to re-roll one slot - deeper racks cost
## more to smelt, so the gamble scales with the gear it can hand back.
static func reforge_cost(best_floor: int) -> int:
    var tier := clampi(1 + int(maxi(1, best_floor) / 4), 1, 3)
    return 40 + 30 * tier

## A scrapyard reforge: the SAME slot, a fresh piece, drawn out of the tier band
## of the deepest floor you have ever reached - the furnace never hands back junk
## from above your current depth. Pure given the seed, so a selftest can prove the
## slot and the band without a live pull.
static func reforge(slot: String, best_floor: int, seed_v: int) -> String:
    var rng := RandomNumberGenerator.new()
    rng.seed = int(seed_v)
    var f := maxi(1, best_floor)
    var tier := clampi(1 + int(f / 4), 1, 3)
    var pool: Array = []
    for id in ITEMS.keys():
        var it: Dictionary = ITEMS[id]
        if String(it.get("slot", "")) == slot and int(it.get("tier", 1)) == tier:
            pool.append(String(id))
    if pool.is_empty():
        for id2 in ITEMS.keys():
            if String(ITEMS[id2].get("slot", "")) == slot:
                pool.append(String(id2))
    if pool.is_empty():
        return ""
    return String(pool[rng.randi_range(0, pool.size() - 1)])
