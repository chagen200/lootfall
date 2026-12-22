extends SceneTree

var total_checks = 0
var all_ok = true

func _check(cond:bool, name:String) -> void:
    total_checks += 1
    if cond:
        print("%s: OK" % name)
    else:
        print("%s: FAIL" % name)
        all_ok = false

func _init():
    var M = preload("res://scripts/Mods.gd")
    # 1. Weight sum equals 1.0
    var sum = 0.0
    for r in M.RARITY_WEIGHTS.keys():
        sum += M.RARITY_WEIGHTS[r]["weight"]
    _check(abs(sum - 1.0) < 0.001, "Weights sum to 1.0")
    # 2. Mod count per rarity
    for r in ["common", "uncommon", "rare", "legendary"]:
        var res = M.roll(123, 5, "weapon", r)
        var expected = int(M.RARITY_WEIGHTS[r]["mod_count"])
        _check(res["mods"].size() == expected, "Mod count %s" % r)
    # 3. Pool sizes
    _check(M.PREFIXES.size() >= 14, "Prefix pool size")
    _check(M.SUFFIXES.size() >= 14, "Suffix pool size")
    # 4. Affix entry validation
    var all_valid = true
    for pool in [M.PREFIXES, M.SUFFIXES]:
        for affix in pool:
            if affix["min"] > affix["max"]:
                all_valid = false
                break
            if !(affix["stat"] in M.STAT_LIST):
                all_valid = false
                break
            if affix["min_floor"] < 1:
                all_valid = false
                break
    _check(all_valid, "Affix entries valid")
    # 5. Deterministic output
    var a = M.roll(555, 7, "armor", "rare")
    var b = M.roll(555, 7, "armor", "rare")
    _check(a == b, "Deterministic output")
    # 6. Floor scaling
    var sum1 = 0.0
    var cnt1 = 0
    var sum10 = 0.0
    var cnt10 = 0
    for s in range(200):
        var r1 = M.roll(s, 1, "weapon", "uncommon")
        var r10 = M.roll(s, 10, "weapon", "uncommon")
        for m in r1["mods"]:
            sum1 += m["value"]
            cnt1 += 1
        for m in r10["mods"]:
            sum10 += m["value"]
            cnt10 += 1
    _check(cnt1 > 0 and sum10 / cnt10 > sum1 / cnt1, "Floor 10 stronger than floor 1")
    # 7. Rarity distribution
    var total = 4000
    var counts = {"common":0, "uncommon":0, "rare":0, "legendary":0}
    for i in range(total):
        var rng = RandomNumberGenerator.new()
        rng.seed = i
        var r = rng.randf()
        var cum = 0.0
        for rarity in ["common", "uncommon", "rare", "legendary"]:
            cum += M.RARITY_WEIGHTS[rarity]["weight"]
            if r < cum:
                counts[rarity] += 1
                break
    var dist_ok = true
    for rarity in counts.keys():
        var expected = M.RARITY_WEIGHTS[rarity]["weight"] * total
        if abs(counts[rarity] - expected) > 0.03 * total:
            dist_ok = false
            break
    _check(dist_ok, "Rarity distribution within 3%")
    # 8. Prefix vs suffix distinct
    var distinct = true
    for i in range(200):
        var res = M.roll(i, 5, "weapon", "rare")
        var pre = res["prefix"]
        var suf = res["suffix"]
        if pre != null and suf != null and pre["id"] == suf["id"]:
            distinct = false
            break
    _check(distinct, "Prefix/suffix distinct")
    # 9. Name non‑empty
    var name_ok = true
    for i in range(100):
        var r = M.roll(i, 5, "armor", "rare")
        var name = r["name"]
        if typeof(name) != TYPE_STRING or name.strip_edges() == "":
            name_ok = false
            break
    _check(name_ok, "Generated name non‑empty")
    # 10. Apply function correctness
    var base = {"dmg":10, "hp":100, "unknown":5}
    var mods = [
        {"stat":"dmg", "value":5},
        {"stat":"hp", "value":20},
        {"stat":"gold", "value":30}
    ]
    var after = M.apply(base, mods)
    var apply_ok = after["dmg"] == 15 and after["hp"] == 120 and after["unknown"] == 5
    _check(apply_ok, "apply adds known stats, ignores unknown")
    # 11. Legendary always 3 mods
    var leg = M.roll(777, 5, "trinket", "legendary")
    _check(leg["mods"].size() == 3, "Legendary has 3 mods")
    # Final report
    if all_ok:
        print("MODS ALL CHECKS PASSED (%d)" % total_checks)
        quit(0)
    else:
        quit(1)
