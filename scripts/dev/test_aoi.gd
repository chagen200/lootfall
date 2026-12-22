extends SceneTree
## Interest management + team model gate. Both modules are pure logic, so this runs
## with no scene tree and no network:
##   tools/Godot_v4.8-stable_win64_console.exe --headless --path . --script res://scripts/dev/test_aoi.gd
## Pass line: `AOI GATE PASSED`; quit(1) on any failure.

const AOI := preload("res://scripts/AOI.gd")
const Teams := preload("res://scripts/Teams.gd")

var _fails := 0
var _checks := 0


func _check(what: String, ok: bool) -> void:
	_checks += 1
	if ok:
		print("  ok   %s" % what)
	else:
		_fails += 1
		print("  FAIL %s" % what)


func _initialize() -> void:
	print("=== AOI + teams gate ===")
	_cell_math()
	_membership()
	_against_brute_force()
	_edges()
	_teams()
	print("=== %d checks, %d failed ===" % [_checks, _fails])
	if _fails == 0:
		print("AOI GATE PASSED")
		quit(0)
	else:
		quit(1)


# ---- grid -------------------------------------------------------------------

func _cell_math() -> void:
	_check("cell_of(0,0) is the origin cell", AOI.cell_of(Vector2(0, 0)) == Vector2i(0, 0))
	_check("cell_of(255.9,255.9) still origin", AOI.cell_of(Vector2(255.9, 255.9)) == Vector2i(0, 0))
	_check("cell_of(256,0) rolls to x=1", AOI.cell_of(Vector2(256, 0)) == Vector2i(1, 0))
	_check("cell_of(-1,-1) floors to (-1,-1)", AOI.cell_of(Vector2(-1, -1)) == Vector2i(-1, -1))
	_check("cell_of respects a custom cell size", AOI.cell_of(Vector2(100, 0), 64.0) == Vector2i(1, 0))
	var a := AOI.new(64.0)
	_check("custom cell size sticks", is_equal_approx(a.cell_size, 64.0))
	var b := AOI.new(1.0)
	_check("absurd cell size clamps up, not down", is_equal_approx(b.cell_size, AOI.MIN_CELL))


func _membership() -> void:
	var aoi := AOI.new()
	aoi.insert(7, Vector2(10, 10))
	_check("insert makes an id findable", aoi.has(7) and aoi.size() == 1)
	_check("insertion order does not matter for the cell", aoi.query(Vector2(10, 10), 1.0) == [7])
	aoi.insert(7, Vector2(600, 600))
	_check("moving an id keeps one copy of it", aoi.size() == 1)
	_check("the old cell no longer sees it", aoi.query(Vector2(10, 10), 1.0).is_empty())
	_check("the new cell does", aoi.query(Vector2(600, 600), 1.0) == [7])
	aoi.insert(8, Vector2(600, 610))
	_check("a second id lands in the same bucket", aoi.query(Vector2(600, 605), 20.0).size() == 2)
	aoi.erase(7)
	_check("erase removes it everywhere", not aoi.has(7) and aoi.size() == 1)
	_check("erase of an unknown id is a no-op", _quiet_erase(aoi, 999))
	aoi.clear()
	_check("clear empties the grid", aoi.size() == 0 and aoi.query(Vector2.ZERO, 5000.0).is_empty())


func _quiet_erase(aoi, id: int) -> bool:
	aoi.erase(id)
	return aoi.size() == 1


# ---- the only test that matters: grid answer == brute-force answer ----

func _against_brute_force() -> void:
	var aoi := AOI.new()
	var truth := {}          # id -> Vector2
	seed(1234)
	for i in 500:
		var p := Vector2(randf_range(-1500.0, 1500.0), randf_range(-1500.0, 1500.0))
		aoi.insert(i, p)
		truth[i] = p
	_check("500 ids indexed", aoi.size() == 500 and truth.size() == 500)

	var bad := 0
	for q in 40:
		var centre := Vector2(randf_range(-1600.0, 1600.0), randf_range(-1600.0, 1600.0))
		var radius := randf_range(1.0, 900.0)
		var got: Array = aoi.query(centre, radius)
		got.sort()
		var want: Array = []
		for id in truth.keys():
			if (truth[id] as Vector2).distance_to(centre) <= radius:
				want.append(id)
		want.sort()
		if got != want:
			bad += 1
	_check("40 random radius queries match brute force exactly (0 mismatches)", bad == 0)

	# duplicates are the classic grid bug: one id in two cells at once
	var seen := {}
	var dupe := false
	for id in aoi.query(Vector2.ZERO, 5000.0):
		if seen.has(id):
			dupe = true
		seen[id] = true
	_check("a huge query never returns an id twice", not dupe)

	var buf: Array = [999]               # proves query_into clears a dirty buffer
	aoi.query_into(Vector2.ZERO, 50.0, buf)
	_check("query_into reuses a buffer without leaking old contents", not buf.has(999))


func _edges() -> void:
	var aoi := AOI.new(256.0)
	aoi.insert(1, Vector2(0, 0))
	aoi.insert(2, Vector2(100, 0))
	aoi.insert(3, Vector2(101, 0))
	_check("an id exactly on the radius counts", aoi.query(Vector2.ZERO, 100.0).has(2))
	_check("an id a unit past it does not", not aoi.query(Vector2.ZERO, 100.0).has(3))
	_check("negative radius is the coarse cell pass", aoi.query(Vector2.ZERO, -1.0).size() == 3)
	_check("nearest picks the closest id", aoi.nearest(Vector2(99, 0), 200.0) == 2)
	_check("nearest returns -1 when nothing is in range", aoi.nearest(Vector2(4000, 4000), 10.0) == -1)
	var empty := AOI.new()
	_check("empty grid answers every query with nothing", empty.query(Vector2.ZERO, 1000.0).is_empty())
	_check("a huge radius is capped instead of hanging", AOI.new().cells_covering(Vector2.ZERO, 100000.0).size() <= AOI.MAX_CELLS)


# ---- teams -------------------------------------------------------------------

func _teams() -> void:
	var solo := Teams.assign([1, 2, 3, 4], Teams.SOLO_SIZE)
	_check("solo drop gives every crawler its own team", Teams.teams_in(solo) == 4)
	_check("two solo crawlers may hurt each other", Teams.can_hurt(solo[1], solo[2]))
	_check("a solo crawler cannot hurt itself", not Teams.can_hurt(solo[1], solo[1]))

	var squads := Teams.assign([1, 2, 3, 4, 5, 6, 7, 8], Teams.TEAM_SIZE)
	_check("eight crawlers fill two fireteams", Teams.teams_in(squads) == 2)
	_check("a fireteam shares a team id", teams_equal(squads, [1, 2, 3, 4]))
	_check("the fifth crawler starts the next team", squads[5] != squads[4])
	_check("teammates cannot hurt each other", not Teams.can_hurt(squads[1], squads[3]))
	_check("rivals can", Teams.can_hurt(squads[1], squads[5]))
	_check("an unplaced crawler is inviolate", not Teams.can_hurt(Teams.UNASSIGNED, squads[1]) and not Teams.can_hurt(squads[1], Teams.UNASSIGNED))
	_check("largest_team reports the fireteam size", Teams.largest_team(squads) == 4)

	var odd := Teams.assign([1, 2, 3, 4, 5, 6, 7], Teams.TEAM_SIZE)
	_check("a partial team of three stays together", Teams.teams_in(odd) == 2 and Teams.largest_team(odd) == 4)

	var mixed := Teams.assign([1, 2, 3], Teams.SOLO_SIZE)
	_check("team_of defaults to UNASSIGNED for a stranger", Teams.team_of(mixed, 99) == Teams.UNASSIGNED)

	_check("spoils take half of what was carried", Teams.spoils(100) == 50)
	_check("spoils round down, never up", Teams.spoils(99) == 49)
	_check("spoils of a broke crawler are zero", Teams.spoils(0) == 0 and Teams.spoils(-40) == 0)
	_check("spoils clamps a silly share", Teams.spoils(100, 2.0) == 100)
	_check("a rival's bounty is a quarter of their run XP", Teams.bounty_xp(800) == 200)


func teams_equal(roster: Dictionary, ids: Array) -> bool:
	var t := int(roster[ids[0]])
	for id in ids:
		if int(roster[id]) != t:
			return false
	return true
