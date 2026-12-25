extends Node
const Boot := preload("res://scripts/Boot.gd")
## THE SWITCHBOARD - live game rules the host flips mid-floor.
##
## Every mechanic knob is one number in one table: hero damage, damage taken,
## horde hp, mob speed, wave size, gold, xp, collapse rate - plus boolean flags
## (pvp today). Event presets are named bundles of those knobs, so an event
## night is one click, not ten fiddles. Authority mirrors Net's drop modes:
## the host owns the table, clients mirror whatever is pushed to them, and a
## solo run owns its own board.
##
## Adding a switch later is data, not surgery: append to KNOBS or FLAGS, give
## it a KNOB_LABELS entry, and the screen builds its row automatically.

signal rules_changed(table: Dictionary)

const MIN_V := 0.0
const MAX_V := 4.0

## knob -> neutral value. Multipliers only; booleans live in FLAGS.
const KNOBS := {
	"damage_dealt": 1.0,     # our steel into them
	"damage_taken": 1.0,     # their steel into us
	"enemy_hp": 1.0,         # wave hp multiplier at spawn
	"enemy_speed": 1.0,      # chase speed, live - existing mobs obey too
	"spawn_rate": 1.0,       # wave size multiplier
	"gold": 1.0,             # loot value
	"xp": 1.0,               # kill xp
	"collapse_rate": 1.0,    # clock drain speed
}
const FLAGS := {
	"pvp_on": false,         # team attack is OFF unless the host seats HUNTER GAMES
}

const KNOB_LABELS := {
	"damage_dealt": "HERO DAMAGE",
	"damage_taken": "DAMAGE TAKEN",
	"enemy_hp": "HORDE HP",
	"enemy_speed": "MOB SPEED",
	"spawn_rate": "WAVE SIZE",
	"gold": "GOLD VALUE",
	"xp": "KILL XP",
	"collapse_rate": "CLOCK RATE",
	"pvp_on": "PVP HUNTS",
}

## Event presets: applied over defaults. EVENT_ORDER is the UI row order.
const EVENTS := {
	"classic": {},
	"gold_rush": {"gold": 3.0, "xp": 2.0},
	"blood_moon": {"damage_taken": 2.0, "enemy_hp": 0.75},
	"speed_demons": {"enemy_speed": 1.6, "collapse_rate": 1.4},
	"horde_night": {"spawn_rate": 2.2, "enemy_hp": 0.8, "gold": 1.5},
	"glass_cannon": {"damage_taken": 3.0, "enemy_hp": 0.5},
	"snail_weekend": {"enemy_speed": 0.5, "collapse_rate": 0.5, "gold": 2.0},
	"truce": {"pvp_on": false},
	"hunter_games": {"pvp_on": true},
}
const EVENT_ORDER := ["classic", "gold_rush", "blood_moon", "speed_demons", "horde_night", "glass_cannon", "snail_weekend", "truce", "hunter_games"]
const EVENT_BLURBS := {
	"classic": "the game as shipped",
	"gold_rush": "everything pays triple-ish",
	"blood_moon": "they hit twice as hard, die a little easier",
	"speed_demons": "fast mobs, faster clock",
	"horde_night": "more bodies, softer bodies, richer pockets",
	"glass_cannon": "everybody one-shots everybody",
	"snail_weekend": "slow motion, fat purses",
	"truce": "no hunter games - just the crawl (the shipped default)",
	"hunter_games": "blades out between rival teams - every crawler for themselves",
}

var values := {}
var event := "classic"

func _ready() -> void:
	if Boot.skipped("Rules"):
		return
	reset_board(false)          # neutral board, nothing pushed at boot

static func defaults() -> Dictionary:
	var d := {}
	for k in KNOBS:
		d[k] = KNOBS[k]
	for k in FLAGS:
		d[k] = FLAGS[k]
	return d

## Wipe the board back to neutral. push=false keeps it quiet (boot, tests).
func reset_board(push := true) -> void:
	values = defaults()
	event = "classic"
	if push:
		_broadcast()
	rules_changed.emit(values.duplicate(true))

## Current multiplier for a knob; neutral when unset, skipped or out of tree.
func mult(knob: String) -> float:
	var v := float(values.get(knob, KNOBS.get(knob, 1.0)))
	return clampf(v, MIN_V, MAX_V)

func flag(knob: String) -> bool:
	return bool(values.get(knob, FLAGS.get(knob, true)))

func set_knob(knob: String, v: float, push := true) -> void:
	if not KNOBS.has(knob):
		return
	values[knob] = clampf(v, MIN_V, MAX_V)
	if push:
		_broadcast()
	rules_changed.emit(values.duplicate(true))

## Nudge a knob by a step (the screen's left/right verbs).
func bump(knob: String, step: float) -> void:
	set_knob(knob, mult(knob) + step)

func set_flag(knob: String, v: bool, push := true) -> void:
	if not FLAGS.has(knob):
		return
	values[knob] = v
	if push:
		_broadcast()
	rules_changed.emit(values.duplicate(true))

func toggle_flag(knob: String) -> void:
	set_flag(knob, not flag(knob))

## Apply a named event preset over the defaults. Returns false for unknowns.
func apply_event(name: String, push := true) -> bool:
	if not EVENTS.has(name):
		return false
	values = defaults()
	var over: Dictionary = EVENTS[name]
	for k in over:
		if KNOBS.has(k):
			values[k] = clampf(float(over[k]), MIN_V, MAX_V)
		elif FLAGS.has(k):
			values[k] = bool(over[k])
	event = name
	if push:
		_broadcast()
	rules_changed.emit(values.duplicate(true))
	return true

## One line describing every knob that is not neutral - HUD/banner text.
func summary() -> String:
	var parts := []
	for k in KNOBS:
		if not is_equal_approx(mult(k), float(KNOBS[k])):
			parts.append("%s x%.2f" % [String(KNOB_LABELS.get(k, k)), mult(k)])
	for k in FLAGS:
		if flag(k) != bool(FLAGS[k]):
			parts.append("%s %s" % [String(KNOB_LABELS.get(k, k)), "ON" if flag(k) else "OFF"])
	return ", ".join(parts)

## True while the board differs from shipped-classic (banner decoration).
func is_deviant() -> bool:
	return event != "classic" or summary() != ""

# ---- wire: host owns the board, clients mirror -------------------------------

func _broadcast() -> void:
	if Net.mode != "host":
		return
	if Net.peers.size() > 1:
		recv_rules.rpc(values.duplicate(true))

@rpc("authority", "call_remote", "reliable")
func recv_rules(table: Dictionary) -> void:
	if Net.mode != "client":
		return
	values = table
	event = "custom"
	rules_changed.emit(values)

## Who may edit the board: anyone but a client. In a solo run the player IS
## the host of their own floor - editing there is just turning your own knobs.
func may_edit() -> bool:
	return Net.mode != "client"