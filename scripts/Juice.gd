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
    if not GameState.setting("shake"):
        return
    shake = clampf(maxf(shake, amount), 0.0, 1.0)

## Pixels to offset the camera by; squared so small hits barely move.
func shake_pixels() -> Vector2:
    var s := shake * shake
    return Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * MAX_PIXELS * s

## A number that floats up and dies. World space: parent it to the arena.
func number(parent: Node, pos: Vector2, text: String, color: Color = Color.WHITE, size: int = 20) -> void:
    if not enabled:
        return
    if not GameState.setting("numbers"):
        return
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
        burst(parent, pos, Color(1.0, 0.4, 0.35), 8, 26.0, 0.3)
        shake_for(0.42)
        hitstop(45, 0.14)
        return
    if crit:
        var s := get_node_or_null("/root/Sfx")
        if s != null:
            s.play("crit", -2.0)
        number(parent, pos, "%d!" % dmg, Color(1.0, 0.85, 0.25), 30)
        burst(parent, pos, Color(1.0, 0.8, 0.3), 14, 38.0, 0.4)
        ring(parent, pos, Color(1.0, 0.8, 0.35), 44.0, 0.4)
        shake_for(0.30)
        hitstop(70, 0.07)
    else:
        number(parent, pos, str(dmg), Color(0.95, 0.95, 0.95), 20)
        burst(parent, pos, Color(0.95, 0.9, 0.8), 6, 22.0, 0.28)
        shake_for(0.14)
        hitstop(32, 0.10)

## ---- vector juice: shards and shockwaves -----------------------------------
## Code-drawn, no assets, no particle systems: a burst is N tiny spinning
## Polygon2D shards flung outward on tweens; a ring is a Line2D circle that
## widens and fades. Both free themselves, so callers never manage them.

func burst(parent: Node, pos: Vector2, color: Color, count := 10, reach := 30.0, life := 0.35) -> void:
    if not enabled or not is_instance_valid(parent):
        return
    for i in count:
        var shard := Polygon2D.new()
        var s := randf_range(1.5, 3.4)
        shard.polygon = PackedVector2Array([
            Vector2(-s, -s), Vector2(s, -s * 0.55), Vector2(s * 0.7, s), Vector2(-s * 0.8, s * 0.6)])
        shard.color = color
        shard.position = pos
        shard.z_index = 40
        parent.add_child(shard)
        var ang := randf() * TAU
        var d := randf_range(reach * 0.4, reach)
        var tw := create_tween()
        tw.set_parallel(true)
        tw.tween_property(shard, "position", pos + Vector2(cos(ang), sin(ang)) * d, life) \
            .set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
        tw.tween_property(shard, "rotation", randf_range(-9.0, 9.0), life)
        tw.tween_property(shard, "modulate:a", 0.0, life).set_ease(Tween.EASE_IN)
        tw.chain().tween_callback(shard.queue_free)

func ring(parent: Node, pos: Vector2, color: Color, to_radius := 48.0, life := 0.45, width := 3.0) -> void:
    if not enabled or not is_instance_valid(parent):
        return
    var pts := PackedVector2Array()
    for i in 25:
        var a := TAU * float(i) / 24.0
        pts.append(Vector2(cos(a), sin(a)))
    var l := Line2D.new()
    l.points = pts
    l.closed = true
    l.width = width / maxf(to_radius, 1.0)   # local units: lands at ~width px at full scale
    l.default_color = color
    l.position = pos
    l.scale = Vector2.ONE * to_radius * 0.25
    l.z_index = 39
    parent.add_child(l)
    var tw := create_tween()
    tw.set_parallel(true)
    tw.tween_property(l, "scale", Vector2.ONE * to_radius, life) \
        .set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
    tw.tween_property(l, "modulate:a", 0.0, life).set_ease(Tween.EASE_IN)
    tw.chain().tween_callback(l.queue_free)

## A shaft of light standing up out of the floor - what a secret looks like the
## moment it finally gives itself away. Widens as it fades, so it reads as a
## breath of light rather than a hard beam. World space.
func beam(parent: Node, pos: Vector2, color: Color, life := 0.9, height := 200.0, width := 26.0) -> void:
    if not enabled or not is_instance_valid(parent):
        return
    var shaft := Polygon2D.new()
    shaft.polygon = PackedVector2Array([
        Vector2(-width * 0.5, 0.0), Vector2(width * 0.5, 0.0),
        Vector2(width * 0.20, -height), Vector2(-width * 0.20, -height)])
    shaft.color = Color(color.r, color.g, color.b, 0.40)
    shaft.position = pos
    shaft.z_index = 41
    parent.add_child(shaft)
    var tw := create_tween()
    tw.set_parallel(true)
    tw.tween_property(shaft, "scale", Vector2(1.55, 1.16), life).set_ease(Tween.EASE_OUT)
    tw.tween_property(shaft, "modulate:a", 0.0, life).set_ease(Tween.EASE_IN)
    tw.chain().tween_callback(shaft.queue_free)

## ---- action juice: swings, casts, dashes, deaths ---------------------------
## Code-drawn action effects so every ability reads on screen with no assets.
## Each effect frees itself, so callers never manage them. All world-space.

## A melee swing: a crescent arc that blooms in front of the attacker, sweeps
## a little, and fades. Colour is the weapon glow so it matches the look.
func slash_arc(parent: Node, pos: Vector2, dir: Vector2, color: Color, life := 0.2, radius := 24.0) -> void:
    if not enabled or not is_instance_valid(parent):
        return
    var pts := PackedVector2Array()
    var span := 2.2
    var n := 16
    for i in n:
        var a := -span * 0.5 + span * float(i) / float(n - 1)
        pts.append(Vector2(cos(a), sin(a)) * radius)
    var l := Line2D.new()
    l.points = pts
    l.width = 3.0
    l.default_color = color
    l.antialiased = true
    l.position = pos + dir * radius * 0.35
    l.rotation = dir.angle()
    l.z_index = 41
    parent.add_child(l)
    var tw := create_tween()
    tw.set_parallel(true)
    tw.tween_property(l, "scale", Vector2.ONE * 1.3, life).set_ease(Tween.EASE_OUT)
    tw.tween_property(l, "rotation", dir.angle() + 0.5, life).set_ease(Tween.EASE_OUT)
    tw.tween_property(l, "modulate:a", 0.0, life).set_ease(Tween.EASE_IN)
    tw.chain().tween_callback(l.queue_free)

## A cast: a pulsing ring at the feet plus rising motes in the slot colour.
func cast_glow(parent: Node, pos: Vector2, color: Color, life := 0.42) -> void:
    if not enabled or not is_instance_valid(parent):
        return
    ring(parent, pos + Vector2(0, -4), color, 30.0, life, 2.0)
    for i in 7:
        var m := Polygon2D.new()
        var s := randf_range(1.2, 2.6)
        m.polygon = PackedVector2Array([Vector2(-s, 0), Vector2(0, -s), Vector2(s, 0), Vector2(0, s)])
        m.color = color
        m.position = pos + Vector2(randf_range(-9, 9), randf_range(-3, 5))
        m.z_index = 41
        parent.add_child(m)
        var tw := create_tween()
        tw.set_parallel(true)
        var rise_to := m.position + Vector2(0, -randf_range(16, 30))
        tw.tween_property(m, "position", rise_to, life).set_ease(Tween.EASE_OUT)
        tw.tween_property(m, "modulate:a", 0.0, life).set_ease(Tween.EASE_IN)
        tw.chain().tween_callback(m.queue_free)

## A dash: fading after-image ghosts strung along the travelled path.
func dash_trail(parent: Node, from: Vector2, to: Vector2, color: Color, count := 5) -> void:
    if not enabled or not is_instance_valid(parent):
        return
    for i in count:
        var t := float(i + 1) / float(count + 1)
        var g := Polygon2D.new()
        var w := 6.5
        var h := 10.5
        g.polygon = PackedVector2Array([Vector2(-w, -h), Vector2(w, -h), Vector2(w, h), Vector2(-w, h)])
        g.color = color
        g.modulate = Color(1, 1, 1, 0.45)
        g.position = from.lerp(to, t)
        g.z_index = 38
        parent.add_child(g)
        var tw := create_tween()
        tw.tween_property(g, "modulate:a", 0.0, 0.3).set_ease(Tween.EASE_IN)
        tw.chain().tween_callback(g.queue_free)

## A death: a dissolving bloom — shards, two rings, and a heavy kick.
func death_burst(parent: Node, pos: Vector2, color: Color) -> void:
    if not enabled or not is_instance_valid(parent):
        return
    burst(parent, pos, color, 20, 50.0, 0.65)
    ring(parent, pos, color, 56.0, 0.5, 3.0)
    ring(parent, pos, Color(1, 1, 1, 0.7), 30.0, 0.34, 2.0)
    shake_for(0.5)
    hitstop(60, 0.1)
