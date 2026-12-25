extends CanvasLayer
const UIAnim := preload("res://scripts/UIAnim.gd")

## THE OPENING SCREEN — every run starts at the doors.
## A dimmed dungeon-gate backdrop, the sword-and-coin emblem breathing over it,
## the wordmark, and one instruction: descend. Any key, click, tap, or button
## drops the curtain and walks you to the muster.
##
## House rules kept: no particle systems (embers are code-drawn ColorRects on
## looping tweens), no art dependency beyond the two title PNGs, and the
## screen never blocks — it yields.

signal done

const Chrome := preload("res://scripts/Chrome.gd")
const BACKDROP := preload("res://assets/art/title/backdrop.png")
const EMBLEM := preload("res://assets/art/title/emblem.png")

const GOLD := Color(0.95, 0.83, 0.35)
const GOLD_SOFT := Color(0.95, 0.72, 0.42)
const DIM := Color(0.55, 0.55, 0.62)

const EMBLEM_POS := Vector2(500, 84)     # 280px mark, centred on 1280x720
const EMBLEM_SIZE := 280.0

var _fade: ColorRect
var _closing := false

func _ready() -> void:
    layer = 12
    add_to_group("menu_open")

    var root := Control.new()
    root.set_anchors_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_STOP
    ## A full-screen Control that STOPS the mouse without handling it swallows every
    ## tap: on a phone the title was the one screen you could not get past, because a
    ## touch never reached _unhandled_input. gui_input is where a Control that claims
    ## the mouse actually hears it - so the tap lands here and the doors open.
    root.gui_input.connect(_on_gui_input)
    add_child(root)

    _backdrop(root)
    _emblem(root)
    _wordmark(root)
    _embers(root)
    _prompt(root)

    _fade = ColorRect.new()
    _fade.set_anchors_preset(Control.PRESET_FULL_RECT)
    _fade.color = Color(0.008, 0.008, 0.016, 1.0)
    _fade.modulate.a = 0.0
    _fade.mouse_filter = Control.MOUSE_FILTER_IGNORE   # never steal the tap from the root
    root.add_child(_fade)
    Sfx.music("title")
    UIAnim.open(self)

## The gate itself: stretched over the frame, dimmed so the mark reads first.
func _backdrop(root: Control) -> void:
    var bd := TextureRect.new()
    bd.set_anchors_preset(Control.PRESET_FULL_RECT)
    bd.texture = BACKDROP
    bd.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.add_child(bd)
    var dim := ColorRect.new()
    dim.set_anchors_preset(Control.PRESET_FULL_RECT)
    dim.color = Color(0.03, 0.028, 0.05, 0.45)
    dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.add_child(dim)

## The mark: a halo that breathes behind the emblem, and the emblem floating.
func _emblem(root: Control) -> void:
    var halo := TextureRect.new()
    halo.texture = EMBLEM
    halo.size = Vector2(EMBLEM_SIZE, EMBLEM_SIZE)
    halo.position = EMBLEM_POS - Vector2(EMBLEM_SIZE * 0.06, EMBLEM_SIZE * 0.06)
    halo.pivot_offset = halo.size * 0.5
    halo.scale = Vector2(1.12, 1.12)
    halo.modulate = Color(GOLD.r, GOLD.g, GOLD.b, 0.10)
    halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.add_child(halo)
    var ht := create_tween().set_loops()
    ht.tween_property(halo, "modulate:a", 0.22, 1.9).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
    ht.tween_property(halo, "modulate:a", 0.08, 1.9).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)

    var mark := TextureRect.new()
    mark.texture = EMBLEM
    mark.size = Vector2(EMBLEM_SIZE, EMBLEM_SIZE)
    mark.position = EMBLEM_POS
    mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.add_child(mark)
    var mt := create_tween().set_loops()
    mt.tween_property(mark, "position:y", EMBLEM_POS.y - 8.0, 2.6).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
    mt.tween_property(mark, "position:y", EMBLEM_POS.y, 2.6).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)

## The wordmark: shadow copy first, gold on top, a rule beneath it.
func _wordmark(root: Control) -> void:
    var shadow := _centered_label(root, "LOOTFALL", 78, Color(0.0, 0.0, 0.0, 0.6), Vector2(0, 399))
    shadow.modulate.a = 0.6
    var word := _centered_label(root, "LOOTFALL", 78, GOLD, Vector2(0, 396))
    Chrome.rule(root, Vector2(425, 492), 430.0, Color(GOLD.r, GOLD.g, GOLD.b, 0.45), 3.0)
    var tag := _centered_label(root, "THE DUNGEON IS OPEN.", 19, DIM, Vector2(0, 502))
    tag.modulate.a = 0.9

## Code-drawn embers: small gold motes drifting up from the floor, on loops.
## No particle systems — the house rule stands.
func _embers(root: Control) -> void:
    var rng := RandomNumberGenerator.new()
    rng.randomize()
    for i in 14:
        var small := rng.randf() > 0.5
        var e := ColorRect.new()
        e.size = Vector2(3, 3) if small else Vector2(2, 2)
        e.position = Vector2(rng.randf_range(60, 1220), rng.randf_range(380, 700))
        e.color = GOLD_SOFT if rng.randf() > 0.3 else GOLD
        e.modulate.a = 0.0
        e.mouse_filter = Control.MOUSE_FILTER_IGNORE
        root.add_child(e)
        var rise := rng.randf_range(140.0, 320.0)
        var drift := rng.randf_range(-36.0, 36.0)
        var dur := rng.randf_range(3.2, 6.8)
        var t := create_tween().set_loops()
        t.tween_property(e, "position:y", e.position.y - rise, dur)
        t.parallel().tween_property(e, "position:x", e.position.x + drift, dur)
        t.parallel().tween_property(e, "modulate:a", 0.7, dur * 0.45)
        t.parallel().tween_property(e, "modulate:a", 0.0, dur * 0.55).set_delay(dur * 0.45)

## The instruction, pulsing like a torch.
func _prompt(root: Control) -> void:
    var press := _centered_label(root, "PRESS ANY KEY  —  TAP TO DESCEND", 22, GOLD, Vector2(0, 578))
    var pt := create_tween().set_loops()
    pt.tween_property(press, "modulate:a", 0.35, 1.1).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
    pt.tween_property(press, "modulate:a", 1.0, 1.1).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
    var ver := Label.new()
    ver.text = "LOOTFALL  ·  THE DOORS OPEN"
    ver.position = Vector2(1280 - 260, 688)
    ver.size = Vector2(240, 20)
    ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    ver.add_theme_font_size_override("font_size", 13)
    ver.add_theme_color_override("font_color", Color(DIM.r, DIM.g, DIM.b, 0.5))
    root.add_child(ver)

func _centered_label(root: Control, text: String, size: int, color: Color, pos: Vector2) -> Label:
    var l := Label.new()
    l.text = text
    l.position = pos
    l.size = Vector2(1280, size + 24)
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", color)
    l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.add_child(l)
    return l

## The root claims the mouse, so a tap/click arrives here. Touch becomes an emulated
## mouse button while emulate_mouse_from_touch is on (Godot's default), so the mouse
## arm is the one that matters on a phone; the raw screen-touch arm covers a build
## with that emulation switched off.
func _on_gui_input(event: InputEvent) -> void:
    if _closing:
        return
    if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
        _dismiss()
    elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
        _dismiss()

## Any input at all opens the doors. Echoes and releases are ignored.
func _unhandled_input(event: InputEvent) -> void:
    if _closing:
        return
    var pressed := false
    if event is InputEventKey:
        pressed = event.pressed and not event.echo
    elif event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventJoypadButton:
        pressed = event.pressed
    if pressed:
        _dismiss()

## The curtain: fade to black, then hand the night to the muster.
func _dismiss() -> void:
    _closing = true
    var t := create_tween()
    t.tween_property(_fade, "modulate:a", 1.0, 0.38).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
    t.tween_callback(_finish)

func _finish() -> void:
    done.emit()
    queue_free()