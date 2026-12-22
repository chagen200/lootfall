extends Node
const Boot := preload("res://scripts/Boot.gd")
## THE KICK — the two frames that make a hit feel like a hit.
##
## Hitstop freezes the world for a few dozen milliseconds on impact, then time
## snaps back. Camera shake is measured in "trauma" that decays on a curve, so a
## crit kicks harder than a jab and a boss slam rattles the whole screen.
## Floating numbers are spawned here so every caller agrees on the look.

var shake := 0.0            # 0..1 trauma, decays every frame
var _freeze_until := 0      # real-world ms; Engine.time_scale is pinned until then
var _freeze_scale := 1.0
var enabled := true         # the selftest turns this off so timing stays honest

const SHAKE_DECAY := 1.9
const MAX_PIXELS := 9.0

func _ready() -> void:
    if Boot.skipped("Juice"): return
    process_mode = Node.PROCESS_MODE_ALWAYS

func _process(delta: float) -> void:
    if _freeze_until > 0 and Time.get_ticks_msec() >= _freeze_until:
        _freeze_until = 0
        Engine.time_scale = _freeze_scale
    if shake > 0.0:
        shake = maxf(0.0, shake - SHAKE_DECAY * delta)

## Freeze the world briefly. Real time, not game time — otherwise it never ends.
func hitstop(ms: int, scale: float = 0.08) -> void:
    if not enabled:
        return
    _freeze_scale = 1.0
    Engine.time_scale = scale
    _freeze_until = Time.get_ticks_msec() + maxi(ms, 1)

func shake_for(amount: float) -> void:
    if not enabled:
        return
    shake = clampf(maxf(shake, amount), 0.0, 1.0)

## Pixels to offset the camera by; squared so small hits barely move.
func shake_pixels() -> Vector2:
    var s := shake * shake
    return Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * MAX_PIXELS * s

## A number that floats up and dies. World space: parent it to the arena.
func number(parent: Node, pos: Vector2, text: String, color: Color = Color.WHITE, size: int = 20) -> void:
    if not is_instance_valid(parent):
        return
    var l := Label.new()
    l.text = text
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", color)
    l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
    l.add_theme_constant_override("shadow_offset_x", 2)
    l.add_theme_constant_override("shadow_offset_y", 2)
    l.position = pos + Vector2(randf_range(-7.0, 7.0), -14.0)
    l.z_index = 50
    parent.add_child(l)
    var t := create_tween()
    t.set_parallel(true)
    t.tween_property(l, "position:y", l.position.y - 34.0, 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
    t.tween_property(l, "modulate:a", 0.0, 0.55).set_ease(Tween.EASE_IN)
    t.chain().tween_callback(l.queue_free)

## Convenience: a clean hit on an enemy.
func damage_hit(parent: Node, pos: Vector2, dmg: int, crit: bool = false, is_player_damage: bool = false) -> void:
    if is_player_damage:
        number(parent, pos, "-%d" % dmg, Color(1.0, 0.35, 0.32), 22)
        shake_for(0.42)
        hitstop(45, 0.14)
        return
    if crit:
        number(parent, pos, "%d!" % dmg, Color(1.0, 0.85, 0.25), 30)
        shake_for(0.30)
        hitstop(70, 0.07)
    else:
        number(parent, pos, str(dmg), Color(0.95, 0.95, 0.95), 20)
        shake_for(0.14)
        hitstop(32, 0.10)
