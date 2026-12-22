extends SceneTree

# preloaded, not looked up by class_name: --script runs skip the editor's class cache
const RANKS := preload("res://scripts/Ranks.gd")

var passed = 0
var failed = 0

func _report(cond: bool, msg: String) -> void:
    if cond:
        print("ok " + msg)
        passed += 1
    else:
        print("FAIL " + msg)
        failed += 1

func _initialize():
    # Ranks script loaded via class_name
    var abilities = RANKS.ABILITIES
    var ids = abilities.keys()
    # 16 abilities present
    _report(ids.size() == 16, "16 abilities present")
    # IDs unique
    var seen = {}
    var uniq = true
    for id in ids:
        if seen.has(id):
            uniq = false
            break
        seen[id] = true
    _report(uniq, "ids unique")
    # each ability has exactly 3 ranks and proper needs
    for id in ids:
        var ranks = abilities[id]["ranks"]
        _report(ranks.size() == 3, "%s has 3 ranks" % id)
        _report(ranks[0]["need"] == 0, "%s rank1 need 0" % id)
        _report(ranks[1]["need"] > ranks[0]["need"], "%s rank2 need > rank1" % id)
        _report(ranks[2]["need"] > ranks[1]["need"], "%s rank3 need > rank2" % id)
    # rank_for boundaries
    var test_vals = [0, 39, 40, 149, 150]
    var expected = [1, 1, 2, 2, 3]
    for i in test_vals.size():
        var rank = RANKS.rank_for(test_vals[i])
        _report(rank == expected[i], "rank_for %d -> %d" % [test_vals[i], expected[i]])
    # uses_to_next values
    _report(RANKS.uses_to_next(0) == 40, "uses_to_next 0 -> 40")
    _report(RANKS.uses_to_next(39) == 1, "uses_to_next 39 -> 1")
    _report(RANKS.uses_to_next(40) == 110, "uses_to_next 40 -> 110")
    _report(RANKS.uses_to_next(149) == 1, "uses_to_next 149 -> 1")
    _report(RANKS.uses_to_next(150) == 0, "uses_to_next 150 -> 0")
    # growth monotonic across ranks (numeric fields)
    for id in ids:
        var ranks = abilities[id]["ranks"]
        var dmg0 = ranks[0].get("dmg", 0)
        var dmg1 = ranks[1].get("dmg", 0)
        var dmg2 = ranks[2].get("dmg", 0)
        _report(dmg0 <= dmg1 and dmg1 <= dmg2, "%s dmg monotonic" % id)
        var cd0 = ranks[0].get("cd", 0)
        var cd1 = ranks[1].get("cd", 0)
        var cd2 = ranks[2].get("cd", 0)
        _report(cd0 <= cd1 and cd1 <= cd2, "%s cd monotonic" % id)
        var rad0 = ranks[0].get("radius", 0)
        var rad1 = ranks[1].get("radius", 0)
        var rad2 = ranks[2].get("radius", 0)
        _report(rad0 <= rad1 and rad1 <= rad2, "%s radius monotonic" % id)
    # growth_at returns correct tier data
    var sample_id = ids[0]
    var growth1 = RANKS.growth_at(sample_id, 1)
    var growth2 = abilities[sample_id]["ranks"][0]
    _report(growth1 == growth2, "growth_at %s rank1 correct" % sample_id)
    var growth3 = RANKS.growth_at(sample_id, 3)
    var growth3_ref = abilities[sample_id]["ranks"][2]
    _report(growth3 == growth3_ref, "growth_at %s rank3 correct" % sample_id)
    # maxed detection
    _report(RANKS.maxed(sample_id, 149) == false, "maxed before 150 false")
    _report(RANKS.maxed(sample_id, 150) == true, "maxed at 150 true")
    # RankTracker functionality
    var tracker = RANKS.RankTracker.new()
    var first = tracker.note_use(sample_id)
    _report(first["rank_before"] == 1 and first["rank_after"] == 1 and first["ranked_up"] == false, "first note_use no rank up")
    # advance to rank 2 (40 total uses)
    for i in range(38):
        tracker.note_use(sample_id)
    var up = tracker.note_use(sample_id) # 40th use
    _report(up["rank_before"] == 1 and up["rank_after"] == 2 and up["ranked_up"] == true, "rank up at 40")
    # unknown id handling
    var unk = tracker.note_use("unknown_ability")
    _report(unk["rank_before"] == -1 and unk["ranked_up"] == false, "unknown id refused")
    # serialization round‑trip
    var data = tracker.to_dict()
    var tracker2 = RANKS.RankTracker.from_dict(data)
    var data2 = tracker2.to_dict()
    _report(data == data2, "serialize round‑trip preserves data")

    var total = passed + failed
    if failed == 0:
        print("RANKS ALL CHECKS PASSED (%d)" % total)
        quit(0)
    else:
        print("RANKS %d CHECKS FAILED (%d)" % [failed, total])
        quit(1)
