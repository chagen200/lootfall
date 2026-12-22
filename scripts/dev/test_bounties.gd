extends SceneTree
## headless harness for the bounty board. run:
##   tools/Godot_v4.8-stable_win64_console.exe --headless --path . --script res://scripts/dev/test_bounties.gd

# preloaded, not looked up by class_name: --script runs skip the editor's class cache
const B := preload("res://scripts/Bounties.gd")

var _n := 0
var _bad := 0

func _check(ok: bool, label: String, detail: String = "") -> void:
	_n += 1
	if ok:
		print("ok   %s %s" % [label, detail])
	else:
		_bad += 1
		print("FAIL %s %s" % [label, detail])

func _initialize() -> void:
	_test_shape()
	_test_determinism()
	_test_depth_curve()
	_test_progress()
	_test_save_round_trip()
	if _bad == 0:
		print("BOUNTIES ALL CHECKS PASSED (%d)" % _n)
		quit(0)
	else:
		print("BOUNTIES FAILED (%d of %d)" % [_bad, _n])
		quit(1)

func _test_shape() -> void:
	_check(B.KINDS.size() >= 5, "kind pool >= 5", "(%d)" % B.KINDS.size())
	var b := B.board(7, 3)
	_check(b.size() == 3, "board has exactly 3 offers", "(%d)" % b.size())
	var kinds := {}
	for c in b:
		kinds[c.kind] = true
	_check(kinds.size() == 3, "no repeated kind on one board", "(%d distinct)" % kinds.size())
	var clean := true
	for c in b:
		if str(c.id) == "" or str(c.title) == "" or str(c.desc) == "":
			clean = false
		if int(c.target) < 1 or int(c.reward_gold) < 1 or int(c.reward_xp) < 1 or int(c.floor) != 3:
			clean = false
		if not B.KINDS.has(c.kind):
			clean = false
	_check(clean, "every offer is fully filled in")
	for k in B.KINDS:
		_check(B.target_for(k, 1) >= 1, "floor 1 target >= 1", "%s=%d" % [k, B.target_for(k, 1)])

func _test_determinism() -> void:
	var a := B.board(4242, 5)
	var b := B.board(4242, 5)
	_check(a == b, "same seed and floor give the same board")
	var floors_differ := B.board(4242, 5) != B.board(4242, 6)
	_check(floors_differ, "different floor rerolls the board")
	var seen := {}
	for s in 20:
		var key := ""
		for c in B.board(s, 4):
			key += str(c.kind) + ","
		seen[key] = true
	_check(seen.size() > 1, "20 seeds give more than one distinct board", "(%d variants)" % seen.size())

func _test_depth_curve() -> void:
	var all_higher := true
	for k in B.KINDS:
		var low := B.contract(k, 1)
		var high := B.contract(k, 10)
		if int(high.reward_gold) <= int(low.reward_gold) or int(high.reward_xp) <= int(low.reward_xp):
			all_higher = false
			print("     %s gold %d -> %d, xp %d -> %d" % [k, int(low.reward_gold), int(high.reward_gold), int(low.reward_xp), int(high.reward_xp)])
	# same kind, many seeds: the payout must still climb with depth
	var consistent := true
	for s in 20:
		for c in B.board(s, 10):
			var twin := B.contract(c.kind, 1)
			if int(c.reward_gold) <= int(twin.reward_gold):
				consistent = false
	_check(all_higher, "floor 10 pays more than floor 1 for every kind")
	_check(consistent, "floor 10 pays more across 20 seeds")
	_check(B.target_for("haul_gold", 10) > B.target_for("haul_gold", 1), "haul target deepens", "(%d -> %d)" % [B.target_for("haul_gold", 1), B.target_for("haul_gold", 10)])
	_check(B.pay_mult(10) > B.pay_mult(1), "pay_mult climbs", "(%.2f -> %.2f)" % [B.pay_mult(1), B.pay_mult(10)])

func _test_progress() -> void:
	var kill := B.contract("kill_count", 2)
	var board := B.Board.new(2, [kill])
	var target: int = int(kill.target)
	var early: Array = board.note("kill_count", target - 1)
	_check(early.is_empty() and not board.is_done(kill.id), "one kill short does not close it", "(%d/%d)" % [int(board.progress[kill.id]), target])
	var closed: Array = board.note("kill_count", 1)
	_check(closed.size() == 1 and board.is_done(kill.id), "exactly at target closes it")
	var extra: Array = board.note("kill_count", 5)
	_check(extra.is_empty(), "no double-close on extra kills")
	var pay: Dictionary = board.claim(kill.id)
	_check(int(pay.get("gold", 0)) == int(kill.reward_gold), "claim pays the listed gold", "(%dg)" % int(kill.reward_gold))
	var again: Dictionary = board.claim(kill.id)
	_check(again.is_empty(), "second claim pays nothing")

	# untouched run: a hit spoils it, and a spoiled run cannot be claimed
	var undamaged := B.contract("no_damage", 4)
	var nb := B.Board.new(4, [undamaged])
	nb.note("damage", 1)
	_check(nb.is_broken(undamaged.id), "a hit breaks the untouched contract")
	var spoiled: Array = nb.note("floor_clear", 1)
	_check(spoiled.is_empty() and not nb.is_done(undamaged.id), "a spoiled run never completes")
	_check(nb.claim(undamaged.id).is_empty(), "a spoiled run pays nothing")

	# a clean run closes on floor clear
	var cb := B.Board.new(4, [undamaged.duplicate(true)])
	var cleared: Array = cb.note("floor_clear", 1)
	_check(cleared.size() == 1 and cb.is_done(undamaged.id), "a clean floor closes it")

	# haul is a high-water mark: spending gold must not rewind progress
	var haul := B.contract("haul_gold", 2)
	var hb := B.Board.new(2, [haul])
	hb.note("haul_gold", 10)
	hb.note("haul_gold", 4)
	_check(int(hb.progress[haul.id]) == 10, "haul keeps the high-water mark", "(%d)" % int(hb.progress[haul.id]))

	# unknown ids and unpaid claims are refused
	var eb := B.Board.new(1, B.board(0, 1))
	_check(eb.claim("nope").is_empty(), "claim refuses an unknown id")
	var live: Dictionary = eb.contracts[0]
	_check(eb.claim(str(live.id)).is_empty(), "claim refuses an unfinished offer")

func _test_save_round_trip() -> void:
	var board := B.Board.new(6, B.board(9, 6))
	var first: Dictionary = board.contracts[0]
	board.note(str(first.kind), int(first.target))
	board.claim(str(first.id))
	var second: Dictionary = board.contracts[1]
	board.note("floor_clear", 1)
	board.note("damage", 1)
	var saved: Dictionary = board.to_dict()

	var restored := B.Board.new(1)
	restored.adopt(saved)
	_check(restored.to_dict() == saved, "save round-trip is lossless")
	_check(restored.is_done(str(first.id)), "completed offer survives a load")
	_check(restored.claimed.has(str(first.id)), "paid offer stays paid after a load")
	_check(restored.claim(str(first.id)).is_empty(), "a loaded-and-paid offer cannot be double-paid")
	_check(restored.floor_num == 6, "floor number survives a load", "(%d)" % restored.floor_num)
	_check(restored.contracts.size() == 3, "contract list comes back with the save")
