extends CharacterBody2D
## Arcade action hero: top-down 8-way move, mouse aim, a facing-arc attack that
## resolves against the "enemies" group, dash with i-frames, three weapon families.
## Controls: WASD/arrows move, mouse aim, J or LMB attack, Shift dash,
## F or RMB casts the class spell, C fires the race active.

const Defs := preload("res://scripts/Defs.gd")
const Spells := preload("res://scripts/Spells.gd")
const CastScript := preload("res://scripts/Cast.gd")
const Looks := preload("res://scripts/Looks.gd")
const Teams := preload("res://scripts/Teams.gd")

signal died
signal health_changed(current: int, maximum: int)
signal hurt
signal ranked_up(rank: int)

var is_bot := false                  # true when a Crew brain drives this body
var ai := {                          # the bot's voice -- the same actions the keyboard feeds
    "dir": Vector2.ZERO, "face": Vector2.RIGHT,
    "atk": false, "dash": false, "spell": false, "race": false,
}
var hero_name := ""                  # display name: chat, kill feed, the grudge ledger
var last_hit_by := ""                # who last swung at this body
var room_rect := Rect2()             # non-empty: the safehouse interior - the body stays inside this rect

## Every family lands a different KIND of strike, not the same strike with different
## numbers. `verb` names the feel; the rest are that verb's own knobs.
##   cleave - heavy commit: widest arc, highest reach, steps you in, roots you for it
##   volley - three pellets in a fan, each its own line, each hits only the NEAREST
##   chain  - self-burst that keeps jumping to whatever stands near its victim
const FAMILY_STATS := {
    "sword": {"range": 54.0, "arc_deg": 130.0, "damage": 12, "cooldown": 0.42,
        "verb": "cleave", "lunge": 190.0, "commit": 0.14},
    "gun":   {"range": 260.0, "arc_deg": 18.0,  "damage": 6,  "cooldown": 0.30,
        "verb": "volley", "pellets": 3, "spread": 8.0, "recoil": 130.0},
    "magic": {"range": 90.0,  "arc_deg": 360.0, "damage": 6,  "cooldown": 0.55,
        "verb": "chain", "hops": 2, "hop_range": 170.0, "hop_frac": 0.55},
}

var speed := 240.0
var max_health := 100
var health := 100
var weapon_family := "sword"
var facing := Vector2.RIGHT
var anim_phase := 0.0   # sprite-sheet walk clock (unused by the vector doll)
## idle clock: breathe + sway so a standing hero never looks like a paused screenshot
var idle_clock := 0.0
# Animation state machine: which action the doll is currently playing. "" = neutral
# (idle/walk). Set by _set_anim() on every action and decayed by _physics_process.
var anim_state := ""
var _anim_state := ""   # active one-shot state ("attack"/"dash"/"cast"/"hit"/"death")
var _anim_t := 0.0      # elapsed time in the one-shot
var _anim_dur := 0.0    # duration of the one-shot (0 = neutral)
var look: Dictionary = {}   # cosmetic slots, see Looks.gd
var gender := "male"        # cosmetic body kit: male | female (never gameplay)
var invuln := false
## Safehouse state, written by Game._house_tick every frame.
var sheltered := false          # standing in any house doorway: nothing lands
var stasis := false             # parked on the way down until the floor's bell: untouchable
var in_sanctuary := false       # inside a house you own: warded + resting
var sanctuary_pos := Vector2.ZERO
var sanctuary_ward := 0.0
var _rest_acc := 0.0
var use_mouse_aim := true
## Who steers the aim right now. The pointer takes it the moment it moves or clicks;
## a fresh key, button or stick push from a keyboard or a pad hands it back to the
## feet. Without this a player who walks and attacks on keys or a pad keeps swinging
## toward wherever the mouse pointer happened to be parked.
var aim_by_mouse := true
## Seconds the pointer may sit untouched before a key or pad push is allowed to take the
## aim: long enough that a mouse player holding the cursor on a target while strafing
## keeps the aim, short enough that a key or pad player is never left aiming at the spot
## where they last clicked a menu.
const POINTER_IDLE_SEC := 1.5
var _pointer_idle := 999.0

# ---- build (race + class) hooks, filled in by Defs.build_player ----
var dmg_mult := 1.0
var dmg_taken_mult := 1.0
var weapon_mult := {"sword": 1.0, "gun": 1.0, "magic": 1.0}
var heal_on_kill := 0
var race_burst := 0.0
var revives := 0
var gold_mult := 1.0
var cooldown_mult := 1.0
var race_id := "human"
var class_id := "wretch"
## Mimic only: extra drop rolls per kill, and the corpse you're currently
## wearing. Every kill swaps the shape and feeds Devourer's Toll.
var extra_drop := 0.0
var mimic_kind := ""
var mimic_time := 0.0
var mimic_dmg := 0.0
var mimic_attack := {}      # the worn corpse's strike profile: how YOUR attack lands while worn
var mimic_lock := 0.0       # satiety: after a form fades, a fresh corpse must be taken
const MIMIC_FORM_TIME := 12.0
const MIMIC_FORM_DMG := 0.12
const MIMIC_SATIETY := 2.5      # seconds of digestion before the next form can be worn

# ---- rank ladders (race + class abilities level through use) ----
var xp := 0
var race_rank := 1
var class_rank := 1
var gear := {}
var _base := {}

var _attack_cd := 0.0
var _lunge_t := 0.0            # sword: forward step carried by the cleave
var _lunge_dir := Vector2.ZERO
var _lunge_power := 0.0
var _recoil_t := 0.0           # gun: the fan shoves the body back a step
var _recoil_dir := Vector2.ZERO
var _recoil_power := 0.0
var _commit := 0.0             # sword: dash locked out while the heavy swing lands
var snare_time := 0.0          # jungle spores / asylum wails slow the legs
var snare_mult := 1.0
var _dash_cd := 0.0
var _dash_time := 0.0
## Dash-end settle: a short compress + forward skid after the burst stops, so the
## dash lands instead of snapping to a dead stop.
const SETTLE_TIME := 0.16
var _settle_t := 0.0
## Normalised direction a blow came FROM; the hit pose recoils away from it.
var _hit_dir := Vector2.ZERO
var _dash_dir := Vector2.ZERO
var _iframes := 0.0
var _pvp_grace := 0.0        # a fresh drop cannot be jumped the instant it lands
var _last_hitter := 0        # peer id of the rival who last landed a swing, 0 if none
var team_id := 0             # 0 = unplaced: nobody can hit this crawler and it hits nobody
var pvp_kills := 0
var _atk_latch := false
var _dash_latch := false
var _flash := 0.0
var _step_beat := 0.0        # footstep cadence while walking
var _shake := 0.0
var _cam: Camera2D
var _cam_lead := Vector2.ZERO

# ---- active kit: Q casts the class spell, E fires the race active ----
var spell_cd := 0.0
var spell_cd_max := 1.0
var race_cd := 0.0
var race_cd_max := 1.0
var buff_time := 0.0
var _buff_dmg := 0.0
var _buff_speed := 0.0
var ward_time := 0.0            # a Ward Scroll: damage taken is halved while it burns
var reveal_time := 0.0          # a Reveal Scroll: the dark gives way further out
const CAM_ZOOM := 1.32   # closer than the old 1.12 (Chase, 2026-12-25: the view sat too far out)

var _cast_latch := false
var _race_latch := false

func _ready() -> void:
    add_to_group("player")
    collision_layer = 1
    collision_mask = 2                      # walls only: the hero walks through mobs and crew
    var wall_shape := CollisionShape2D.new()
    var wall_circle := CircleShape2D.new()
    wall_circle.radius = 13.0
    wall_shape.shape = wall_circle
    add_child(wall_shape)
    if is_bot:
        return                      # the crew borrows the human's camera
    _cam = Camera2D.new()
    add_child(_cam)
    ## A rigid cam on the hero reads cheap: every 8-way step snaps the whole
    ## world. A touch of smoothing plus a lead in the aim direction makes the
    ## frame feel authored instead of welded to the body.
    _cam.position_smoothing_enabled = true
    _cam.position_smoothing_speed = 9.0
    ## 1.0 is the "I can see the whole floor" framing, and it makes a 26px hero
    ## read as a piece of scenery. 1.12 puts the body back in charge of the frame
    ## without losing the room - the AAA read is a close camera, not a wide one.
    _cam.zoom = Vector2(CAM_ZOOM, CAM_ZOOM)
    _cam.make_current()

## Classifies one input event: 1 = the pointer steered (moved or clicked), 0 = a hand
## device spoke (key, pad button, stick), -1 = nothing that should change the aim.
## A touch-emulated click is -1: the thumbpad owns the aim while touch is live.
static func aim_source_of(event: InputEvent) -> int:
    if event is InputEventMouse:
        if event.device == InputEvent.DEVICE_ID_EMULATION:
            return -1
        if event is InputEventMouseMotion:
            return 1 if (event as InputEventMouseMotion).relative.length_squared() > 9.0 else -1
        return 1 if event.is_pressed() else -1
    if event is InputEventJoypadMotion:
        return 0 if absf((event as InputEventJoypadMotion).axis_value) > 0.3 else -1
    if event is InputEventKey or event is InputEventJoypadButton:
        return 0 if event.is_pressed() else -1
    return -1

func _input(event: InputEvent) -> void:
    if is_bot or not use_mouse_aim:
        return
    match aim_source_of(event):
        1:
            aim_by_mouse = true
            _pointer_idle = 0.0
        0:
            if _pointer_idle >= POINTER_IDLE_SEC:
                aim_by_mouse = false

func _physics_process(delta: float) -> void:
    _attack_cd = max(0.0, _attack_cd - delta)
    _pointer_idle += delta
    _dash_cd = max(0.0, _dash_cd - delta)
    _iframes = max(0.0, _iframes - delta)
    invuln = _iframes > 0.0
    _pvp_grace = max(0.0, _pvp_grace - delta)
    _flash = max(0.0, _flash - delta)
    _shake = max(0.0, _shake - delta)
    spell_cd = max(0.0, spell_cd - delta)
    race_cd = max(0.0, race_cd - delta)
    if mimic_lock > 0.0:
        mimic_lock = max(0.0, mimic_lock - delta)
    if mimic_time > 0.0:
        mimic_time = max(0.0, mimic_time - delta)
        if mimic_time == 0.0 and mimic_dmg > 0.0:
            mimic_dmg = 0.0
            mimic_kind = ""
            mimic_attack = {}
            mimic_lock = MIMIC_SATIETY
            if Juice != null and is_inside_tree():
                Juice.burst(get_parent(), global_position, Color(0.72, 0.72, 0.78), 8, 40.0, 0.35)
            _apply_ranks()
    if buff_time > 0.0:
        buff_time = max(0.0, buff_time - delta)
        if buff_time == 0.0 and (_buff_dmg > 0.0 or _buff_speed > 0.0):
            _buff_dmg = 0.0
            _buff_speed = 0.0
            _apply_ranks()
    if ward_time > 0.0:
        ward_time = max(0.0, ward_time - delta)
    if reveal_time > 0.0:
        reveal_time = max(0.0, reveal_time - delta)
    _aim_hold = max(0.0, _aim_hold - delta)

    if use_mouse_aim and aim_by_mouse and not is_bot and not Pad.touch_active:
        var to_mouse := get_global_mouse_position() - global_position
        if to_mouse.length() > 8.0 and _aim_hold <= 0.0:
            facing = to_mouse.normalized()

    # Actions, not keycodes: the same names carry WASD, the arrow keys, a left stick
    # and a d-pad, so a pad and the on-screen overlay feed this with no extra branches.
    var dir: Vector2 = ai.dir if is_bot else Pad.move_vec()
    if dir != Vector2.ZERO and (not use_mouse_aim or not aim_by_mouse or Pad.touch_active):
        if is_bot or _aim_hold <= 0.0:
            facing = ai.face if is_bot else dir.normalized()
    if dir != Vector2.ZERO:
        anim_phase = fmod(anim_phase + delta * 9.0, 4.0)
        idle_clock = 0.0
        _step_beat -= delta
        if _step_beat <= 0.0 and health > 0:
            _step_beat = (0.30 if snare_time <= 0.0 else 0.46) * (2.0 if _dash_time > 0.0 else 1.0)
            if Sfx != null:
                Sfx.play("footstep", -16.0, 0.12)
    else:
        anim_phase = 0.0
        idle_clock += delta
    # Animation state machine: advance one-shot action states, then fall back to
    # idle/walk. One-shots (attack/dash/cast/hit/death) are never overridden by
    # movement, so an action visibly plays out before the walk cycle resumes.
    if _anim_state != "":
        _anim_t += delta
        if _anim_progress() >= 1.0:
            _anim_state = ""
            _anim_dur = 0.0
    if anim_state == "idle" or anim_state == "walk":
        anim_state = "walk" if dir != Vector2.ZERO else "idle"

    var atk: bool = ai.atk if is_bot else Input.is_action_pressed("attack")
    if atk and not _atk_latch:
        _atk_latch = true
        attack()
    elif not atk:
        _atk_latch = false

    var dsh: bool = ai.dash if is_bot else Input.is_action_pressed("dash")
    if dsh and not _dash_latch:
        _dash_latch = true
        dash()
    elif not dsh:
        _dash_latch = false

    var cst: bool = ai.spell if is_bot else Input.is_action_pressed("cast")
    if cst and not _cast_latch:
        _cast_latch = true
        cast_class_spell()
    elif not cst:
        _cast_latch = false

    var rct: bool = ai.race if is_bot else Input.is_action_pressed("race_active")
    if rct and not _race_latch:
        _race_latch = true
        cast_race_active()
    elif not rct:
        _race_latch = false

    if _dash_time > 0.0:
        _dash_time = max(0.0, _dash_time - delta)
        velocity = _dash_dir * speed * 2.6
        if _dash_time == 0.0:
            _settle_t = SETTLE_TIME
            if health > 0 and is_inside_tree():
                if Juice != null:
                    Juice.dash_trail(get_parent(), global_position - _dash_dir * 30.0, global_position, Color(0.55, 0.8, 1.0, 0.8), 3)
                    Juice.ring(get_parent(), global_position + Vector2(0, 8), Color(0.6, 0.85, 1.0, 0.7), 26.0, 0.24, 2.0)
                SparkleFX.burst(get_parent(), global_position + Vector2(0, 8), "fx/dust", 1.0, 0.4, Color(0.8, 0.86, 1.0))
    else:
        velocity = dir.normalized() * speed * (snare_mult if snare_time > 0.0 else 1.0)
        if _lunge_t > 0.0:
            velocity += _lunge_dir * _lunge_power
        if _recoil_t > 0.0:
            velocity += _recoil_dir * _recoil_power
    _lunge_t = max(0.0, _lunge_t - delta)
    _recoil_t = max(0.0, _recoil_t - delta)
    _commit = max(0.0, _commit - delta)
    _settle_t = max(0.0, _settle_t - delta)
    snare_time = max(0.0, snare_time - delta)
    move_and_slide()

    # Inside the safehouse interior the room is the world: clamp the body to it.
    if room_rect != Rect2():
        global_position = global_position.clamp(room_rect.position, room_rect.end)

    if _flash > 0.0:
        modulate = Color(2.4, 0.6, 0.6)
    elif invuln:
        modulate = Color(1, 1, 1, 0.55)
    else:
        modulate = Color.WHITE
    if _cam:
        ## the camera leans toward what you are looking at (and a little further
        ## when you are moving), so threats ahead get more frame than your heels
        var want_lead: Vector2 = facing * (30.0 if velocity.length() > 20.0 else 15.0)
        _cam_lead = _cam_lead.lerp(want_lead, clampf(delta * 4.5, 0.0, 1.0))
        var total_shake: float = maxf(_shake, Juice.shake if Juice != null else 0.0)
        var jolt := Vector2.ZERO
        if total_shake > 0.0:
            jolt = Juice.shake_pixels() + Vector2(randf_range(-5.0, 5.0), randf_range(-5.0, 5.0)) * _shake
        _cam.offset = _cam_lead + jolt
    queue_redraw()

## ---- Animation state machine helpers ----------------------------------------
## Start a one-shot animation state. Attacks/dashes/casts/hits/deaths all route
## through here so _draw() can pose the doll and the VFX hooks fire consistently.
func _set_anim(state: String, dur: float) -> void:
    _anim_state = state
    _anim_t = 0.0
    _anim_dur = maxf(dur, 0.01)
    anim_state = state

## Normalised 0..1 progress through the current one-shot (0.0 when neutral).
func _anim_progress() -> float:
    if _anim_dur <= 0.0:
        return 0.0
    return clampf(_anim_t / _anim_dur, 0.0, 1.0)

## Weapon-family accent colour used by the attack VFX (muzzle / slash / arcane).
func _weapon_glow() -> Color:
    match weapon_family:
        "gun":
            return Color(1.0, 0.85, 0.4)
        "magic":
            return Color(0.6, 0.75, 1.0)
        _:
            return Color(0.9, 0.9, 0.95)

## Fire the death state + VFX once, when health hits zero.
func _begin_death() -> void:
    _set_anim("death", 0.5)
    if Juice != null and is_inside_tree():
        Juice.death_burst(get_parent(), global_position, Color(0.9, 0.3, 0.3))
        SparkleFX.burst(get_parent(), global_position + Vector2(0, -10), "fx/boom", 1.2, 0.45, Color(1.0, 0.5, 0.4), true)

## Fire the current weapon. Returns how many enemies were hit. Respects cooldown.
## AUTO-TARGET. A strike starts on the nearest live body that is ALREADY in reach
## instead of exactly where the thumb pointed. The assist cone widens with the input:
## pointer aim 50 degrees, a stick 100, the touch pad the whole circle (nearest body in
## reach, any bearing). It never reaches farther than the weapon does, bots are skipped
## (they aim for themselves), and Options > AUTO-TARGET turns it off.
var _aim_hold := 0.0

func _assist(reach: float) -> void:
    _aim_hold = 0.0
    if is_bot or not GameState.setting("autoaim"):
        return
    var cone := 360.0 if Pad.touch_active else (100.0 if not (use_mouse_aim and aim_by_mouse) else 50.0)
    var best_to := Vector2.ZERO
    var best_d := INF
    for body in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("party_hero"):
        if not is_instance_valid(body):
            continue
        var to: Vector2 = body.global_position - global_position
        var radius: float = float(body.hit_radius) if "hit_radius" in body else 14.0
        if to.length() > reach + radius or to.length() > best_d:
            continue
        if int(body.health if "health" in body else body.hp) <= 0:
            continue
        if cone < 360.0 and absf(facing.angle_to(to)) > deg_to_rad(cone * 0.5):
            continue
        best_d = to.length()
        best_to = to
    if best_to != Vector2.ZERO:
        facing = best_to.normalized()
        # Only a stick or the pad holds the line between strikes; a pointer keeps the aim.
        if not (use_mouse_aim and aim_by_mouse) or Pad.touch_active:
            _aim_hold = 0.45

## While a worn form holds, the corpse's own strike lands instead: fast corpses
## flurry, heavy ones slam, casters spit bolts.
func attack() -> int:
    if _attack_cd > 0.0:
        return 0
    var mimic_style := ""
    var dmg: int
    if mimic_time > 0.0 and not mimic_attack.is_empty():
        mimic_style = String(mimic_attack.get("style", ""))
        _attack_cd = float(mimic_attack.get("cd", 0.5)) * cooldown_mult
        dmg = int(round(float(mimic_attack.get("dmg", 12.0)) * dmg_mult))
    else:
        var s: Dictionary = FAMILY_STATS[weapon_family]
        _attack_cd = float(s["cooldown"]) * cooldown_mult
        dmg = int(round(float(s["damage"]) * dmg_mult * float(weapon_mult.get(weapon_family, 1.0))))
    if mimic_style != "":
        _assist(200.0 if mimic_style == "bolt" else 90.0)
    else:
        _assist(float(FAMILY_STATS[weapon_family].get("range", 70.0)))
    if mimic_style == "bolt":
        _mimic_bolt()
        return 0
    if Sfx != null:
        if mimic_style != "":
            Sfx.play("swing", -2.0)
        elif weapon_family == "gun":
            Sfx.play("arrow", -3.0)
        elif weapon_family == "magic":
            Sfx.play("cast", -4.0)
        else:
            Sfx.play("cleave" if randf() < 0.35 else "swing", -2.0)
    _set_anim("attack", 0.22)
    if Juice != null and is_inside_tree():
        if mimic_style == "slam":
            var mc: Color = mimic_attack.get("color", Color(0.95, 0.55, 0.3))
            Juice.ring(get_parent(), global_position + facing * 20.0, mc, 46.0, 0.3, 4.0)
            Juice.shake_for(0.4)
            Juice.slash_arc(get_parent(), global_position + facing * 12.0, facing, mc, 0.26, 34.0)
        elif mimic_style == "flurry":
            var fc: Color = mimic_attack.get("color", Color(0.6, 0.95, 0.55))
            Juice.slash_arc(get_parent(), global_position + facing * 12.0, facing, fc, 0.14, 18.0)
        else:
            var glow := _weapon_glow()
            if weapon_family == "gun":
                Juice.burst(get_parent(), global_position + facing * 20.0, glow, 6, 24.0, 0.16)
                SparkleFX.burst(get_parent(), global_position + facing * 26.0, "fx/impact", 0.5, 0.16, glow.lightened(0.3), true)
            elif weapon_family == "magic":
                Juice.ring(get_parent(), global_position, glow, 30.0, 0.22, 2.0)
            else:
                Juice.slash_arc(get_parent(), global_position + facing * 12.0, facing, glow)
                SparkleFX.burst(get_parent(), global_position + facing * 22.0, "fx/slash", 1.15, 0.24, glow.lightened(0.15), true)
    var fam := "mimic" if mimic_style != "" else weapon_family
    match fam:
        "gun":
            return _volley(dmg)
        "magic":
            var cooked: Array = _arc_pass(dmg, Vector2.ZERO, false)
            return cooked.size() + _chain(cooked, dmg)
        _:
            var cut: Array = _arc_pass(dmg, Vector2.ZERO, false)
            if fam == "sword":
                _lunge(float(FAMILY_STATS["sword"].get("lunge", 190.0)))
            return cut.size()

## GUN: a fan of `pellets`, each shot its own line, and each line only ever lands on
## its NEAREST body. Fanned at one target it still counts once; fired point-blank into
## a crowd it counts once per pellet. The fan also shoves the shooter back a step.
func _volley(dmg: int) -> int:
    var s: Dictionary = FAMILY_STATS["gun"]
    var n := int(s.get("pellets", 3))
    var spread := float(s.get("spread", 8.0))
    var hits := 0
    for i in range(n):
        var off := 0.0 if n <= 1 else lerpf(-spread, spread, float(i) / float(n - 1))
        var aim: Vector2 = facing.rotated(deg_to_rad(off))
        if Juice != null and is_inside_tree():
            Juice.burst(get_parent(), global_position + aim * 26.0, _weapon_glow(), 3, 44.0, 0.12)
        var landed: Array = _arc_pass(dmg, aim, true)
        hits += landed.size()
        if is_inside_tree():
            var tip: Vector2 = global_position + aim * 190.0
            for le in landed:
                if is_instance_valid(le):
                    tip = (le as Node2D).global_position + Vector2(0, -12.0)
                    break
            SparkleFX.burst(get_parent(), tip, "fx/arrow_hit", 0.75, 0.22, _weapon_glow().lightened(0.4), true)
    _recoil_t = 0.10
    _recoil_dir = -facing
    _recoil_power = float(s.get("recoil", 130.0))
    return hits

## MAGIC: the burst does not end where it started. From the last body it cooked, the
## spell jumps to the nearest untouched thing, twice, at a discount.
func _chain(cooked: Array, dmg: int) -> int:
    if cooked.is_empty():
        return 0
    var s: Dictionary = FAMILY_STATS["magic"]
    var hops := int(s.get("hops", 2))
    var reach := float(s.get("hop_range", 170.0))
    var frac := float(s.get("hop_frac", 0.55))
    var seen: Array = []
    for n in cooked:
        if is_instance_valid(n):
            seen.append(n)
    if seen.is_empty():
        return 0
    var from: Vector2 = (seen[seen.size() - 1] as Node2D).global_position
    var extra := 0
    for i in range(hops):
        var best: Node2D = null
        var bd := reach * reach
        for e in get_tree().get_nodes_in_group("enemies"):
            if seen.has(e) or e.ghost:
                continue
            var d: float = from.distance_squared_to(e.global_position)
            if d < bd:
                bd = d
                best = e
        if best == null:
            break
        if Juice != null and is_inside_tree():
            Juice.burst(get_parent(), (from + best.global_position) * 0.5, Color(0.72, 0.86, 1.0), 5, 30.0, 0.14)
            Juice.burst(get_parent(), best.global_position, Color(0.85, 0.92, 1.0), 4, 26.0, 0.12)
        best.take_damage(maxi(1, int(round(float(dmg) * frac))), from)
        seen.append(best)
        from = best.global_position
        extra += 1
    return extra

## SWORD: the cleave commits. A short forward step rides the swing and the dash is
## locked out for the wind-down, so a whiffed heavy is a real cost, not a free reset.
func _lunge(power: float) -> void:
    _lunge_t = 0.12
    _lunge_dir = facing
    _lunge_power = power
    _commit = float(FAMILY_STATS["sword"].get("commit", 0.14))

## One resolution pass over everything the strike can touch. Empty `aim` means the
## body's facing. `nearest_only` keeps just the closest target in each pool (gun
## pellets), otherwise everything caught in the arc takes it (cleave, burst).
func _arc_pass(dmg: int, aim: Vector2, nearest_only: bool) -> Array:
    var out: Array = []
    var picked: Array = []
    for e in get_tree().get_nodes_in_group("enemies"):
        if attack_hits(e.global_position, e.hit_radius, aim):
            picked.append(e)
    if nearest_only:
        picked = _nearest(picked)
    for e in picked:
        if e.ghost:
            # the host owns enemy hp; a client only asks it to apply damage
            Net.report_hit(e.net_id, dmg, global_position)
        else:
            e.take_damage(dmg, global_position)
    out.append_array(picked)
    # Local crew: friendly fire is ON -- a stray swing lands on a teammate, and a
    # crewmate you flatten remembers it. The grudge ledger is real.
    if not is_bot:
        var crew: Array = []
        for h in get_tree().get_nodes_in_group("player"):
            if h == self or not h.is_bot or h.health <= 0:
                continue
            if attack_hits(h.global_position, 16.0, aim):
                crew.append(h)
        if nearest_only:
            crew = _nearest(crew)
        for h in crew:
            h.take_damage(dmg, global_position, hero_name)
        out.append_array(crew)
    # rival crawlers: same arc, but the swing is only a request - the host vets the
    # team table, and a fireteam can never be split by a stray swing
    var rivals: Array = []
    for h in get_tree().get_nodes_in_group("party_hero"):
        if not ("hp" in h) or int(h.hp) <= 0:
            continue
        if not Teams.can_hurt(team_id, int(h.team)):
            continue
        if Net.pact_harmless(Net.my_id(), int(h.net_id)):
            continue                                   # a sworn truce: the swing passes through
        if attack_hits(h.global_position, 14.0, aim):
            rivals.append(h)
    if nearest_only:
        rivals = _nearest(rivals)
    for h in rivals:
        Net.pvp_hit(int(h.net_id), dmg, global_position.x, global_position.y)
    out.append_array(rivals)
    return out

## The single closest body of a set - what a pellet line actually lands on.
func _nearest(nodes: Array) -> Array:
    if nodes.size() < 2:
        return nodes
    var best: Node2D = nodes[0]
    var bd := global_position.distance_squared_to(best.global_position)
    for i in range(1, nodes.size()):
        var d: float = global_position.distance_squared_to((nodes[i] as Node2D).global_position)
        if d < bd:
            bd = d
            best = nodes[i]
    return [best]

## Pure geometry: is a target inside this strike's range + facing arc?
## A worn form measures by the corpse's own reach and gait. A non-zero `aim` overrides
## the facing, which is how a fanned pellet asks "what is on MY line".
func attack_hits(target: Vector2, target_radius: float, aim: Vector2 = Vector2.ZERO) -> bool:
    var to := target - global_position
    var dist := to.length()
    var f: Vector2 = aim if aim.length() > 0.0001 else facing
    if mimic_time > 0.0 and not mimic_attack.is_empty():
        if dist > float(mimic_attack.get("range", 40.0)) + target_radius:
            return false
        if dist <= 0.001:
            return true
        return absf(rad_to_deg(f.angle_to(to))) <= float(mimic_attack.get("arc", 120.0)) * 0.5
    var s: Dictionary = FAMILY_STATS[weapon_family]
    if dist > float(s["range"]) + target_radius:
        return false
    if dist <= 0.001:
        return true
    var ang := absf(rad_to_deg(f.angle_to(to)))
    return ang <= float(s["arc_deg"]) * 0.5

## The worn corpse's ranged strike: a bolt of its colour, straight downrange.
func _mimic_bolt() -> void:
    var c: Color = mimic_attack.get("color", Color(0.6, 0.75, 1.0))
    if Juice != null and is_inside_tree():
        Juice.burst(get_parent(), global_position + facing * 14.0, c, 5, 50.0, 0.25)
    var b := CastScript.new()
    b.launch(get_parent(), self, {
        "kind": "bolt",
        "dmg": float(mimic_attack.get("dmg", 15.0)) * dmg_mult,
        "speed": 540.0, "pierce": 1, "color": c,
    }, facing)

## Slow the legs for a beat. Spores root you in place, asylum wails drag your feet;
## the slow is on MOVEMENT only, so you keep your swing and your dash to answer it.
func snare(dur: float, mult: float = 0.45) -> void:
    snare_time = maxf(snare_time, dur)
    snare_mult = clampf(mult, 0.1, 1.0)

func dash() -> bool:
    if _dash_cd > 0.0 or _dash_time > 0.0 or _commit > 0.0:
        return false
    _dash_cd = 0.9
    _dash_time = 0.16
    _iframes = maxf(_iframes, 0.28)
    invuln = _iframes > 0.0
    _dash_dir = facing
    _set_anim("dash", 0.16)
    if Juice != null:
        var dash_from := global_position
        var dash_to := global_position + _dash_dir * 44.0
        Juice.dash_afterimages(get_parent(), dash_from, dash_to, Color(0.55, 0.82, 1.0, 0.45), 3, 0.25)
        Juice.dust_puff(get_parent(), dash_from, 4, 12.0, 0.28)
        Juice.dust_puff(get_parent(), dash_to, 4, 12.0, 0.28)
        Juice.dash_trail(get_parent(), global_position - _dash_dir * 22.0, global_position + _dash_dir * 44.0, Color(0.55, 0.8, 1.0), 5)
        Juice.burst(get_parent(), global_position, Color(0.55, 0.8, 1.0), 8, 60.0, 0.3)
        SparkleFX.burst(get_parent(), global_position + Vector2(0, 6), "fx/dust", 0.95, 0.34, Color(0.85, 0.9, 1.0))
    return true

# ---- active kit -------------------------------------------------------
## Name shown on the HUD for the Q slot.
func class_spell_name() -> String:
    return String(Spells.class_cast(class_id, class_rank).get("name", "-"))

## Name shown on the HUD for the E slot.
func race_active_name() -> String:
    return String(Spells.race_cast(race_id, race_rank).get("name", "-"))

## F / right mouse: cast the class signature spell along the aim direction.
func cast_class_spell() -> bool:
    if spell_cd > 0.0 or health <= 0:
        return false
    var d := Spells.class_cast(class_id, class_rank)
    spell_cd_max = float(d["cd"])
    spell_cd = spell_cd_max
    _assist(260.0)
    var c := CastScript.new()
    c.launch(get_parent(), self, d, facing)
    _set_anim("cast", 0.3)
    if d.get("maw", false):
        # GNAW: the whole room feels the maw open
        _shake = 1.6
        if Juice != null and is_inside_tree():
            Juice.shake_for(0.9)
            Juice.ring(get_parent(), global_position + facing * 30.0,
                d.get("color", Color.WHITE), 70.0, 0.4, 5.0)
        if Sfx != null:
            Sfx.play("slam", -1.0)
    elif Juice != null and is_inside_tree():
        Juice.cast_glow(get_parent(), global_position, d.get("color", Color.WHITE))
    if is_inside_tree():
        SparkleFX.burst(get_parent(), global_position + Vector2(0, -8), "fx/cast_ring", 1.25, 0.42, d.get("color", Color.WHITE).lightened(0.25), true)
    Achievements.note("spells")
    return true

## C: fire the race active. Heals/buffs/blinks land on us, novas on the room.
func cast_race_active() -> bool:
    if race_cd > 0.0 or health <= 0:
        return false
    var d := Spells.race_cast(race_id, race_rank)
    race_cd_max = float(d["cd"])
    race_cd = race_cd_max
    _assist(260.0)
    var c := CastScript.new()
    c.launch(get_parent(), self, d, facing)
    _set_anim("cast", 0.3)
    if Juice != null and is_inside_tree():
        Juice.cast_glow(get_parent(), global_position, d.get("color", Color.WHITE))
    if is_inside_tree():
        SparkleFX.burst(get_parent(), global_position + Vector2(0, -8), "fx/cast_ring", 1.25, 0.42, d.get("color", Color.WHITE).lightened(0.25), true)
    Achievements.note("race_acts")
    return true

func give_iframes(t: float) -> void:
    _iframes = maxf(_iframes, t)
    invuln = _iframes > 0.0

## Overclock and friends: timed multipliers that ride on top of ranks + gear.
func add_buff(dmg_bonus: float, speed_bonus: float, time: float) -> void:
    _buff_dmg = dmg_bonus
    _buff_speed = speed_bonus
    buff_time = time
    _apply_ranks()

## Catfolk Nine Lives: get back up once per run at a fraction of max HP.
func revive(frac: float) -> void:
    health = max(1, int(round(float(max_health) * frac)))
    _iframes = 1.5
    invuln = true
    _flash = 0.2
    health_changed.emit(health, max_health)

## Blood Pact and other on-kill heals funnel through here.
## Snapshot the base build so rank-ups can be re-applied from a clean slate.
func snapshot_base() -> void:
    _base = {
        "hp": max_health, "speed": speed,
        "dmg": dmg_mult, "taken": dmg_taken_mult,
        "weapon": weapon_mult.duplicate(),
        "heal_on_kill": heal_on_kill, "burst": race_burst,
        "gold": gold_mult, "cd": cooldown_mult, "revives": revives,
        "drop": extra_drop,
    }
    race_rank = Defs.rank_for(xp)
    class_rank = race_rank
    _apply_ranks()

## Award XP (kills). Returns true when a rank landed, so the caller can fanfare.
func add_xp(n: int) -> bool:
    if n <= 0 or _base.is_empty():
        return false
    xp += n
    var nr := Defs.rank_for(xp)
    if nr <= race_rank:
        return false
    race_rank = nr
    class_rank = nr
    _apply_ranks()
    ranked_up.emit(nr)
    return true

## Recompute stats from the base snapshot plus every rank delta.
func _apply_ranks() -> void:
    if _base.is_empty():
        return
    var old_max := max_health
    max_health = int(_base["hp"])
    speed = float(_base["speed"])
    dmg_mult = float(_base["dmg"])
    dmg_taken_mult = float(_base["taken"])
    weapon_mult = (_base["weapon"] as Dictionary).duplicate()
    heal_on_kill = int(_base["heal_on_kill"])
    race_burst = float(_base["burst"])
    gold_mult = float(_base["gold"])
    cooldown_mult = float(_base["cd"])
    revives = int(_base["revives"])
    extra_drop = float(_base.get("drop", 0.0))
    var steps := race_rank - 1
    if steps > 0:
        # A mimic build shares one id between race and class - apply its
        # signature once, not twice.
        var perk_ids := [race_id]
        if class_id != race_id:
            perk_ids.append(class_id)
        for id in perk_ids:
            var info := Defs.rank_info(id)
            apply_stat_bundle(info.get("per", {}), float(steps))
            if info.has("revive_rank") and race_rank >= int(info["revive_rank"]):
                revives += 1
    # gear plugs in on the same axis, so ranks and loot stack cleanly
    for slot in gear.keys():
        var it: Dictionary = gear[slot]
        apply_stat_bundle(it.get("per", {}), 1.0)
        if it.has("family"):
            weapon_family = String(it["family"])
    if _buff_dmg > 0.0:
        dmg_mult *= 1.0 + _buff_dmg
    # Vault ranks ride the same axis as race/class ranks and gear.
    if GameState != null:
        max_health += int(round(GameState.vault_bonus("hp")))
        dmg_mult *= 1.0 + GameState.vault_bonus("dmg")
        gold_mult += GameState.vault_bonus("gold")
        speed *= 1.0 + GameState.vault_bonus("speed")
    if _buff_speed > 0.0:
        speed *= 1.0 + _buff_speed
    # the shape you wear hits harder: a kill pays out twice if you keep eating
    if mimic_time > 0.0 and mimic_dmg > 0.0:
        dmg_mult *= 1.0 + mimic_dmg
    health = clampi(health + maxi(0, max_health - old_max), 1, max_health)
    health_changed.emit(health, max_health)

## One place where additive stat bundles (rank deltas, gear mods) land.
func apply_stat_bundle(per: Dictionary, mul: float) -> void:
    for k in per.keys():
        var v = float(per[k]) * mul
        match String(k):
            "hp": max_health += int(round(v))
            "speed": speed += v
            "dmg": dmg_mult += v
            "taken": dmg_taken_mult = maxf(0.25, dmg_taken_mult + v)
            "gold": gold_mult += v
            "heal_on_kill": heal_on_kill += int(round(v))
            "burst": race_burst += v
            "cd": cooldown_mult = maxf(0.35, cooldown_mult + v)
            "drop": extra_drop = clampf(extra_drop + v, 0.0, 0.95)
            "sword", "gun", "magic": weapon_mult[k] = float(weapon_mult[k]) + v

## Mimic: a kill lets you wear the corpse. Refreshes on every kill, so a
## chain-eater never drops the form. Ignored by every other class.
## The worn corpse also LENDS ITS STRIKE: fast things flurry, heavy things
## slam, casters spit bolts. When the form slips, a fresh corpse must be taken.
func mimic_copy(kind: String) -> void:
    if class_id != "mimic" or kind == "" or mimic_lock > 0.0:
        return
    var fresh := kind != mimic_kind or mimic_time <= 0.0
    mimic_kind = kind
    mimic_time = MIMIC_FORM_TIME
    mimic_dmg = MIMIC_FORM_DMG * (1.0 + 0.15 * float(maxi(0, class_rank - 1)))
    mimic_attack = _strike_profile(kind)
    _apply_ranks()
    if fresh and Juice != null and is_inside_tree():
        Juice.burst(get_parent(), global_position, Color(0.95, 0.78, 0.32), 10, 64.0, 0.4)

## Pure: the strike a worn corpse lends. Flurry / slam / bolt; {} = your own steel.
static func _strike_profile(kind: String) -> Dictionary:
    match kind:
        "skitter", "crawler", "hound", "bat", "rat", "sporeling", "wisp", "ghoul":
            return {"style": "flurry", "dmg": 8.0, "cd": 0.24, "range": 40.0, "arc": 130.0,
                "color": Color(0.6, 0.95, 0.55)}
        "brute", "sentinel", "golem", "ogre", "revenant":
            return {"style": "slam", "dmg": 24.0, "cd": 0.6, "range": 56.0, "arc": 160.0,
                "color": Color(0.95, 0.55, 0.3)}
        "cultist", "husk", "mimic":
            return {"style": "bolt", "dmg": 15.0, "cd": 0.5, "range": 320.0, "arc": 10.0,
                "color": Color(0.6, 0.75, 1.0)}
    return {}

## Equip a full slot->item map and re-derive every stat from the base snapshot.
func set_gear(g: Dictionary) -> void:
    gear = g.duplicate(true)
    if not _base.is_empty():
        _apply_ranks()

func heal(n: int) -> void:
    if n <= 0 or health <= 0:
        return
    health = min(max_health, health + n)
    health_changed.emit(health, max_health)

## A rival crawler's swing, already vetted by the host. Kept apart from take_damage
## so a monster cannot be given PvP standing and a rival cannot be given a monster's
## damage multiplier by accident.
func take_pvp_damage(amount: int, from_team: int = -1, from_id: int = 0, _from: Vector2 = Vector2.ZERO) -> bool:
    if health <= 0 or invuln or sheltered:
        return false
    if _pvp_grace > 0.0:
        return false                  # drop protection: a fresh crawler gets a breath
    if from_team >= 0 and not Teams.can_hurt(team_id, from_team):
        return false                  # the local guard, in case a table went stale
    var pboard: float = Rules.mult("damage_taken") if Rules != null else 1.0
    amount = maxi(1, int(round(float(amount) * dmg_taken_mult * pboard)))
    if ward_time > 0.0:
        amount = maxi(1, int(round(float(amount) * 0.5)))
    if GameState != null:
        amount = maxi(1, amount - int(round(GameState.vault_bonus("armor"))))
    health = max(0, health - amount)
    _last_hitter = from_id
    _iframes = 0.4
    invuln = true
    _flash = 0.12
    _shake = 1.0
    if _from != Vector2.ZERO:
        _hit_dir = (global_position - _from).normalized()
    _set_anim("hit", 0.18)
    hurt.emit()
    if Sfx != null:
        Sfx.play("hurt", 0.0)
    if Juice != null and is_inside_tree():
        Juice.damage_hit(get_parent(), global_position + Vector2(0, -18), amount, false, true)
    health_changed.emit(health, max_health)
    if health == 0:
        _begin_death()
        died.emit()
    return true

## Land on a new floor: fresh drop protection and the team the host put us on.
func join_drop(team: int, grace: float = 3.0) -> void:
    team_id = team
    _pvp_grace = maxf(_pvp_grace, grace)

func take_damage(amount: int, _from: Vector2 = Vector2.ZERO, by_name: String = "") -> void:
    if by_name != "":
        last_hit_by = by_name
    if _from != Vector2.ZERO:
        _hit_dir = (global_position - _from).normalized()
    if invuln or sheltered or stasis:
        return                # a doorway is a doorway: nothing reaches you here
    var board: float = Rules.mult("damage_taken") if Rules != null else 1.0
    amount = int(round(float(amount) * dmg_taken_mult * board))
    if ward_time > 0.0:
        amount = maxi(1, int(round(float(amount) * 0.5)))
    if GameState != null:
        amount = maxi(1, amount - int(round(GameState.vault_bonus("armor"))))
    health = max(0, health - amount)
    _iframes = 0.6
    invuln = true
    _flash = 0.12
    _shake = 1.0
    if _from != Vector2.ZERO:
        _hit_dir = (global_position - _from).normalized()
    _set_anim("hit", 0.18)
    hurt.emit()
    if Sfx != null:
        Sfx.play("hurt", 0.0)
    if Juice != null and is_inside_tree():
        Juice.damage_hit(get_parent(), global_position + Vector2(0, -18), amount, false, true)
        if health > 0 and _from != Vector2.ZERO:
            var from_dir := -_hit_dir if _hit_dir != Vector2.ZERO else (_from - global_position).normalized()
            Juice.hurt_arc(get_parent(), global_position, from_dir, amount)
    health_changed.emit(health, max_health)
    if health == 0:
        _begin_death()
        died.emit()

func _draw() -> void:
    # every body gets a shadow on the brick; without it the doll reads as pasted on
    Ground.contact(self, 19.0, 0.42, 0.38, Vector2(0.0, 2.0))
    # Pose reactions driven by the animation state machine. The doll is drawn by
    # Looks.draw_hero from the walk phase + facing; these offsets/scales layer the
    # current action (attack lunge, dash lean, cast pulse, hit flinch, death
    # collapse) on top so every action is visible, not just walking.
    var pose_at := Vector2.ZERO
    ## 1.34 rather than 1.18: the doll is the thing the player looks at for hours;
    ## at the old size it sat below the wall slabs and read as scenery
    var pose_s := 1.34
    var prog := _anim_progress()
    match anim_state:
        "attack":
            pose_at = facing * (7.0 * sin(prog * PI))
            pose_s = 1.34 + 0.10 * sin(prog * PI)
        "dash":
            pose_at = facing * (6.0 * sin(prog * PI))
        "cast":
            pose_s = 1.34 + 0.09 * sin(prog * PI)
        "hit":
            ## Recoil AWAY from the blow: a short directional snap plus a hair of
            ## shake, and a small squash that says "that landed".
            var hk: float = sin(prog * PI)
            pose_at = _hit_dir * (7.0 * hk) + Vector2(randf_range(-1.2, 1.2), randf_range(-1.2, 1.2))
            pose_s = 1.34 * (1.0 - 0.06 * hk)
        "death":
            pose_s = 1.34 * (1.0 - 0.06 * prog)
    ## Dash-end settle: after the burst stops, the body skids a couple of pixels
    ## forward and squashes before springing back to its full height.
    if _settle_t > 0.0:
        var st: float = _settle_t / SETTLE_TIME
        pose_at += facing * (5.0 * st * st)
        pose_s *= 1.0 - 0.08 * st * st
    # Idle life: a breathing rise/fall + a hair of sway, killed the instant the
    # hero moves or plays a one-shot so it never fights the walk cycle.
    if idle_clock > 0.0 and anim_state == "":
        pose_at += Vector2(sin(idle_clock * 1.7) * 0.5, -sin(idle_clock * 2.4) * 0.9)
        pose_s *= 1.0 + 0.012 * sin(idle_clock * 2.4)
    if mimic_time > 0.0 and mimic_kind != "" and SpriteSheets.draw_mob(self, pose_at, 1.22, mimic_kind, facing, anim_phase):
        # still a hero underneath: a gold devour-ring so the form reads as worn,
        # not as a hostile mob standing in your shoes
        var t := 1.0 - mimic_time / MIMIC_FORM_TIME
        draw_arc(Vector2.ZERO, 21.0, -0.5, TAU - 0.5, 28, Color(0.95, 0.78, 0.32, 0.45 + 0.25 * sin(t * 12.0)), 2.0)
        return
    Looks.draw_hero(self, pose_at, pose_s, look, facing, race_id, anim_phase, gender, true, anim_state, _anim_progress(), weapon_family, _hit_dir)
    if anim_state == "cast":
        # a rising rune-ring under a caster so the cast reads at a glance
        var cr := 14.0 + 12.0 * prog
        draw_arc(Vector2.ZERO, cr, 0.0, TAU, 24, Color(0.8, 0.65, 1.0, 0.55 * (1.0 - prog)), 2.0)
    if mimic_time > 0.0:
        var t2 := 1.0 - mimic_time / MIMIC_FORM_TIME
        draw_arc(Vector2.ZERO, 21.0, -0.5, TAU - 0.5, 28, Color(0.95, 0.78, 0.32, 0.45 + 0.25 * sin(t2 * 12.0)), 2.0)


## Slow top-up while resting in your own house. Fractions are banked so even a
## gentle rate eventually lands whole hit points.
func rest_tick(amount: float) -> void:
    if health <= 0 or health >= max_health:
        _rest_acc = 0.0
        return
    _rest_acc += amount
    var whole := int(floor(_rest_acc))
    if whole <= 0:
        return
    _rest_acc -= float(whole)
    health = mini(max_health, health + whole)
    health_changed.emit(health, max_health)

## Full heal: used by the safehouse hearth and party revives.
func heal_full() -> void:
    health = max_health
