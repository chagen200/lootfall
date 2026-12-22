extends Node2D
## Entry point. Builds the game scene normally, or runs a headless self-test:
##   godot --headless --path <dir> -- --selftest
## Slice loop: waves of easy trash -> kill count -> the floor Gatekeeper (boss)
## unlocks the exit -> E descends. R restarts after death.

const FLOOR_SCRIPT := preload("res://scripts/FloorManager.gd")
const CLOCK_SCRIPT := preload("res://scripts/CollapseClock.gd")
const PLAYER_SCRIPT := preload("res://scripts/Player.gd")
const ENEMY_SCRIPT := preload("res://scripts/Enemy.gd")
const HUD_SCRIPT := preload("res://scripts/HUD.gd")
const LOOT_SCRIPT := preload("res://scripts/Loot.gd")
const Defs := preload("res://scripts/Defs.gd")
const INTAKE_SCRIPT := preload("res://scripts/Intake.gd")

const WAVE_INTERVAL := 15.0
const WAVE_SIZE := 3
const MAX_ALIVE := 14
const FLOOR_MAX := 10

var fm
var clock
var player
var hud
var kills := 0
var kills_for_boss := 10
var carried := 0
var race_id := "human"
var class_id := "wretch"

var _wave_t := 0.0
var _dead := false
var _boss_spawned := false
var _shot_path := ""
var _pick := ""
var _intake

func _ready() -> void:
    var args := OS.get_cmdline_user_args()
    if args.has("--selftest") or args.has("selftest"):
        _selftest()
        get_tree().quit()
        return
    for a in args:
        var s := String(a)
        if s.begins_with("--shot="):
            _shot_path = s.substr(7)
        elif s.begins_with("--pick="):
            _pick = s.substr(7)
    if _pick != "":
        var parts := _pick.split(",")
        race_id = parts[0]
        if parts.size() > 1:
            class_id = parts[1]
        _build_scene()
        if _shot_path != "":
            _capture_after(0.9)
    else:
        _show_intake()

## Front door: nobody enters the dungeon without picking who they are.
func _show_intake() -> void:
    _intake = INTAKE_SCRIPT.new()
    _intake.name = "Intake"
    add_child(_intake)
    _intake.started.connect(_on_intake_started)
    if _shot_path != "":
        _capture_after(0.8)

func _on_intake_started(r: String, c: String) -> void:
    race_id = r
    class_id = c
    _intake = null
    _build_scene()
    if _shot_path != "":
        _capture_after(0.9)

func _build_scene() -> void:
    GameState.load_game()
    _build_background()

    fm = FLOOR_SCRIPT.new()
    fm.name = "FloorManager"
    add_child(fm)
    fm.generate_floor(1)

    clock = CLOCK_SCRIPT.new()
    clock.name = "Clock"
    add_child(clock)
    clock.start(60.0 * 20.0)

    player = PLAYER_SCRIPT.new()
    player.name = "Player"
    add_child(player)
    player.global_position = Vector2.ZERO
    Defs.build_player(player, race_id, class_id)
    player.snapshot_base()
    player.died.connect(_on_player_died)
    player.health_changed.connect(_on_health_changed)

    hud = HUD_SCRIPT.new()
    hud.name = "HUD"
    add_child(hud)
    hud.clock = clock
    hud.floor_mgr = fm
    hud.player = player
    hud.build = "%s %s" % [String(Defs.race(race_id)["name"]), String(Defs.hero_class(class_id)["name"])]
    hud.kills_goal = kills_for_boss
    hud.carried = carried
    hud.ranks = _rank_line()
    hud.show_message("FLOOR 1 - clear %d, then kill the Gatekeeper" % kills_for_boss, 3.5)

    _spawn_wave(4)

func _capture_after(sec: float) -> void:
    await get_tree().create_timer(sec).timeout
    await RenderingServer.frame_post_draw
    var img := get_viewport().get_texture().get_image()
    img.save_png(_shot_path)
    print("SHOT ", _shot_path)
    get_tree().quit()

class FloorGrid extends Node2D:
    const TILE := 64.0
    const EXTENT := 1100.0

    func _draw() -> void:
        var c := Color(0.115, 0.115, 0.145)
        var x := -EXTENT
        while x <= EXTENT:
            draw_line(Vector2(x, -EXTENT), Vector2(x, EXTENT), c, 1.0)
            x += TILE
        var y := -EXTENT
        while y <= EXTENT:
            draw_line(Vector2(-EXTENT, y), Vector2(EXTENT, y), c, 1.0)
            y += TILE
        draw_rect(Rect2(-EXTENT, -EXTENT, EXTENT * 2.0, EXTENT * 2.0), Color(0.42, 0.36, 0.22, 0.55), false, 4.0)

func _build_background() -> void:
    var bg := ColorRect.new()
    bg.color = Color(0.07, 0.07, 0.09)
    bg.size = Vector2(6000, 6000)
    bg.position = Vector2(-3000, -3000)
    bg.z_index = -20
    add_child(bg)
    var grid := FloorGrid.new()
    grid.z_index = -15
    add_child(grid)
    var rng := RandomNumberGenerator.new()
    rng.seed = 1337
    for i in range(30):
        var p := ColorRect.new()
        var s := rng.randf_range(40.0, 100.0)
        p.size = Vector2(s, s)
        p.position = Vector2(rng.randf_range(-950.0, 950.0), rng.randf_range(-650.0, 650.0))
        p.color = Color(0.11, 0.11, 0.14)
        p.z_index = -10
        add_child(p)

func _process(delta: float) -> void:
    if _dead or not is_instance_valid(player):
        return
    if clock and clock.time_left <= 0.0:
        _on_player_died()
        return
    _wave_t += delta
    if _wave_t >= WAVE_INTERVAL:
        _wave_t = 0.0
        if get_tree().get_nodes_in_group("enemies").size() < MAX_ALIVE:
            _spawn_wave(WAVE_SIZE)
    if kills >= kills_for_boss and not _boss_spawned and not fm.boss_defeated:
        _boss_spawned = true
        if is_instance_valid(hud):
            hud.show_message("THE GATEKEEPER AWAKENS", 3.0)
        _spawn_boss()

func _spawn_wave(n: int) -> Array:
    var out: Array = []
    var origin := Vector2.ZERO
    if is_instance_valid(player):
        origin = player.global_position
    for i in range(n):
        var e := ENEMY_SCRIPT.new()
        add_child(e)
        var ang := randf() * TAU
        e.global_position = origin + Vector2(cos(ang), sin(ang)) * randf_range(330.0, 470.0)
        e.died.connect(_on_enemy_died.bind(e))
        out.append(e)
    return out

func _spawn_boss():
    var b := ENEMY_SCRIPT.new()
    b.is_boss = true
    b.max_health = 320
    b.health = 320
    b.hit_radius = 30.0
    b.speed = 66.0
    b.touch_damage = 16
    b.knockback = 160.0
    add_child(b)
    var origin := Vector2.ZERO
    if is_instance_valid(player):
        origin = player.global_position
    b.global_position = origin + Vector2(0, -280)
    b.died.connect(_on_enemy_died.bind(b))
    if is_instance_valid(hud):
        hud.boss = b
    b.died.connect(_on_boss_died.bind(b))
    return b

func _on_enemy_died(e: Node) -> void:
    if not is_instance_valid(e) or e.is_boss:
        return
    kills += 1
    _drop_loot(e.global_position, _loot_value(false))
    _on_kill_traits(e.global_position)
    _award_xp(2 if e.is_boss else 1)
    if is_instance_valid(hud):
        hud.kills = kills

## Race hooks that fire on every kill: Blood Pact, Spore Burst.
## Kills feed the rank ladders; a rank-up gets a fanfare and a HUD refresh.
func _award_xp(n: int) -> void:
    if not is_instance_valid(player):
        return
    if player.add_xp(n):
        var rk: int = player.race_rank
        if is_instance_valid(hud):
            hud.show_message("%s %s  |  %s %s" % [
                String(Defs.rank_info(player.race_id)["name"]), Defs.roman(rk),
                String(Defs.rank_info(player.class_id)["name"]), Defs.roman(rk)], 2.6)
            hud.ranks = _rank_line()
        if is_instance_valid(player):
            player._shake = maxf(player._shake, 0.35)

func _rank_line() -> String:
    if not is_instance_valid(player):
        return ""
    return "%s %s  %s %s  (%d)" % [
        String(Defs.rank_info(player.race_id)["name"]), Defs.roman(player.race_rank),
        String(Defs.rank_info(player.class_id)["name"]), Defs.roman(player.class_rank),
        player.xp]

func _on_kill_traits(pos: Vector2) -> void:
    if not is_instance_valid(player):
        return
    if player.heal_on_kill > 0:
        player.heal(player.heal_on_kill)
    if player.race_burst > 0.0:
        for e in get_tree().get_nodes_in_group("enemies"):
            if is_instance_valid(e) and e.health > 0 and e.global_position.distance_to(pos) <= 110.0:
                e.take_damage(int(player.race_burst), pos)

func _on_boss_died(b: Node) -> void:
    kills += 1
    var bpos := Vector2.ZERO
    if is_instance_valid(b):
        bpos = b.global_position
    _drop_loot(bpos, _loot_value(true))
    if is_instance_valid(hud):
        hud.boss = null
        hud.kills = kills
        hud.show_message("EXIT OPEN - press E to descend", 5.0)
    if is_instance_valid(fm):
        fm.boss_defeated = true
    Achievements.unlock("boss_hunter")

func _on_health_changed(_cur: int, _maximum: int) -> void:
    pass

func _on_player_died() -> void:
    if _dead:
        return
    if is_instance_valid(player) and player.revives > 0:
        player.revives -= 1
        player.revive(0.45)
        if is_instance_valid(hud):
            hud.show_message("NINE LIVES - you claw back up!", 2.5)
        return
    _dead = true
    var lost := carried
    carried = 0
    Achievements.unlock("you_have_died")
    GameState.save_game()
    if is_instance_valid(hud):
        hud.carried = 0
        if lost > 0:
            hud.show_message("YOU DIED - %d carried gold lost. R to run it back" % lost, 9999.0)
        else:
            hud.show_message("YOU DIED - press R to run it back", 9999.0)

func _unhandled_input(event: InputEvent) -> void:
    if not (event is InputEventKey) or not event.pressed or event.echo:
        return
    var k: int = (event as InputEventKey).physical_keycode
    if k == KEY_R and _dead:
        get_tree().reload_current_scene()
    elif k == KEY_E and not _dead:
        _try_extract()
    elif k == KEY_Q and not _dead:
        _try_descend()

func _try_descend() -> void:
    if not is_instance_valid(fm) or not fm.exit_open():
        if is_instance_valid(hud):
            hud.show_message("The exit is sealed - kill the Gatekeeper", 2.5)
        return
    _collect_all_loot()
    var next: int = int(fm.floor_num) + 1
    if next > FLOOR_MAX:
        if is_instance_valid(hud):
            hud.show_message("FLOOR 10 CLEARED - you win (for now). R to run it back.", 9999.0)
        _dead = true
        return
    for e in get_tree().get_nodes_in_group("enemies"):
        e.queue_free()
    fm.generate_floor(next)
    fm.boss_defeated = false
    kills = 0
    _boss_spawned = false
    _wave_t = 0.0
    GameState.floors_cleared += 1
    GameState.best_floor = maxi(GameState.best_floor, next)
    GameState.save_game()
    if clock:
        clock.start(60.0 * 20.0)
    if is_instance_valid(player):
        player.global_position = Vector2.ZERO
        player.health = player.max_health
        player.health_changed.emit(player.health, player.max_health)
    if is_instance_valid(hud):
        hud.kills = 0
        hud.floor_mgr = fm
        hud.boss = null
        hud.carried = carried
        hud.show_message("FLOOR %d - clear %d, then kill the Gatekeeper (carried %dg, Q descends)" % [next, kills_for_boss, carried], 3.5)
    _spawn_wave(4)

# ------------------------------------------------------- loot + extraction
func _loot_value(boss: bool) -> int:
    var f := 1
    if is_instance_valid(fm):
        f = int(fm.floor_num)
    if boss:
        return 25 * f
    return randi_range(1, 3) * f

func _spawn_pickup(pos: Vector2, value: int):
    var l = LOOT_SCRIPT.new()
    l.value = value
    add_child(l)
    l.global_position = pos + Vector2(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0))
    l.collected.connect(_on_loot_collected)
    return l

func _drop_loot(pos: Vector2, value: int) -> void:
    var mult := 1.0
    if is_instance_valid(player):
        mult = player.gold_mult
    _spawn_pickup(pos, maxi(1, int(round(float(value) * mult))))

func _on_loot_collected(v: int) -> void:
    carried += v
    if is_instance_valid(hud):
        hud.carried = carried

## Sweep every loose pouch into carried (collect() is idempotent per pouch).
func _collect_all_loot() -> void:
    for l in get_tree().get_nodes_in_group("loot"):
        if is_instance_valid(l) and l.has_method("collect"):
            l.collect()

## Bank carried gold at the open exit. Returns true when it succeeded.
func _try_extract() -> bool:
    if not is_instance_valid(fm) or not fm.exit_open():
        if is_instance_valid(hud):
            hud.show_message("The exit is sealed - kill the Gatekeeper", 2.5)
        return false
    _collect_all_loot()
    var banked := carried
    GameState.credits += banked
    GameState.floors_cleared += 1
    GameState.best_floor = maxi(GameState.best_floor, int(fm.floor_num))
    carried = 0
    GameState.save_game()
    _dead = true
    if is_instance_valid(hud):
        hud.carried = 0
        hud.boss = null
        hud.show_message("EXTRACTED - banked %d gold (total %d). R to run it back" % [banked, GameState.credits], 9999.0)
    return true

# ---------------------------------------------------------------- self-test
func _selftest() -> void:
    print("=== THE DESCENT selftest ===")
    GameState.reset()

    fm = FLOOR_SCRIPT.new()
    add_child(fm)
    fm.generate_floor(1)
    var r1: int = int(fm.room_count)
    fm.generate_floor(10)
    var r10: int = int(fm.room_count)
    print("rooms F1=%d F10=%d (expect 6 and 19)" % [r1, r10])

    fm.generate_floor(3)
    print("F3 exit open before boss: %s (expect false)" % fm.exit_open())
    fm.boss_defeated = true
    print("F3 exit open after boss:  %s (expect true)" % fm.exit_open())
    fm.generate_floor(2)
    print("F2 special cond: '%s'" % fm.special_condition())
    fm.special_exit_met = true
    print("F2 exit via back door:    %s (expect true)" % fm.exit_open())

    Achievements.unlock("first_steps")
    Achievements.unlock("boss_hunter")
    Achievements.unlock("first_steps")
    print("AP=%d count=%d (expect 25, 2)" % [GameState.achievement_points, Achievements.count()])

    clock = CLOCK_SCRIPT.new()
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

    # --- combat slice (top-down arcade action) ---
    var p := PLAYER_SCRIPT.new()
    add_child(p)
    p.use_mouse_aim = false
    p.global_position = Vector2.ZERO
    p.weapon_family = "sword"
    p.facing = Vector2.RIGHT

    var e := ENEMY_SCRIPT.new()
    add_child(e)
    e.global_position = Vector2(30, 0)
    print("in-front hit: %s (expect true)" % p.attack_hits(e.global_position, e.hit_radius))
    e.global_position = Vector2(-40, 0)
    print("behind hit:   %s (expect false)" % p.attack_hits(e.global_position, e.hit_radius))

    e.global_position = Vector2(30, 0)
    var hp0 := e.health
    var hits: int = p.attack()
    print("sword hit count: %d  enemy hp %d->%d (expect 1, 30->18)" % [hits, hp0, e.health])
    p._attack_cd = 0.0
    p.attack()
    p._attack_cd = 0.0
    p.attack()
    print("enemy dead: %s hp=%d (expect true hp=0)" % [e.health == 0, e.health])

    var d: bool = p.dash()
    print("dash ok: %s invuln: %s (expect true true)" % [d, p.invuln])
    print("gun reaches 200px: %s (expect true)" % _gun_reach_test())

    # --- enemy AI: chase + contact damage ---
    var p2 := PLAYER_SCRIPT.new()
    add_child(p2)
    p2.use_mouse_aim = false
    p2.global_position = Vector2.ZERO
    p2.health = 100
    var e2 := ENEMY_SCRIPT.new()
    add_child(e2)
    e2.global_position = Vector2(200, 0)
    e2._target = p2
    var cd: Vector2 = e2.chase_dir()
    print("enemy chases left: %s (expect true)" % (cd.x < -0.9))
    e2.global_position = Vector2(10, 0)
    var touched: bool = e2._try_touch()
    print("contact damage: hit=%s hp=%d (expect true 92)" % [touched, p2.health])

    # --- waves spawn ---
    var before := get_tree().get_nodes_in_group("enemies").size()
    _spawn_wave(3)
    var added := get_tree().get_nodes_in_group("enemies").size() - before
    print("wave spawn: +%d (expect 3)" % added)

    var k0 := kills
    var w: Array = _spawn_wave(1)
    w[0].take_damage(9999, Vector2(900, 900))
    print("kill counter: %d->%d (expect +1)" % [k0, kills])

    # --- boss gates the exit ---
    fm.generate_floor(3)
    var boss = _spawn_boss()
    print("boss gate before: %s (expect false)" % fm.exit_open())
    boss.take_damage(9999, Vector2(500, 500))
    print("boss gate after:  %s (expect true)" % fm.exit_open())

    # --- loot + extraction economy ---
    fm.generate_floor(1)
    var lv1 := _loot_value(false)
    fm.generate_floor(6)
    var lv6 := _loot_value(false)
    print("loot scales with depth: F1=%d F6=%d deeper=%s (expect true)" % [lv1, lv6, lv6 > lv1])

    fm.generate_floor(2)
    var le := ENEMY_SCRIPT.new()
    add_child(le)
    le.global_position = Vector2(120, 0)
    le.died.connect(_on_enemy_died.bind(le))
    var lb := get_tree().get_nodes_in_group("loot").size()
    le.take_damage(9999, Vector2(900, 900))
    print("enemy drops loot: +%d (expect 1)" % (get_tree().get_nodes_in_group("loot").size() - lb))

    carried = 0
    var pick = _spawn_pickup(Vector2(5, 5), 7)
    pick.collect()
    print("pickup -> carried: %d (expect 7)" % carried)

    _collect_all_loot()
    fm.boss_defeated = true
    carried = 40
    var c0 := GameState.credits
    var did := _try_extract()
    print("extract banks: did=%s credits %d->%d carried=%d (expect true +40 0)" % [did, c0, GameState.credits, carried])

    _dead = false
    carried = 55
    _on_player_died()
    print("death loses carried: %d (expect 0)" % carried)

    # --- race + class builds (Intake data) ---
    print("roster: %d races, %d classes (expect 6, 5)" % [Defs.race_ids().size(), Defs.class_ids().size()])
    var bp := PLAYER_SCRIPT.new()
    add_child(bp)
    Defs.build_player(bp, "human", "wretch")
    print("human wretch: hp=%d spd=%.0f sword=%.2f (expect 100 240 1.00)" % [
        bp.max_health, bp.speed, float(bp.weapon_mult["sword"])])
    Defs.build_player(bp, "automaton", "warden")
    print("automaton warden: hp=%d spd=%.0f taken=%.2f sword=%.2f (expect 130 216 0.85 1.25)" % [
        bp.max_health, bp.speed, bp.dmg_taken_mult, float(bp.weapon_mult["sword"])])
    bp.health = bp.max_health
    bp.invuln = false
    bp.take_damage(20)
    print("automaton 20dmg -> hp=%d (expect 113)" % bp.health)
    bp.health = 0
    bp.revive(0.45)
    print("nine lives revive -> hp=%d of %d (expect 59 of 130 = 45%% )" % [bp.health, bp.max_health])
    bp.health = 50
    bp.heal(10)
    print("heal +10 -> hp=%d (expect 60)" % bp.health)
    Defs.build_player(bp, "goblin", "gunner")
    bp.health = bp.max_health
    bp.invuln = false
    bp.global_position = Vector2.ZERO
    bp.facing = Vector2.RIGHT
    bp._attack_cd = 0.0
    var ge := ENEMY_SCRIPT.new()
    add_child(ge)
    ge.global_position = Vector2(180, 0)
    bp.attack()
    print("gunner goblin gun 180px: hp 30->%d (expect <30)" % ge.health)

    # --- rank ladders ---
    Defs.build_player(bp, "vampire", "ravager")
    bp.snapshot_base()
    var e_hp: int = bp.max_health
    var e_dmg: float = bp.dmg_mult
    print("vampire ravager base: hp=%d sword=%.2f hok=%d cd=%.2f (expect 60 1.45 3 1.00)" % [
        e_hp, float(bp.weapon_mult["sword"]), bp.heal_on_kill, bp.cooldown_mult])
    var ranked: bool = bp.add_xp(8)
    print("rank@8xp: %s r%d (expect true 2)" % [ranked, bp.race_rank])
    print("vampire II: +hp=%d hok=%d (expect +4 5)" % [bp.max_health - e_hp, bp.heal_on_kill])
    bp.add_xp(999)
    print("rank cap: %d (expect 5)" % bp.race_rank)
    print("rank5 deltas: +hp=%d dmg=%.2f cd=%.2f (expect +16 1.40 0.72)" % [
        bp.max_health - e_hp, bp.dmg_mult, bp.cooldown_mult])
    print("roman 4 = %s (expect IV)  rank_progress(20)=%s" % [Defs.roman(4), Defs.rank_progress(20)])
    Defs.build_player(bp, "catfolk", "warden")
    bp.snapshot_base()
    var r0: int = bp.revives
    bp.add_xp(20)
    print("catfolk III revives: %d -> %d (expect +1 at rank 3)" % [r0, bp.revives])

    GameState.reset()
    GameState.save_game()
    print("=== selftest done ===")

func _gun_reach_test() -> bool:
    var g := PLAYER_SCRIPT.new()
    add_child(g)
    g.use_mouse_aim = false
    g.weapon_family = "gun"
    g.facing = Vector2.RIGHT
    var r: bool = g.attack_hits(Vector2(200, 0), 14.0)
    g.queue_free()
    return r
