extends Node2D
## Entry point. Builds the game scene normally, or runs a headless self-test
## with:  godot --headless -- --selftest

const FLOOR_SCRIPT := preload("res://scripts/FloorManager.gd")
const CLOCK_SCRIPT := preload("res://scripts/CollapseClock.gd")
const PLAYER_SCRIPT := preload("res://scripts/Player.gd")
const ENEMY_SCRIPT := preload("res://scripts/Enemy.gd")
const HUD_SCRIPT := preload("res://scripts/HUD.gd")

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--selftest") or args.has("selftest"):
		_selftest()
		get_tree().quit()
		return
	_build_scene()

func _build_scene() -> void:
	GameState.load_game()

	var fm := FLOOR_SCRIPT.new()
	fm.name = "FloorManager"
	add_child(fm)
	fm.generate_floor(1)

	var clock := CLOCK_SCRIPT.new()
	clock.name = "Clock"
	add_child(clock)
	clock.start(60.0 * 20.0)

	var player := PLAYER_SCRIPT.new()
	player.name = "Player"
	add_child(player)

	var hud := HUD_SCRIPT.new()
	hud.name = "HUD"
	add_child(hud)
	hud.clock = clock
	hud.floor_mgr = fm

func _selftest() -> void:
	print("=== THE DESCENT selftest ===")
	GameState.reset()

	var fm := FLOOR_SCRIPT.new()
	add_child(fm)
	fm.generate_floor(1)
	var r1 := fm.room_count
	fm.generate_floor(10)
	var r10 := fm.room_count
	print("rooms F1=%d F10=%d (expect 6 and 19)" % [r1, r10])

	fm.generate_floor(3)
	print("F3 exit open before boss: %s (expect false)" % fm.exit_open())
	fm.boss_defeated = true
	print("F3 exit open after boss:  %s (expect true)" % fm.exit_open())
	fm.generate_floor(2)
	print("F2 special cond: '%s'" % fm.special_condition())
	fm.special_exit_met = true
	print("F2 exit via back door:    %s (expect true)" % fm.exit_open())

	var ap0 := GameState.achievement_points
	Achievements.unlock("first_steps")
	Achievements.unlock("boss_hunter")
	Achievements.unlock("first_steps")  # duplicate should no-op
	print("AP=%d count=%d (expect 25, 2)" % [GameState.achievement_points, Achievements.count()])

	var clock := CLOCK_SCRIPT.new()
	add_child(clock)
	clock.start(100.0)
	clock.add_time(50.0)
	print("clock after +50: %.0f (expect 150)" % clock.time_left)

	GameState.credits = 1234
	GameState.power_budget = 1.1
	GameState.save_game()
	GameState.reset()
	var ok := GameState.load_game()
	print("save/load: %s credits=%d pb=%.2f (expect true 1234 1.10)" % [ok, GameState.credits, GameState.power_budget])

	# --- combat slice (decided model: top-down arcade action) ---
	var p := PLAYER_SCRIPT.new()
	add_child(p)
	p.global_position = Vector2.ZERO
	p.weapon_family = "sword"
	p.facing = Vector2.RIGHT

	var e := ENEMY_SCRIPT.new()
	add_child(e)
	e.global_position = Vector2(30, 0)  # in front, inside sword range 46
	print("in-front hit: %s (expect true)" % p.attack_hits(e.global_position, e.hit_radius))
	e.global_position = Vector2(-40, 0)  # behind the facing
	print("behind hit:   %s (expect false)" % p.attack_hits(e.global_position, e.hit_radius))

	e.global_position = Vector2(30, 0)
	var hp0 := e.health
	var hits: int = p.attack()
	print("sword hit count: %d  enemy hp %d->%d (expect 1, 30->18)" % [hits, hp0, e.health])
	p._attack_cd = 0.0; p.attack()
	p._attack_cd = 0.0; p.attack()
	print("enemy dead: %s hp=%d (expect true hp=0)" % [e.health == 0, e.health])

	var d: bool = p.dash()
	print("dash ok: %s invuln: %s (expect true true)" % [d, p.invuln])
	print("gun reaches 200px: %s (expect true)" % _gun_reach_test())

	print("=== selftest done ===")

func _gun_reach_test() -> bool:
	var g := PLAYER_SCRIPT.new()
	add_child(g)
	g.weapon_family = "gun"
	g.facing = Vector2.RIGHT
	var r: bool = g.attack_hits(Vector2(200, 0), 14.0)
	g.queue_free()
	return r
