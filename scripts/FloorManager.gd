extends Node
## Per-floor generation + the descent gate.
## Exit opens ONLY on boss defeat OR a floor-specific special condition.

const FLOOR_MAX := 10      # public dive: floors 1-10
const PRESTIGE_MAX := 18   # prestige dive, once floor 10 falls

var floor_num: int = 1
var room_count: int = 0
var theme: String = Themes.DEFAULT
var boss_name: String = ""
var boss_defeated: bool = false
var special_exit_met: bool = false

## Themes.gd owns what a floor LOOKS like; this line only names the place.
const Themes := preload("res://scripts/Themes.gd")

## Floors that offer an alternate, harder "back door" to the next floor.
const SPECIAL_EXITS := {
	2: "quest_chain",
	5: "no_hit_boss",
	8: "speedrun_under_10",
}

## Arena half-width per floor: generous and open up top, claustrophobic with
## depth (Chase, 2026-12-22: "bigger floors and the floors get smaller the
## deeper"). Everything that places things on a floor - art, exits, the safe
## house, the spawn ring, the radar rim - scales off this one number.
static func arena_extent(floor_num: int) -> float:
	# Big floors (Chase, 2026-12-23): a floor is a hunt, not a room. Generous and
	# wide up top, still large at the bottom - the shrink is a mood, not a cage.
	# Deck size is the hunt (Chase, 2026-12-25: bigger floors, stairs and safe rooms
	# harder to find). 2400 up top, a slower shrink, never below 1500.
	return clampf(2400.0 - 80.0 * float(clampi(floor_num, 1, 11) - 1), 1500.0, 2400.0)

func generate_floor(n: int) -> void:
	floor_num = clampi(n, 1, PRESTIGE_MAX)
	room_count = 6 + int(round(1.4 * (floor_num - 1)))
	theme = Themes.for_floor(floor_num)
	boss_name = "Gatekeeper of Floor %d" % floor_num
	boss_defeated = false
	special_exit_met = false

func special_condition() -> String:
	return String(SPECIAL_EXITS.get(floor_num, ""))

func exit_open() -> bool:
	return boss_defeated or special_exit_met
