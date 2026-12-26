extends CharacterBody2D
const FLOOR_ART_SCRIPT := preload("res://scripts/FloorArt.gd")
const WALL_LOOK := 84.0       # how far ahead a mob checks for a wall before steering
## Trash enemy: chases the player, touches for damage, takes knockback, dies.
## Deliberately EASY (gradient: only elites, bosses and other players threaten).
## Lives in the "enemies" group so the player's attack resolves against it.

signal died

var max_health := 30
var health := 30
var hit_radius := 14.0
var knockback := 260.0
var speed := 86.0
var touch_damage := 8
var touch_range := 24.0
const BITE_WIND := 0.34      # visible wind-up before a chaser's contact bite lands
var touch_cd := 0.75
var is_boss := false
var stun_time := 0.0

# ---- elites: tougher, tinted variants that pay out ----
var elite := false
var kind := "wretch"
## Optional art override: "" draws `kind`'s sheet, anything else is a sheet name
## under assets/sprites/enemy/. Colour is a costume, never a stat.
var skin := ""
var elite_mod := ""
var bite_mark := false  # teeth finished it? The Mimic race pays double
var _anim := 0.0
var _dbg_once := false
## idle clock: a mob standing still still breathes (and a mimic chomps its lid)
var _idle := 0.0
## per-archetype draw scale so a 48px sheet matches the old vector silhouettes
const MOB_SCALE := {"wretch": 1.32, "skitter": 1.28, "brute": 1.55,
    "crawler": 1.24, "cultist": 1.34, "sentinel": 1.58,
    # local rd-flow-64 skins (64px cells, 1 frame): same tier, different face
    "husk": 1.32, "mimic": 1.34, "mimic_gold": 1.34, "mimic_iron": 1.34,
    "mimic_cursed": 1.34, "hound": 1.30, "sporeling": 1.14,
    "wisp": 1.40, "golem": 1.56,
    # wave 2 (silhouettes until sheets land): ghoul/revenant wear their tier's
    # stats; bat/rat are fast; ogre is the heavy one
    "ghoul": 1.30, "revenant": 1.38, "bat": 1.26, "rat": 1.20, "ogre": 1.62,
    # wave 3: real 4x4 sheets landed 12-24. thrall/skeleton walk the wretch
    # line, spider/imp dart, troll/sludge commit, acolyte/hag cast
    "thrall": 1.30, "skeleton": 1.36, "spider": 1.12, "imp": 1.22,
    "troll": 1.60, "sludge": 1.48, "acolyte": 1.34, "hag": 1.36}
## A mimic sleeps disguised as an ordinary chest and only drops the act when the
## hero gets close or hits it — the prop art and the creature art are the same
## wood-and-iron chest, so the reveal is the eyes and teeth appearing.
var _sprung := false
var _growled := false
var _reveal := 0.0   # 1 -> 0 after the lid launches, so the break has weight
## what each mimic coat pretends to be: the disguise is the prop art of its own
## tier's chest, so a gold coat sits on a gold chest and the reveal still reads
const MIMIC_DISGUISE := {"mimic": "chest_loot", "mimic_gold": "chest_gold",
    "mimic_iron": "chest_iron", "mimic_cursed": "chest_cursed"}
var heal_on_touch := 0

# ---- boss: telegraphed slam ----
var slam_state := 0
var slam_timer := 0.0
var slam_radius := 150.0
var slam_damage := 26
var enraged := false
var pattern := "slam"
var boss_name := "The Gatekeeper"
var boss_color := Color(0.85, 0.25, 0.25)
var summon_cb := Callable()
var slam_chain := 0
var _charge_dir := Vector2.ZERO

const SLAM_WINDUP := 0.8
const SLAM_RECOVER := 0.55
const SLAM_COOLDOWN := 1.4
const CHARGE_SPEED := 520.0
const CHARGE_TIME := 0.28

## Windup/recover/cadence per boss pattern.
func _windup() -> float:
    match pattern:
        "frenzy": return 0.5
        "charge": return 0.55
        "summon": return 0.85
        _: return SLAM_WINDUP

func _recover() -> float:
    match pattern:
        "frenzy": return 0.32
        "charge": return 0.5
        "summon": return 0.7
        _: return SLAM_RECOVER

func _trigger_range() -> float:
    return slam_radius * (1.9 if pattern == "charge" else 0.8)
const ELITE_TINTS := {
    "swift": Color(0.55, 0.9, 1.0),
    "armored": Color(0.78, 0.82, 0.92),
    "volatile": Color(1.0, 0.55, 0.2),
    "vampiric": Color(0.85, 0.3, 0.75),
}

var _kb := Vector2.ZERO
var _touch := 0.0
var _bite := 0.0            # chasers wind a visible bite instead of nibbling on contact
var _flash := 0.0
## Motion beats: a freshly spawned mob pops into the world instead of blinking on,
## and a kill gets a short swell-and-fade after it leaves the fight (see _become_corpse).
const SPAWN_BEAT := 0.20
const DEATH_BEAT := 0.20
var _spawn_t := 0.0        # counts down from SPAWN_BEAT: the emergence pop
var _dying := 0.0          # counts down from DEATH_BEAT: the corpse beat
var _target = null
var net_id := 0        ## stable id the host hands out; clients address damage to it
var ghost := false     ## a client's mirror of the host's enemy: drawn, never simulated
var _placed := false   ## has this mirror been put on the map at least once

# ---- trash behaviour: three threat rhythms, not one chase with three numbers ----
## chase   - walk you down, touch you (the baseline wretch)
## orbit   - keep a distance and circle, then dart in on a windup
## windup  - a hard tell, then a straight lunge you can step out of
## recover - spent and open: the window where your steel counts for more
var mode := "chase"
var mode_t := 0.0
var mode_full := 1.0       ## the length mode_t started at, so cues can ramp 0->1
var orbit_side := 1.0
var preferred_range := 0.0   ## >0: keep this gap and circle before committing
var windup_time := 0.0       ## >0: mobs telegraphed before they lunge
var lunge_speed := 0.0
var lunge_time := 0.0
var recover_time := 0.0
var punish_mult := 1.0       ## damage taken while spent
var lunge_dir := Vector2.ZERO

func _ready() -> void:
    add_to_group("enemies")
    collision_layer = 1
    collision_mask = 2   # walls only: bodies pass through each other
    var wall_shape := CollisionShape2D.new()
    var wall_circle := CircleShape2D.new()
    wall_circle.radius = 13.0
    wall_shape.shape = wall_circle
    add_child(wall_shape)
    if not ghost and (skin if skin != "" else kind).begins_with("mimic"):
        _make_disguise_sprite()
    _spawn_t = SPAWN_BEAT
    if Sfx != null and not ghost:
        Sfx.play("spawn", -16.0, 0.15)
    if ghost:
        set_physics_process(false)
        return
    if Net.is_host():
        net_id = Net.next_enemy_id()
        Net.register_enemy(self)

func _exit_tree() -> void:
    if net_id != 0 and Net.is_host():
        Net.unregister_enemy(net_id)

## The wire shape of one enemy: everything needed to draw it and see it bleed.
func wire() -> Dictionary:
    return {
        "x": snappedf(global_position.x, 0.5), "y": snappedf(global_position.y, 0.5),
        "hp": health, "mhp": max_health,
        "boss": is_boss, "elite": elite, "mod": elite_mod,
        "tint": [boss_color.r, boss_color.g, boss_color.b],
        "slam": slam_state, "slamr": slam_radius,
        "name": boss_name, "r": hit_radius,
    }

## A client applies the host's truth to its mirror. Smoothed, never snapped far.
func apply_wire(d: Dictionary) -> void:
    var p := Vector2(float(d.get("x", 0.0)), float(d.get("y", 0.0)))
    if not _placed or global_position.distance_to(p) > 240.0:
        global_position = p   # first sighting (or a teleport) snaps; the rest smooths
        _placed = true
    else:
        global_position = global_position.lerp(p, 0.5)
    var hp := int(d.get("hp", 1))
    if hp < health:
        _flash = 0.12
        modulate = Color(2.4, 0.6, 0.6)
    max_health = int(d.get("mhp", 1))
    health = hp
    is_boss = bool(d.get("boss", false))
    elite = bool(d.get("elite", false))
    elite_mod = String(d.get("mod", ""))
    slam_state = int(d.get("slam", 0))
    slam_radius = float(d.get("slamr", 150.0))
    boss_name = String(d.get("name", boss_name))
    hit_radius = float(d.get("r", hit_radius))
    var tint: Array = d.get("tint", [])
    if tint.size() == 3:
        boss_color = Color(float(tint[0]), float(tint[1]), float(tint[2]))
    queue_redraw()

var _floor_walls: Node = null     # the floor's art: cached so a mob can walk around walls


## Walls steer a mob, they do not stop it. Straight-line brains walk into a wall and
## hang there; this turns the push aside (34 degrees at a time) until the lane ahead
## is clear. Pockets are shallow, so a few turns always find the way round.
func _wall_steer(push: Vector2) -> Vector2:
    if push.length() < 1.0:
        return push
    if not is_instance_valid(_floor_walls):
        var found := get_tree().get_nodes_in_group("floor_art")
        _floor_walls = found[0] if found.size() > 0 else null
    if not is_instance_valid(_floor_walls) or not _floor_walls.has_method("point_in_wall"):
        return push
    var want := push.normalized()
    if not _floor_walls.point_in_wall(global_position + want * WALL_LOOK, 16.0):
        return push
    for ang in [0.6, -0.6, 1.25, -1.25, 1.9, -1.9, PI]:
        var d: Vector2 = want.rotated(float(ang))
        if not _floor_walls.point_in_wall(global_position + d * WALL_LOOK, 16.0) \
                and not _floor_walls.point_in_wall(global_position + d * 56.0, 14.0):
            return d * push.length()
    return push


func _physics_process(delta: float) -> void:
    if ghost:
        return
    if _dying > 0.0:
        # the corpse beat: already out of the fight, just finishing its exit
        _dying = maxf(0.0, _dying - delta)
        queue_redraw()
        if _dying <= 0.0:
            queue_free()
        return
    _spawn_t = maxf(0.0, _spawn_t - delta)
    _kb = _kb.move_toward(Vector2.ZERO, 900.0 * delta)
    _touch = max(0.0, _touch - delta)
    _flash = max(0.0, _flash - delta)
    stun_time = max(0.0, stun_time - delta)
    modulate = Color(2.4, 0.6, 0.6) if _flash > 0.0 else Color.WHITE
    var move_t: float = clampf(velocity.length() / maxf(speed, 1.0), 0.0, 1.0)
    if move_t > 0.08:
        _anim += delta * 7.5 * move_t
        _idle = 0.0
    else:
        # standing still: keep the sheet alive on a slow cadence so a chest mimic
        # chomps its lid at you instead of freezing on frame 0
        _idle += delta
        var idle_kind: String = skin if skin != "" else kind
        _anim += delta * (1.9 if idle_kind.begins_with("mimic") else 0.95)

    if not is_instance_valid(_target):
        _target = _find_player()
        if is_instance_valid(_target) and Sfx != null and not _growled:
            _growled = true
            Sfx.play("growl", -10.0, 0.12)
    # spring the chest: proximity or a hit turns the furniture into a monster
    if not _sprung and (skin if skin != "" else kind).begins_with("mimic"):
        if health < max_health:
            _sprung = true
            _spring_fx()
        elif is_instance_valid(_target) and global_position.distance_to(_target.global_position) < 190.0:
            _sprung = true
            _spring_fx()
    _reveal = maxf(0.0, _reveal - delta * 3.2)
    if is_boss:
        _boss_think(delta)
    var rooted: bool = stun_time > 0.0 or (is_boss and slam_state == 1)
    var push: Vector2 = Vector2.ZERO
    if not rooted:
        var sm: float = Rules.mult("enemy_speed") if Rules != null else 1.0
        if is_boss and slam_state == 3:
            push = _charge_dir * CHARGE_SPEED * sm
        elif is_boss:
            push = chase_dir() * speed * sm
        else:
            push = _trash_think(delta, sm)
            ## Sanctuary: an owned house throws monsters off its ward ring, so a
            ## party can actually rest instead of fighting at the doorstep.
            if is_instance_valid(_target) and bool(_target.get("in_sanctuary")):
                var ward := float(_target.get("sanctuary_ward"))
                var home: Vector2 = _target.get("sanctuary_pos")
                var off: Vector2 = global_position - home
                if ward > 0.0 and off.length() < ward:
                    if off.length() < 1.0:
                        off = Vector2.RIGHT.rotated(float(get_instance_id() % 628) / 100.0)
                    push = off.normalized() * speed * 1.35
    velocity = _wall_steer(push) + _kb
    if not rooted:
        _try_touch()
    move_and_slide()
    queue_redraw()

## Boss slam: damage every player inside the ring. Returns true if it landed.
func _slam() -> bool:
    var hit := false
    if Sfx != null:
        Sfx.play("slam", 2.0)
    if Juice != null:
        Juice.shake_for(0.9)
        SparkleFX.burst(get_parent(), global_position, "fx/shockwave", 1.6, 0.45, Color(1.0, 0.8, 0.55), true)
    for p in get_tree().get_nodes_in_group("player"):
        if not is_instance_valid(p):
            continue
        if p.global_position.distance_to(global_position) > slam_radius:
            continue
        if p.has_method("take_damage"):
            p.take_damage(slam_damage, global_position)
            hit = true
    if hit and Juice != null:
        Juice.hitstop(110, 0.06)
        Juice.shake_for(1.0)
    return hit

## Boss beats: close the gap, then run its pattern's telegraph.
## charge uses state 3 while the body itself is the weapon.
func _boss_think(delta: float) -> void:
    slam_timer = maxf(0.0, slam_timer - delta)
    if stun_time > 0.0:
        return
    var dist := 9999.0
    if is_instance_valid(_target):
        dist = global_position.distance_to(_target.global_position)
    match slam_state:
        0:
            if dist <= _trigger_range():
                slam_state = 1
                slam_timer = _windup()
                if Sfx != null:
                    Sfx.play("windup", -4.0)
        1:
            if slam_timer <= 0.0:
                slam_state = _resolve()
                if Sfx != null:
                    Sfx.play("boss_step", -1.0)
                slam_timer = CHARGE_TIME if slam_state == 3 else _recover()
        2:
            if slam_timer <= 0.0:
                if slam_chain > 0:
                    slam_chain -= 1
                    _slam()
                    slam_timer = 0.18
                else:
                    slam_state = 0
                    slam_timer = SLAM_COOLDOWN
        3:
            if slam_timer <= 0.0:
                slam_state = 2
                slam_timer = _recover()

## Fire the pattern once the telegraph ends. Returns the next state.
func _resolve() -> int:
    if pattern == "charge":
        _charge_dir = chase_dir()
        return 3
    _slam()
    if pattern == "summon" and summon_cb.is_valid():
        summon_cb.call(global_position)
    if pattern == "frenzy":
        slam_chain = 1
    return 2

## Pure: unit vector toward the current target (zero if none). Testable headless.
func chase_dir() -> Vector2:
    if not is_instance_valid(_target):
        return Vector2.ZERO
    var to: Vector2 = _target.global_position - global_position
    if to.length() <= 1.0:
        return Vector2.ZERO
    return to.normalized()

## The trash brain. Returns this frame's own locomotion (knockback is added outside).
## Every state is readable: an orbiter telegraphs before it darts, a lunger commits
## on a straight line you can step out of, and a spent mob is open for the punish.
func _trash_think(delta: float, sm: float) -> Vector2:
    mode_t = maxf(0.0, mode_t - delta)
    var to := Vector2.ZERO
    var dist := 0.0
    if is_instance_valid(_target):
        to = _target.global_position - global_position
        dist = to.length()
    match mode:
        "orbit":
            if dist < 1.0:
                return Vector2.ZERO
            var tangent := Vector2(-to.y, to.x).normalized() * orbit_side
            var radial := to.normalized()
            if mode_t <= 0.0:
                _wind_up()
                return Vector2.ZERO
            # hold the ring, then slide inward as the orbit winds down
            var bite := clampf(1.0 - mode_t / maxf(mode_full, 0.001), 0.0, 1.0)
            return (tangent * 0.95 + radial * (0.10 + 0.55 * bite)) * speed * 0.85 * sm
        "windup":
            if mode_t <= 0.0:
                lunge_dir = to.normalized() if dist > 1.0 else Vector2.ZERO
                mode = "lunge"
                mode_t = lunge_time
            return Vector2.ZERO
        "lunge":
            if mode_t <= 0.0:
                mode = "recover"
                mode_t = recover_time
                if Sfx != null:
                    Sfx.play("windup", -8.0)      # the spent wheeze, quieter than the tell
            return lunge_dir * lunge_speed * sm
        "recover":
            if mode_t <= 0.0:
                mode = "chase"
                if preferred_range > 0.0:
                    mode_t = randf_range(0.7, 1.5)
                    orbit_side = 1.0 if randf() < 0.5 else -1.0
                    return Vector2.ZERO
            return Vector2.ZERO
        _:  # chase
            if preferred_range > 0.0 and dist < preferred_range and dist > 1.0:
                mode = "orbit"
                mode_t = randf_range(0.8, 1.6)
                mode_full = mode_t
                orbit_side = 1.0 if randf() < 0.5 else -1.0
                return Vector2.ZERO
            if windup_time > 0.0 and dist < touch_range + 46.0 and dist > 1.0 and mode_t <= 0.0:
                _wind_up()
                return Vector2.ZERO
            return chase_dir() * speed * sm

## Commit to a telegraph. Shared so every lunger announces itself the same way.
func _wind_up() -> void:
    if windup_time <= 0.0:
        lunge_dir = chase_dir()
        mode = "lunge"
        mode_t = lunge_time
        return
    mode = "windup"
    mode_t = windup_time
    if Sfx != null:
        Sfx.play("windup", -5.0)
    if Juice != null and is_inside_tree():
        var c := _tell_color()
        Juice.ring(get_parent(), global_position, c, 26.0, windup_time, 2.0)

## Tell colour per family: orange heavy, cyan skitter, red baseline.
func _tell_color() -> Color:
    if punish_mult >= 1.6:
        return Color(1.0, 0.62, 0.22)
    if lunge_speed >= 380.0:
        return Color(0.45, 0.92, 1.0)
    return Color(1.0, 0.40, 0.32)

## Contact damage. Returns true if it landed this frame.
func _try_touch() -> bool:
    if _touch > 0.0 or not is_instance_valid(_target):
        return false
    if bool(_target.get("sheltered")):
        return false              # you cannot be touched inside a safehouse
    if windup_time > 0.0 and mode != "lunge":
        return false              # this one does not claw idly: it commits, then it lands
    if global_position.distance_to(_target.global_position) > touch_range:
        _bite = 0.0
        return false
    ## Pure chasers used to claw the instant their hitbox overlapped you: unreadable
    ## chip damage out of a crowd. They now plant and wind a short bite first, so every
    ## point of damage on screen is something the player could have seen coming.
    if windup_time <= 0.0:
        if _bite <= 0.0 and Juice != null:
            Juice.ring(get_parent(), global_position, _tell_color(), 18.0, BITE_WIND, 2.0)
        _bite += get_physics_process_delta_time()
        if _bite < BITE_WIND:
            return false
        _bite = 0.0
    _touch = touch_cd
    if _target.has_method("take_damage"):
        _target.take_damage(touch_damage, global_position)
        if heal_on_touch > 0:
            health = mini(max_health, health + heal_on_touch)
        return true
    return false

## Stagger (Pocket Sand and friends): stand still, can't touch, keeps knockback.
func stun(t: float) -> void:
    stun_time = maxf(stun_time, t)
    _bite = 0.0          # a stun breaks the bite wind: hitting first buys you the window

func _find_player() -> Node:
    var ps := get_tree().get_nodes_in_group("player")
    return ps[0] if ps.size() > 0 else null

## The furniture breaking open: the loudest moment a mimic owns, so it gets
## splinters, a lid of dust, the coat's own tint and a camera knock.
func _spring_fx() -> void:
    _reveal = 1.0
    if Sfx != null:
        Sfx.play("trap", -3.0)
    var coat: String = skin if skin != "" else kind
    var tint := Color(0.95, 0.78, 0.35)
    if coat == "mimic_gold":
        tint = Color(1.0, 0.86, 0.35)
    elif coat == "mimic_iron":
        tint = Color(0.72, 0.82, 0.95)
    elif coat == "mimic_cursed":
        tint = Color(0.80, 0.35, 1.0)
    if Juice != null and is_inside_tree():
        var host := get_parent()
        Juice.burst(host, global_position + Vector2(0, -12), Color(0.55, 0.40, 0.24), 10, 95.0, 0.38)
        Juice.burst(host, global_position + Vector2(0, -16), Color(0.80, 0.76, 0.62, 0.5), 7, 55.0, 0.30)
        Juice.ring(host, global_position, tint, 46.0, 0.30, 3.0)
        Juice.shake_for(2.5)
    if Sfx != null:
        Sfx.play("gate", -2.0)

func take_damage(amount: int, from: Vector2 = Vector2.ZERO) -> void:
    if health == 0:
        return
    # THE SWITCHBOARD scales incoming steel; x1.00 by default, the host flips it live
    if Rules != null:
        amount = int(round(float(amount) * Rules.mult("damage_dealt")))
    # spent and open: hitting a mob inside its recovery window is the whole point
    if mode == "recover" and punish_mult > 1.0:
        amount = int(round(float(amount) * punish_mult))
    # a real hit inside a tell cancels it -- the telegraph is a promise, not a script
    if mode == "windup" and amount >= 6:
        mode = "recover"
        mode_t = recover_time * 0.5
        if Juice != null and is_inside_tree():
            Juice.burst(get_parent(), global_position, _tell_color(), 6, 70.0, 0.18)
    health = max(0, health - amount)
    _flash = 0.12
    if is_inside_tree() and amount < 9000:
        SparkleFX.burst(get_parent(), global_position + Vector2(randf_range(-5.0, 5.0), -16.0), "fx/impact", 0.62, 0.20, _tell_color().lightened(0.45), true)
    if Juice != null and is_inside_tree() and amount < 9000:
        Juice.damage_hit(get_parent(), global_position + Vector2(0, -20), amount, amount >= 22)
        var hit_dir := (global_position - from).normalized() if from != Vector2.ZERO and from != global_position else Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized()
        Juice.hit_sparks(get_parent(), global_position + Vector2(0, -14), hit_dir, Color(1.0, 0.92, 0.5), 7)
    if is_boss and not enraged and health <= int(max_health * 0.4):
        enraged = true
        speed *= 1.3
        slam_damage = int(round(slam_damage * 1.35))
    if from != global_position:
        var kb_scale := 0.4 if is_boss else 1.0
        _kb = (global_position - from).normalized() * knockback * kb_scale
    if health == 0:
        if Sfx != null:
            Sfx.play("kill", 0.0)
            if is_boss:
                Sfx.play("explode", 0.0)
        if Juice != null and is_inside_tree():
            var pop: Color = boss_color if is_boss else (ELITE_TINTS.get(elite_mod, Color(0.95, 0.55, 0.3)) if elite else Color(0.9, 0.5, 0.35))
            Juice.kill_dissolve(get_parent(), global_position, pop, amount >= 22)
            Juice.burst(get_parent(), global_position, pop, 14 if (is_boss or elite) else 9, 120.0, 0.5)
            # themed kill strips: wings shed feathers, bone and timber shed splinters
            if kind in ["bat", "sporeling", "wisp"]:
                SparkleFX.burst(get_parent(), global_position + Vector2(0, -14), "fx/feather", 1.0, 0.6, Color.WHITE, false, 16, -12.0)
            elif kind in ["skeleton", "thrall", "mimic"]:
                SparkleFX.burst(get_parent(), global_position + Vector2(0, -12), "fx/splinter", 0.9, 0.45, Color.WHITE)
            SparkleFX.burst(get_parent(), global_position + Vector2(0, -10), "fx/ichor", 1.2 if (is_boss or elite) else 0.85, 0.42, pop.darkened(0.15))
            if is_boss or elite:
                SparkleFX.burst(get_parent(), global_position + Vector2(0, -8), "fx/boom", 1.3, 0.45, pop.lightened(0.25), true)
            if (skin if skin != "" else kind).begins_with("mimic"):
                # the hoard it was guarding spills out: the loot beat a mimic owes you
                Juice.burst(get_parent(), global_position + Vector2(0, -10), Color(1.0, 0.84, 0.30), 16, 130.0, 0.55)
                Juice.ring(get_parent(), global_position, Color(1.0, 0.84, 0.30), 34.0, 0.35, 2.0)
                if Sfx != null:
                    Sfx.play("coin", -3.0)
            if is_boss or elite:
                Juice.ring(get_parent(), global_position, pop, 54.0, 0.5)
        died.emit()
        _become_corpse()
    elif Sfx != null:
        Sfx.play("hit", -3.0)

## A kill leaves the FIGHT at once (group + physics + target) so nothing can hit a
## corpse or take touch damage from one, but it leaves the SCREEN over DEATH_BEAT:
## a kill should land as an event, not blink out mid-swing. `died` has already fired.
func _become_corpse() -> void:
    remove_from_group("enemies")
    _target = null
    velocity = Vector2.ZERO
    _dying = DEATH_BEAT
    queue_redraw()

var _disguise: Sprite2D = null

## The asleep mimic is a real chest prop, drawn as a child sprite so the imported
## texture renders through the normal sprite path instead of canvas-item draw calls.
func _make_disguise_sprite() -> void:
    var lk: String = skin if skin != "" else kind
    var key: String = String(MIMIC_DISGUISE.get(lk, "chest_loot"))
    var path: String = "res://assets/sprites/props/" + key + ".png"
    if not ResourceLoader.exists(path):
        path = "res://assets/sprites/props/chest_loot.png"
    _disguise = Sprite2D.new()
    var tex: Texture2D = load(path)
    _disguise.texture = tex
    # sit the chest's VISIBLE bottom on the enemy's ground point (the same origin
    # Ground.contact stamps under it): the 64px prop cell carries ~20px of empty
    # padding under the chest, so anchoring on the cell edge (or on +32) left the
    # sleeping mimic hovering above/below its own shadow. Floor chests anchor at
    # their `at` point, so the disguise must land its art bottom on y = 0 to be
    # pixel-identical to one.
    var art: Rect2 = SpriteSheets.prop_art(tex, key)
    _disguise.position = Vector2(0.0, -art.end.y)
    _disguise.visible = false
    add_child(_disguise)

func _draw() -> void:
    Ground.contact(self, 15.0 if not is_boss else 24.0, 0.40, 0.32)
    if is_boss:
        # telegraphs stay vector so the readable slam cue never depends on art
        if slam_state == 1:
            var k: float = 1.0 - clampf(slam_timer / SLAM_WINDUP, 0.0, 1.0)
            draw_circle(Vector2.ZERO, slam_radius, Color(1.0, 0.2, 0.15, 0.10))
            draw_arc(Vector2.ZERO, slam_radius * k, 0.0, TAU, 48, Color(1.0, 0.35, 0.25, 0.95), 3.0)
        if slam_state == 3:
            draw_line(-_charge_dir * 46.0, Vector2.ZERO, Color(boss_color.r, boss_color.g, boss_color.b, 0.5), 14.0)
    # real art first: a 4x4 mob sheet replaces the procedural silhouette
    var look: String = skin if skin != "" else kind
    var s: float = float(MOB_SCALE.get(look, MOB_SCALE.get(kind, 1.0)))
    if is_boss:
        s *= 1.45
    elif elite:
        s *= 1.12
    if _dying > 0.0:
        # kill beat: swells a hair and fades out, squared so it holds bright then drops
        var dk: float = clampf(_dying / DEATH_BEAT, 0.0, 1.0)   # 1 -> 0
        s *= 1.0 + 0.26 * (1.0 - dk)
        self_modulate.a = dk * dk
    elif _spawn_t > 0.0:
        # emergence pop: ease-out-back from 62% with a fast fade-up
        var q: float = 1.0 - clampf(_spawn_t / SPAWN_BEAT, 0.0, 1.0)   # 0 -> 1
        var back: float = 1.0 + 2.70158 * pow(q - 1.0, 3.0) + 1.70158 * pow(q - 1.0, 2.0)
        s *= 0.62 + 0.38 * back
        self_modulate.a = clampf(q * 2.2, 0.0, 1.0)
    else:
        self_modulate.a = 1.0
    var breathe: float = 0.0
    if _idle > 0.0:
        breathe = -sin(_idle * 2.6) * 1.1 * s
    # asleep: an ordinary chest prop, no health bar, no tell. The reveal lands the
    # moment it springs, which is the whole point of a mimic.
    if not _sprung and not ghost and look.begins_with("mimic"):
        # identical to a floor chest: same prop, same gold pool, same shadow.
        # A tell here would break the only joke the monster is telling.
        var at := Vector2(0.0, breathe)
        var key: String = String(MIMIC_DISGUISE.get(look, "chest_loot"))
        var pool := Color(1.0, 0.82, 0.40, 0.10)
        if key == "chest_gold":
            pool = Color(1.0, 0.86, 0.35, 0.14)
        elif key == "chest_iron":
            pool = Color(0.72, 0.82, 0.95, 0.09)
        elif key == "chest_cursed":
            pool = Color(0.80, 0.35, 1.0, 0.13)
        draw_circle(at + Vector2(0, -2), 26.0, Color(0.95, 0.74, 0.30, 0.10))
        draw_circle(at + Vector2(0, -2), 15.0, Color(pool.r, pool.g, pool.b, pool.a))
        if _disguise == null:
            _make_disguise_sprite()
        if _disguise != null:
            _disguise.visible = true
        return
    if _disguise != null:
        _disguise.visible = false
    # a mimic mid-wind leans into a generated lid-launch bite strip, so the
    # telegraph is the creature actually attacking instead of a flashing box
    var drew_bite := false
    if _bite > 0.0 and look.begins_with("mimic"):
        # each coat bites in its own metal, so the reveal matches the chest it
        # was pretending to be; the plain strip is the fallback when a coat's
        # strip has not been forged yet
        var strip := "enemy/mimic_attack_" + look.trim_prefix("mimic_").strip_edges()
        if look == "mimic" or not SpriteSheets.has_frames(strip):
            strip = "enemy/mimic_attack"
        var sq := 1.0 + _reveal * 0.14
        drew_bite = SpriteSheets.draw_frames(self, Vector2(0.0, breathe + _reveal * 4.0), s * sq,
            strip, clampf(_bite / BITE_WIND, 0.0, 1.0), 6)
    if not drew_bite and SpriteSheets.draw_mob(self, Vector2(0.0, breathe + _reveal * 3.0), s * (1.0 + _reveal * 0.10), look, chase_dir(), _anim):
        var ring: float = 48.0 * s * 0.42
        if is_boss:
            draw_arc(Vector2.ZERO, ring, 0.0, TAU, 40,
                Color(boss_color.r, boss_color.g, boss_color.b, 0.55), 2.0)
        elif elite:
            var et: Color = ELITE_TINTS.get(elite_mod, Color(0.95, 0.65, 0.2))
            draw_arc(Vector2.ZERO, ring, 0.0, TAU, 30, Color(et.r, et.g, et.b, 0.8), 2.0)
        if _dying <= 0.0:
            _draw_intent(s)
        return
    if is_boss:
        draw_circle(Vector2.ZERO, 22.0, boss_color.darkened(0.55))
        draw_circle(Vector2.ZERO, 14.0, boss_color)
    elif elite:
        var tint: Color = ELITE_TINTS.get(elite_mod, Color(0.95, 0.65, 0.2))
        draw_circle(Vector2.ZERO, 16.0, tint.darkened(0.55))
        draw_circle(Vector2.ZERO, 12.0, tint)
        draw_arc(Vector2.ZERO, 19.0, 0.0, TAU, 28, Color(1, 1, 1, 0.45), 2.0)
    elif kind in ["skitter", "crawler", "spider", "imp", "bat", "rat", "hound", "sporeling"]:
        var d := chase_dir()
        var fwd := d if d.length() > 0.01 else Vector2.DOWN
        var side := Vector2(-fwd.y, fwd.x)
        draw_colored_polygon(PackedVector2Array([
            fwd * 15.0, -fwd * 8.0 + side * 9.0, -fwd * 5.0, -fwd * 8.0 - side * 9.0
        ]), Color(0.86, 0.42, 0.30))
        draw_polyline(PackedVector2Array([
            fwd * 15.0, -fwd * 8.0 + side * 9.0, -fwd * 5.0, -fwd * 8.0 - side * 9.0, fwd * 15.0
        ]), Color(0.28, 0.10, 0.09), 2.0)
    elif kind in ["brute", "sentinel", "troll", "sludge", "golem", "ogre"]:
        draw_rect(Rect2(Vector2(-17, -15), Vector2(34, 30)), Color(0.30, 0.18, 0.20))
        draw_rect(Rect2(Vector2(-14, -12), Vector2(28, 24)), Color(0.62, 0.28, 0.30))
        draw_rect(Rect2(Vector2(-20, -9), Vector2(7, 7)), Color(0.22, 0.13, 0.14))
        draw_rect(Rect2(Vector2(13, -9), Vector2(7, 7)), Color(0.22, 0.13, 0.14))
    elif kind in ["cultist", "acolyte", "hag"]:
        draw_circle(Vector2.ZERO, 13.0, Color(0.46, 0.30, 0.62))
        draw_circle(Vector2.ZERO, 7.0, Color(0.86, 0.82, 0.74))
        draw_arc(Vector2.ZERO, 13.0, 0.0, TAU, 20, Color(0.20, 0.12, 0.28), 2.0)
    else:
        draw_circle(Vector2.ZERO, 12.0, Color(0.72, 0.24, 0.28))
        draw_arc(Vector2.ZERO, 12.0, 0.0, TAU, 18, Color(0.30, 0.10, 0.11), 2.0)
    if _dying <= 0.0:
        _draw_intent(1.0)

## Aggro tell: a small chevron ahead of the mob, only while it has a target.
## A dot under the feet read as ground clutter next to sprite art.
func _draw_intent(s: float) -> void:
    if _target == null or not is_instance_valid(_target):
        return
    var d := chase_dir()
    if d.length() < 0.01:
        return
    # the tell: while winding up, paint the line it is about to take. Vector, not art,
    # so the cue reads even on a silhouette that has no sheet yet.
    if mode == "windup":
        var c := _tell_color()
        var reach: float = lunge_speed * lunge_time
        var k: float = 1.0 - clampf(mode_t / maxf(windup_time, 0.001), 0.0, 1.0)
        draw_line(Vector2.ZERO, d * reach, Color(c.r, c.g, c.b, 0.10 + 0.22 * k), 3.0 + 6.0 * k)
        draw_arc(Vector2.ZERO, 15.0 * s + 8.0 * k, 0.0, TAU, 22, Color(c.r, c.g, c.b, 0.85), 2.0)
        return
    if mode == "lunge":
        var lc := _tell_color()
        draw_line(-d * 26.0, d * 12.0, Color(lc.r, lc.g, lc.b, 0.35), 7.0)
        return
    if mode == "recover":
        # spent: a dull, dimmed body marker tells you the window is open
        draw_arc(Vector2.ZERO, 13.0 * s, 0.0, TAU, 18, Color(0.55, 0.55, 0.62, 0.55), 1.5)
        return
    var p: Vector2 = d * (18.0 * s)
    var side := Vector2(-d.y, d.x)
    draw_colored_polygon(PackedVector2Array([
        p + d * 7.0, p - d * 3.0 + side * 5.0, p - d * 3.0 - side * 5.0
    ]), Color(1.0, 0.86, 0.35, 0.9))

## Archetypes: same threat model (easy), three readable silhouettes.
func set_kind(k: String) -> void:
    kind = k
    mode = "chase"
    mode_t = 0.0
    match kind:
        "skitter", "crawler", "hound", "sporeling", "wisp", "bat", "rat", "spider", "imp":
            max_health = 16
            health = 16
            speed = 132.0
            touch_damage = 5
            touch_range = 20.0
            hit_radius = 11.0
            knockback = 340.0
            # THE DARTER: will not brawl. Circles just out of reach, then a fast tell
            # and a short hop in. Squishy, so the counter-play is patience, not trade.
            preferred_range = 96.0
            windup_time = 0.26
            lunge_speed = 430.0
            lunge_time = 0.16
            recover_time = 0.55
            punish_mult = 1.5
        "brute", "sentinel", "golem", "ogre", "troll", "sludge":
            max_health = 62
            health = 62
            speed = 58.0
            touch_damage = 14
            touch_range = 28.0
            hit_radius = 18.0
            knockback = 120.0
            # THE COMMITTER: slow walk, a long orange tell, a heavy straight line,
            # then a long spent window. Beat it by stepping aside -- never by trading.
            preferred_range = 0.0
            windup_time = 0.62
            lunge_speed = 330.0
            lunge_time = 0.30
            recover_time = 1.05
            punish_mult = 1.75
        _:
            max_health = 30
            health = 30
            speed = 86.0
            touch_damage = 8
            touch_range = 24.0
            hit_radius = 14.0
            knockback = 260.0
            # THE GRAZER: no trick, just pressure - but even pressure has to be seen
            # coming. A short, dirty swipe: less warning than a darter, and it keeps
            # walking you down, so backing off buys you a step, not a breather.
            preferred_range = 0.0
            windup_time = 0.20
            lunge_speed = 300.0
            lunge_time = 0.12
            recover_time = 0.35
            punish_mult = 1.25
    queue_redraw()
