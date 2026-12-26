extends CanvasLayer
## The readout. Everything the player has to know lives on the four edges of the
## screen - never in the middle of the arena where the fight is. A top strip, a
## vitals card, a quest card, and a bottom rail:
##
##   top strip ....... floor + place, clock, kills, carried or credits, AP (one line)
##   top-left ........ vitals card: build, a drawn HP bar, ability chips
##   left, under it .. quest card: what to do next, done lines struck out
##   bottom-left ..... what you carry (gold pill, pack slots, Gatekeeper's boxes)
##   bottom-centre ... the crossroads line while you stand on the pad
##   bottom-right .... radar, with the party count above it
##
## F1 cycles three pre-made layouts (spread / focus / cinema); the choice is saved.
## The verb list is a switch too: F2, or Options > KEY HINTS (GameState.hud_hints).

const Items := preload("res://scripts/Items.gd")
const Themes := preload("res://scripts/Themes.gd")
const HudBar := preload("res://scripts/HudBar.gd")
const HudChip := preload("res://scripts/HudChip.gd")
const HudTracker := preload("res://scripts/HudTracker.gd")

const LAYOUTS := ["spread", "focus", "cinema"]

const CARD_BG := Color(0.028, 0.032, 0.046, 0.80)
const CARD_EDGE := Color(0.32, 0.36, 0.46, 0.55)

var clock
var floor_mgr
var player
var kills := 0
var kills_goal := 10
var carried := 0
var pack := {}              # consumable id -> count, shown as slots 1-4
var boxes := 0              # unopened Gatekeeper's boxes
var boss = null
var build := ""
var ranks := ""
var contracts := ""
var next_step := ""         # one line the game wants in the quest log ("OPEN THE VAULT")
var layout := "spread"

var radar: Control = null

var _strip: Panel
var _strip_lbl: Label
var _vitals: Control
var _vitals_box: VBoxContainer
var _build_lbl: Label
var _hp_bar: Control
var _chips: HBoxContainer
var _chip_spell: Control
var _chip_race: Control
var _tracker                        # HudTracker.gd, untyped on purpose: it has no class_name
var _track_t := 0.0
var _track_world := Vector2.INF
var _ranks_lbl: Label

var _quest: Control
var _quest_box: VBoxContainer
var _quest_rows: Array[Label] = []

var _gold_pill: Panel
var _gold_lbl: Label
var _pack_lbl: Label
var _box_lbl: Label
var _keys: Label
var _hints_last := true       # what the rail was last stacked around
var _nudge_t := -1.0          # counts down to the one-time "hints went quiet" note
var _rail: Control
var _rail_box: VBoxContainer

var _msg: Label
var _msg_bg: Panel
var _msg_t := 0.0
var _tick_acc := 0.0   # ~15 Hz budget for text/layout work
var _hp_last := ""

var _gate_plate: Panel
var _gate: Label
var _gate_t := 0.0
var _gate_live := false

var _boss_bar: Control
var _boss_name: Label

var _team: Label
var _rules: Label
var _party: Label

## Lift HUD text off the map art: a hard one-pixel drop shadow, so a line never
## competes with an exit ring or a bright floor tile sitting behind it.
const SHADOW := Color(0.02, 0.03, 0.05, 0.95)
static func _shadow(l: Label) -> void:
    if l == null:
        return
    l.add_theme_color_override("font_shadow_color", SHADOW)
    l.add_theme_constant_override("shadow_offset_x", 1)
    l.add_theme_constant_override("shadow_offset_y", 1)
    l.add_theme_constant_override("outline_size", 0)

func _mk_label(px: int, col: Color) -> Label:
    var l := Label.new()
    l.add_theme_font_size_override("font_size", px)
    l.add_theme_color_override("font_color", col)
    _shadow(l)
    return l

## A plate the cards sit on. Half-transparent ink with a hairline border reads as
## part of the frame instead of a bright rectangle parked over the dungeon.
func _card_style(sb: StyleBoxFlat) -> void:
    sb.bg_color = CARD_BG
    sb.border_color = CARD_EDGE
    sb.set_border_width_all(1)
    sb.set_corner_radius_all(8)

func _mk_card(w: float) -> Panel:
    var p := Panel.new()
    p.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var sb := StyleBoxFlat.new()
    _card_style(sb)
    p.add_theme_stylebox_override("panel", sb)
    p.custom_minimum_size = Vector2(w, 0)
    return p

## A card that measures itself: PanelContainer grows to its child's minimum, so a
## wrapped line or a new quest row can never spill past the plate's bottom edge.
func _mk_auto_card(w: float) -> PanelContainer:
    var p := PanelContainer.new()
    p.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var sb := StyleBoxFlat.new()
    _card_style(sb)
    sb.set_content_margin_all(9)
    p.add_theme_stylebox_override("panel", sb)
    p.custom_minimum_size = Vector2(w, 0)
    return p

func _ready() -> void:
    add_to_group("hud")         # options screen reaches in here to swap presets live
    layout = String(GameState.hud_layout)
    if not (layout in LAYOUTS):
        layout = "spread"

    # --- top strip -----------------------------------------------------------
    _strip = Panel.new()
    _strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var ssb := StyleBoxFlat.new()
    ssb.bg_color = Color(0.026, 0.030, 0.044, 0.86)
    ssb.border_color = Color(0.30, 0.34, 0.44, 0.6)
    ssb.set_border_width_all(1)
    ssb.set_corner_radius_all(7)
    _strip.add_theme_stylebox_override("panel", ssb)
    add_child(_strip)
    _strip_lbl = _mk_label(15, Color(0.86, 0.89, 0.96))
    _strip.add_child(_strip_lbl)

    # --- vitals card ---------------------------------------------------------
    _vitals = _mk_auto_card(248)
    add_child(_vitals)
    _vitals_box = VBoxContainer.new()
    _vitals_box.add_theme_constant_override("separation", 6)
    _vitals_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _vitals.add_child(_vitals_box)

    _build_lbl = _mk_label(13, Color(0.62, 0.74, 0.86))
    _vitals_box.add_child(_build_lbl)

    _hp_bar = HudBar.new()
    _hp_bar.custom_minimum_size = Vector2(0, 26)
    _hp_bar.segments = 10
    _hp_bar.label_px = 13
    _vitals_box.add_child(_hp_bar)

    _chips = HBoxContainer.new()
    _chips.add_theme_constant_override("separation", 8)
    _chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _vitals_box.add_child(_chips)
    _chip_spell = HudChip.new()
    _chip_spell.custom_minimum_size = Vector2(46, 46)
    _chip_spell.key_label = "F"
    _chip_spell.tint = Color(0.55, 0.72, 1.0)
    _chips.add_child(_chip_spell)
    _chip_race = HudChip.new()
    _chip_race.custom_minimum_size = Vector2(46, 46)
    _chip_race.key_label = "C"
    _chip_race.tint = Color(0.98, 0.72, 0.42)
    _chips.add_child(_chip_race)

    _ranks_lbl = _mk_label(12, Color(0.72, 0.66, 0.95))
    _ranks_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _vitals_box.add_child(_ranks_lbl)

    # --- quest card ----------------------------------------------------------
    _quest = _mk_auto_card(248)
    add_child(_quest)
    _quest_box = VBoxContainer.new()
    _quest_box.add_theme_constant_override("separation", 3)
    _quest_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _quest.add_child(_quest_box)
    var head := _mk_label(12, Color(0.55, 0.62, 0.74))
    head.text = "OBJECTIVE"
    _quest_box.add_child(head)
    for i in 7:
        var q := _mk_label(13, Color(0.84, 0.88, 0.94))
        q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        q.visible = false
        _quest_rows.append(q)
        _quest_box.add_child(q)

    # --- quest arrow ---------------------------------------------------------
    _tracker = HudTracker.new()
    add_child(_tracker)

    # --- carried gold pill ---------------------------------------------------
    _gold_pill = _mk_card(0)
    add_child(_gold_pill)
    _gold_lbl = _mk_label(14, Color(1.0, 0.82, 0.3))
    _gold_pill.add_child(_gold_lbl)

    # --- bottom-left rail ----------------------------------------------------
    # One plate for everything the pack says, so no line floats bare over the floor.
    _rail = _mk_auto_card(0)
    add_child(_rail)
    _rail_box = VBoxContainer.new()
    _rail_box.add_theme_constant_override("separation", 2)
    _rail_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _rail.add_child(_rail_box)

    _pack_lbl = _mk_label(14, Color(0.66, 0.9, 0.76))
    _rail_box.add_child(_pack_lbl)
    _box_lbl = _mk_label(14, Color(0.98, 0.84, 0.40))
    _rail_box.add_child(_box_lbl)

    _keys = _mk_label(12, Color(0.40, 0.47, 0.56))
    _keys.text = "[B] shop   [H] safehouse   [Q] descend   [E] extract\n[F] forge   [V] pact   [P] party   [O] options   [F1] layout   [F2] keys   [M] sound"

    _rail_box.add_child(_keys)

    _team = _mk_label(14, Color(0.62, 0.78, 0.9))
    _team.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    add_child(_team)

    _rules = _mk_label(13, Color(0.95, 0.82, 0.4))
    _rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    add_child(_rules)

    _party = _mk_label(13, Color(0.55, 0.78, 0.76))
    _party.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    add_child(_party)

    # --- message banner ------------------------------------------------------
    _msg_bg = Panel.new()
    _msg_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var plate := StyleBoxFlat.new()
    plate.bg_color = Color(0.028, 0.032, 0.046, 0.88)
    plate.border_color = Color(0.30, 0.34, 0.42, 0.75)
    plate.set_border_width_all(1)
    plate.set_corner_radius_all(6)
    _msg_bg.add_theme_stylebox_override("panel", plate)
    _msg_bg.visible = false
    add_child(_msg_bg)

    _msg = _mk_label(18, Color(0.94, 0.96, 1.0))
    _msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _msg.text = ""
    add_child(_msg)

    # --- crossroads line -----------------------------------------------------
    _gate_plate = Panel.new()
    _gate_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var gsb := StyleBoxFlat.new()
    gsb.bg_color = Color(0.03, 0.05, 0.04, 0.84)
    gsb.border_color = Color(0.35, 0.55, 0.42, 0.7)
    gsb.set_border_width_all(1)
    gsb.set_corner_radius_all(6)
    _gate_plate.add_theme_stylebox_override("panel", gsb)
    _gate_plate.visible = false
    add_child(_gate_plate)
    _gate = _mk_label(17, Color(0.66, 0.92, 0.74))
    _gate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _gate_plate.add_child(_gate)

    # --- boss bar ------------------------------------------------------------
    _boss_name = _mk_label(17, Color(0.95, 0.7, 0.7))
    _boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _boss_name.text = ""
    _boss_name.visible = false
    add_child(_boss_name)
    _boss_bar = HudBar.new()
    _boss_bar.segments = 0
    _boss_bar.pulse = false
    _boss_bar.tint = Color(0.86, 0.24, 0.30)
    _boss_bar.visible = false
    add_child(_boss_bar)

    var radar_script := load("res://scripts/Radar.gd")
    if radar_script != null:
        radar = radar_script.new()
        radar.name = "Radar"
        add_child(radar)

    apply_layout(layout, false)
    # The first dive that opens without the verb list says where it went, once.
    # A capture forcing the list off is not a player meeting the quiet, so it stays mute.
    if GameState.qa_hints < 0 and not GameState.hud_hints() and not GameState.settings.has("hud_hints") and GameState.descents == 2:
        _nudge_t = 3.0

## Three arrangements of the same cards. `announce` says the name on screen, so
## cycling with F1 tells you what you landed on instead of silently reshuffling.
func apply_layout(name: String, announce: bool = true) -> void:
    layout = name if name in LAYOUTS else "spread"
    if announce:
        GameState.set_hud_layout(layout)
    _refresh_anchors()
    if announce:
        show_message("HUD LAYOUT: %s" % layout.to_upper(), 1.6)

func cycle_layout() -> void:
    var i := LAYOUTS.find(layout)
    apply_layout(LAYOUTS[(i + 1) % LAYOUTS.size()])

# F2, or Options > KEY HINTS. The pick is saved, so a slim frame stays slim.
func toggle_hints() -> void:
    var on: bool = not GameState.hud_hints()
    GameState.set_setting("hud_hints", on)
    show_message("KEY HINTS %s%s" % ["ON" if on else "OFF", "" if layout != "cinema" else "  (the cinema layout hides the rail)"], 1.8)

## Layouts only move whole cards; each card keeps its own size and its own contents,
## so a preset can never clip a line off a plate.
func _refresh_anchors() -> void:
    if _vitals == null:
        return
    var v: Vector2 = get_viewport().get_visible_rect().size
    var w := v.x
    var h := v.y
    _quest.visible = layout != "cinema"
    ## Measure, don't guess: the auto-cards report their own height the same frame.
    var v_h: float = _vitals.get_combined_minimum_size().y
    ## The rail sits on the floor of the screen and everything else stacks off it, so
    ## measure it before placing cards rather than after - otherwise focus mode drops
    ## the vitals card straight through it.
    var rail_h: float = _rail.get_combined_minimum_size().y if _rail.visible else 0.0
    var rail_y: float = h - rail_h - 12.0
    ## On a thumbpad layout the bottom-left corner belongs to the stick and the bottom-right
    ## to the verbs, so the pack rail climbs under the objective card and the radar tucks
    ## under the menu pill instead of sitting where the thumb lands.
    var touch: bool = is_instance_valid(Pad) and Pad.touch_active
    if touch:
        var quest_h: float = _quest.get_combined_minimum_size().y if _quest.visible else 0.0
        rail_y = _quest.position.y + quest_h + 10.0
    match layout:
        "focus":
            _vitals.position = Vector2(16, rail_y - v_h - 8)
            _quest.position = Vector2(16, 16)
        "cinema":
            _vitals.position = Vector2(16, 16)
            _quest.position = Vector2(16, 16)
        _:
            _vitals.position = Vector2(16, 16)
            _quest.position = Vector2(16, 16 + v_h + 10)
    _strip.position = Vector2(w * 0.5 - _strip.size.x * 0.5, 8)
    _keys.visible = not touch and GameState.hud_hints()      # the verbs live on the buttons now
    if radar != null:
        radar.position = Vector2(w - 184 - (24.0 if touch else 16.0), 84.0 if touch else h - 184 - 16)
    _team.position = Vector2(w - 208, h - 184 - 42)
    _team.size = Vector2(192, 22)
    _party.position = Vector2(w - 208, h - 184 - 64)
    _party.size = Vector2(192, 22)
    ## Bottom-left: the rail measures itself, and the card above it stacks off that.
    _rail.position = Vector2(16, rail_y)
    ## The gold pill rides whatever sits highest of the bottom-left stack, so focus
    ## mode (vitals directly over the rail) doesn't bury it under the vitals card.
    var pill_top: float = rail_y
    if layout == "focus":
        pill_top = _vitals.position.y
    _gold_pill.position = Vector2(16, pill_top - _gold_pill.size.y - 8)
    if layout == "cinema" and _gold_pill.visible:
        _gold_pill.visible = false   # cinema keeps only the three things you can't play without
    _rules.position = Vector2(w - 348, 16)
    _rules.size = Vector2(332, 60)
    _rules.visible = layout == "cinema" and Rules != null and Rules.is_deviant()

## Who we landed with, and how many crawlers we have put down. Blank until we drop:
## a single-player run has no rivals to name.
func show_team(text: String, tint: Color = Color(0.62, 0.78, 0.9)) -> void:
    if _team == null:
        return
    _team.text = text
    _team.add_theme_color_override("font_color", tint)

## The crossroads: once the floor is open, both doors and both stakes, always visible.
## Standing on a paid pad is the run's one real decision, so the gate names where it
## goes and exactly what is on the table. "deeper loot x1.50" alone is a number; the
## place name is what makes going down feel like going somewhere.
func show_gate(bank: int, next_floor: int, mult: float) -> void:
    if _gate == null:
        return
    _gate.text = gate_text(bank, next_floor, mult)
    _gate_live = true
    _gate_plate.visible = true

## Pure so the headless harness can read the exact line the player will see.
func gate_text(bank: int, next_floor: int, mult: float) -> String:
    var place := Themes.label(Themes.for_floor(next_floor))
    return "E  BANK %dg      |      Q  DESCEND - FLOOR %d %s  (loot x%.2f, %dg rides the dark)" % [bank, next_floor, place, mult, bank]

func hide_gate() -> void:
    _gate_live = false
    if _gate != null:
        _gate.text = ""
    if _gate_plate != null:
        _gate_plate.visible = false

## Slots read [1] Heal Potion x2 | [2] Ward Scroll - the key is the number, so the
## crawler reads the line and presses the digit without translating.
func _pack_line() -> String:
    var out := ""
    if not pack.is_empty():
        var ids: Array = pack.keys()
        ids.sort()
        for i in mini(ids.size(), 4):
            var id := String(ids[i])
            var n := int(pack[id])
            if out != "":
                out += "   "
            out += "[%d] %s" % [i + 1, Items.consumable_name(id)]
            if n > 1:
                out += " x%d" % n
    return out

func pack_counts() -> int:
    var n := 0
    for k in pack:
        n += int(pack[k])
    return n

## The box rides its own line: it is not a slot, and it wants a strongbox, not a key.
func _box_line() -> String:
    if boxes <= 0:
        return ""
    if boxes == 1:
        return "1 GATEKEEPER'S BOX - crack it at a strongbox"
    return "%d GATEKEEPER'S BOXES - crack them at a strongbox" % boxes

func show_message(text: String, seconds: float = 2.5) -> void:
    if _msg == null:
        return
    _msg.text = text
    _msg_t = seconds
    if _msg_bg:
        ## the plate hugs the words: a fixed-width bar looks like a second HUD
        var f: Font = _msg.get_theme_font("font")
        var w: float = 30.0
        if f != null:
            w = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 30.0
        w = minf(w, 1240.0)
        _msg_bg.size = Vector2(w, 30.0)
        _msg_bg.visible = true
        _msg_bg.modulate.a = 1.0

func clear_message() -> void:
    _msg_t = 0.0
    if _msg:
        _msg.text = ""
    if _msg_bg:
        _msg_bg.visible = false

## The quest log is built from live state, not from a script: what you have not done
## yet is derived from the same numbers the strip prints, so the two can never
## disagree. A contract line and a tutorial nudge ride on top of the derived rows.
func _quest_lines() -> Array:
    var out: Array = []
    var goal: int = maxi(1, kills_goal)
    out.append({"t": "SLAY THE FLOOR   %d / %d" % [mini(kills, goal), goal], "done": kills >= goal})
    var open_gate: bool = radar != null and bool(radar.gate_open)
    out.append({"t": "FIND THE STAIR DOWN", "done": open_gate})
    if clock != null:
        var t: float = float(clock.time_left)
        var mm := "%02d:%02d" % [int(t) / 60, int(t) % 60]
        out.append({"t": "BEAT THE BELL   %s" % mm, "done": false, "warn": t < 60.0})
    if carried > 0:
        out.append({"t": "BANK %dg AT THE PAD  [E]" % carried, "done": false, "gold": true})
    if boxes > 0:
        var bl := "CRACK %d GATEKEEPER'S BOX" % boxes
        if boxes > 1:
            bl += "ES"
        out.append({"t": bl, "done": false, "gold": true})
    if contracts != "":
        out.append({"t": contracts, "done": false, "dim": true})
    if next_step != "":
        out.append({"t": next_step, "done": false, "hint": true})
    return out

## Keep the quest arrow pointed at whatever the floor is asking for. Targets come from
## the game (Game.tracker_target) so the HUD never invents an objective of its own and
## never points at an exit the crawler has not actually found.
func _update_tracker(delta: float) -> void:
    if _tracker == null:
        return
    _tracker.enabled = GameState.setting("tracker")
    _track_t -= delta
    if _track_t <= 0.0:
        _track_t = 0.12
        var tg: Dictionary = {}
        var g: Node = get_parent()
        if g and g.has_method("tracker_target"):
            tg = g.tracker_target()
        _track_world = tg.get("pos", Vector2.INF)
        _tracker.caption = String(tg.get("caption", ""))
        _tracker.detail = String(tg.get("detail", ""))
        _tracker.tint = tg.get("tint", HudTracker.ACCENT)
    if _track_world == Vector2.INF:
        if OS.has_environment("LF_TRACKDBG"):
            var gg: Node = get_parent()
            print("TRACK none obj=%d exits=%d pl=%s" % [
                get_tree().get_nodes_in_group("objective").size(),
                (gg.exits.size() if gg and "exits" in gg else -1),
                (is_instance_valid(gg.player) if gg and "player" in gg else false)])
        _tracker.clear()
        return
    var vp: Vector2 = get_viewport().get_visible_rect().size
    var sp: Vector2 = get_viewport().get_canvas_transform() * _track_world
    # keep the chevron AND its caption fully on screen, clear of the top strip and rail
    var pad: Vector2 = _tracker.size * 0.5 + Vector2(6, 34)
    var box := Rect2(pad + Vector2(0, 26), vp - (pad * 2.0 + Vector2(0, 132 + 26)))
    var ctr: Vector2 = box.position + box.size * 0.5
    var on_screen: bool = box.has_point(sp)
    _tracker.on_screen = on_screen
    var half: Vector2 = box.size * 0.5
    if on_screen:
        _tracker.position = sp - _tracker.size * 0.5
        return
    var rel: Vector2 = sp - ctr
    var k := INF
    if absf(rel.x) > 0.01:
        k = minf(k, half.x / absf(rel.x))
    if absf(rel.y) > 0.01:
        k = minf(k, half.y / absf(rel.y))
    if k == INF:
        k = 0.0
    var edge: Vector2 = ctr + rel * k
    _tracker.position = edge - _tracker.size * 0.5
    _tracker.angle = (sp - edge).angle()
    if OS.has_environment("LF_TRACKDBG"):
        print("TRACK cap=%s pos=%s edge=%s ctr=%s vp=%s tpos=%s size=%s on=%s" % [
            _tracker.caption, sp, edge, ctr, vp, _tracker.position, _tracker.size, on_screen])

func _process(delta: float) -> void:
    if _strip_lbl == null:
        return
    if radar != null and floor_mgr != null:
        radar.extent = floor_mgr.arena_extent(floor_mgr.floor_num)   # the rim tracks the arena as floors tighten
    _msg_t = max(0.0, _msg_t - delta)
    _gate_t += delta
    if _nudge_t > 0.0:
        _nudge_t -= delta
        if _nudge_t <= 0.0:
            _nudge_t = -1.0
            if _msg_t <= 0.0:  # never talk over something the game is saying
                show_message("KEY HINTS OFF - F2 brings them back, O opens options", 4.0)
    if _msg and _msg_t <= 0.0:
        _msg.text = ""
        if _msg_bg:
            _msg_bg.visible = false
    elif _msg and _msg_bg:
        var fade: float = clampf(_msg_t / 0.45, 0.0, 1.0)   # last half-second bleeds out
        _msg.modulate.a = fade
        _msg_bg.modulate.a = fade * 0.96
    if _gate_plate and _gate_live:
        _gate_plate.modulate.a = 0.88 + 0.12 * absf(sin(_gate_t * 2.0))
    _update_tracker(delta)

    var t := 0.0
    if clock:
        t = clock.time_left
    var fl := 0
    if floor_mgr:
        fl = floor_mgr.floor_num
    var mins := int(t) / 60
    var secs := int(t) % 60
    var place := ""
    if floor_mgr and String(floor_mgr.theme) != "":
        place = "  " + Themes.label(String(floor_mgr.theme))
    var bits: Array[String] = []
    bits.append("FLOOR %d%s" % [fl, place])
    bits.append("CLOCK %02d:%02d" % [mins, secs])
    bits.append("KILLS %d/%d" % [kills, kills_goal])
    if carried > 0:
        bits.append("%dg CARRIED" % carried)
    else:
        bits.append("CREDITS %d" % GameState.credits)
    bits.append("AP %d" % GameState.achievement_points)
    _strip_lbl.text = "     ".join(bits)
    _strip_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45) if t < 60.0 else Color(0.86, 0.89, 0.96))
    _strip.size = _strip_lbl.get_combined_minimum_size() + Vector2(28, 10)
    _strip_lbl.position = Vector2(14, 5)
    _strip_lbl.size = _strip.size - Vector2(28, 10)

    if _build_lbl:
        var cls := ""
        if player and is_instance_valid(player) and player.has_method("class_spell_name"):
            cls = "  |  " + String(player.class_spell_name())
        _build_lbl.text = (build if build != "" else "CRAWLER") + cls

    if _ranks_lbl:
        _ranks_lbl.text = ranks

    # ability chips: the sweep and the number come straight off the player's timers
    if _chip_spell and _chip_race and player and is_instance_valid(player) and player.has_method("class_spell_name"):
        var sn := String(player.class_spell_name())
        if sn != String(_chip_spell.ability_name):
            _chip_spell.ability_name = sn
        _chip_spell.set_cd(float(player.spell_cd), float(player.spell_cd_max))
        var rn := String(player.race_active_name())
        if rn != String(_chip_race.ability_name):
            _chip_race.ability_name = rn
        _chip_race.set_cd(float(player.race_cd), float(player.race_cd_max))

    # carried / pack / boxes
    if _gold_lbl:
        var carrying: bool = carried > 0 and layout != "cinema"
        if carrying:
            _gold_lbl.text = "CARRYING %dg  -  press %s at the pad" % [carried, Pad.use_verb()]
        else:
            _gold_lbl.text = ""
        _gold_lbl.visible = carrying
        _gold_pill.visible = carrying
        _gold_pill.size = _gold_lbl.get_combined_minimum_size() + Vector2(22, 12)
        _gold_lbl.position = Vector2(11, 6)
    _pack_lbl.text = _pack_line()
    _pack_lbl.visible = _pack_lbl.text != "" and layout != "cinema"
    _box_lbl.text = _box_line()
    _box_lbl.visible = _box_lbl.text != "" and layout != "cinema"
    _keys.visible = layout != "cinema" and GameState.hud_hints()
    _rail.visible = layout != "cinema" and (_pack_lbl.visible or _box_lbl.visible or _keys.visible)
    # The rail is measured to stack the cards off it, so a flipped hint list
    # re-anchors the frame on the tick it lands on.
    if _keys.visible != _hints_last:
        _hints_last = _keys.visible
        _refresh_anchors()

    # boss
    var live_boss: bool = is_instance_valid(boss) and boss.health > 0
    _boss_name.visible = live_boss
    _boss_bar.visible = live_boss
    if live_boss:
        _boss_name.text = String(boss.boss_name).to_upper()
        if boss.max_health > 0:
            _boss_bar.set_frac(float(boss.health) / float(boss.max_health))

    if _party:
        if Net.is_online():
            _party.text = "[P] party  %d crawler%s" % [Net.peer_count(), "" if Net.peer_count() == 1 else "s"]
        else:
            _party.text = "[P] the muster"
        ## The banner sits on the same line as this prompt; step aside while it speaks.
        _party.visible = _msg_t <= 0.0 and layout != "cinema"

    if _rules:
        if Rules != null and Rules.is_deviant():
            _rules.text = "SWITCHBOARD: " + Rules.summary()
        else:
            _rules.text = ""

    # Bars are continuous: keep them on the display clock.
    # health
    if player and is_instance_valid(player):
        var frac := 0.0
        if player.max_health > 0:
            frac = float(player.health) / float(player.max_health)
        _hp_bar.tint = HudBar.health_tint(frac)
        _hp_bar.set_frac(frac)
        # set_label re-lays out the TextServer, so only speak when the number moved
        var hp_s := "HP %d / %d" % [player.health, player.max_health]
        if hp_s != _hp_last:
            _hp_last = hp_s
            _hp_bar.label_text = hp_s
            _hp_bar.set_label(hp_s)


    # Text, layout, quest rows and anchors change a few times a second at most, and
    # every one of them forces a TextServer relayout. Budget them at ~15 Hz.
    _tick_acc += delta
    if _tick_acc < 0.066:
        return
    _tick_acc = 0.0
    _tick(delta)


func _tick(delta: float) -> void:
    var t := 0.0
    if clock:
        t = clock.time_left
    var fl := 0
    if floor_mgr:
        fl = floor_mgr.floor_num
    var mins := int(t) / 60
    var secs := int(t) % 60
    var place := ""
    if floor_mgr and String(floor_mgr.theme) != "":
        place = "  " + Themes.label(String(floor_mgr.theme))
    var bits: Array[String] = []
    bits.append("FLOOR %d%s" % [fl, place])
    bits.append("CLOCK %02d:%02d" % [mins, secs])
    bits.append("KILLS %d/%d" % [kills, kills_goal])
    if carried > 0:
        bits.append("%dg CARRIED" % carried)
    else:
        bits.append("CREDITS %d" % GameState.credits)
    bits.append("AP %d" % GameState.achievement_points)
    _strip_lbl.text = "     ".join(bits)
    _strip_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45) if t < 60.0 else Color(0.86, 0.89, 0.96))
    _strip.size = _strip_lbl.get_combined_minimum_size() + Vector2(28, 10)
    _strip_lbl.position = Vector2(14, 5)
    _strip_lbl.size = _strip.size - Vector2(28, 10)

    if _build_lbl:
        var cls := ""
        if player and is_instance_valid(player) and player.has_method("class_spell_name"):
            cls = "  |  " + String(player.class_spell_name())
        _build_lbl.text = (build if build != "" else "CRAWLER") + cls

    if _ranks_lbl:
        _ranks_lbl.text = ranks

    # ability chips: the sweep and the number come straight off the player's timers
    if _chip_spell and _chip_race and player and is_instance_valid(player) and player.has_method("class_spell_name"):
        var sn := String(player.class_spell_name())
        if sn != String(_chip_spell.ability_name):
            _chip_spell.ability_name = sn
        _chip_spell.set_cd(float(player.spell_cd), float(player.spell_cd_max))
        var rn := String(player.race_active_name())
        if rn != String(_chip_race.ability_name):
            _chip_race.ability_name = rn
        _chip_race.set_cd(float(player.race_cd), float(player.race_cd_max))

    # carried / pack / boxes
    if _gold_lbl:
        var carrying: bool = carried > 0 and layout != "cinema"
        if carrying:
            _gold_lbl.text = "CARRYING %dg  -  press %s at the pad" % [carried, Pad.use_verb()]
        else:
            _gold_lbl.text = ""
        _gold_lbl.visible = carrying
        _gold_pill.visible = carrying
        _gold_pill.size = _gold_lbl.get_combined_minimum_size() + Vector2(22, 12)
        _gold_lbl.position = Vector2(11, 6)
    _pack_lbl.text = _pack_line()
    _pack_lbl.visible = _pack_lbl.text != "" and layout != "cinema"
    _box_lbl.text = _box_line()
    _box_lbl.visible = _box_lbl.text != "" and layout != "cinema"
    _keys.visible = layout != "cinema" and GameState.hud_hints()
    _rail.visible = layout != "cinema" and (_pack_lbl.visible or _box_lbl.visible or _keys.visible)
    # The rail is measured to stack the cards off it, so a flipped hint list
    # re-anchors the frame on the tick it lands on.
    if _keys.visible != _hints_last:
        _hints_last = _keys.visible
        _refresh_anchors()

    # boss
    var live_boss: bool = is_instance_valid(boss) and boss.health > 0
    _boss_name.visible = live_boss
    _boss_bar.visible = live_boss
    if live_boss:
        _boss_name.text = String(boss.boss_name).to_upper()
        if boss.max_health > 0:
            _boss_bar.set_frac(float(boss.health) / float(boss.max_health))

    if _party:
        if Net.is_online():
            _party.text = "[P] party  %d crawler%s" % [Net.peer_count(), "" if Net.peer_count() == 1 else "s"]
        else:
            _party.text = "[P] the muster"
        ## The banner sits on the same line as this prompt; step aside while it speaks.
        _party.visible = _msg_t <= 0.0 and layout != "cinema"

    if _rules:
        if Rules != null and Rules.is_deviant():
            _rules.text = "SWITCHBOARD: " + Rules.summary()
        else:
            _rules.text = ""
    _build_quest_rows()
    _fit_cards()
    _refresh_anchors()

## Same cards, measured every frame: a plate that grows with its text can never
## clip a wrapped line, and the layout maths stays one-line simple.
func _fit_cards() -> void:
    var v: Vector2 = get_viewport().get_visible_rect().size
    _vitals.size = _vitals.get_combined_minimum_size()
    _quest.size = _quest.get_combined_minimum_size()
    if _msg.visible and _msg_bg.visible:
        ## A pill sized to its words, not a band across the screen: the banner sits
        ## under the strip and stops fighting it for attention.
        var f: Font = _msg.get_theme_font("font")
        var tw: float = 320.0
        if f != null:
            tw = f.get_string_size(_msg.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
        var pw: float = minf(tw + 44.0, v.x - 48.0)
        _msg.size = Vector2(pw, 26)
        _msg.position = Vector2(v.x * 0.5 - pw * 0.5, 48)
        _msg_bg.size = Vector2(pw, 30)
        _msg_bg.position = Vector2(v.x * 0.5 - pw * 0.5, 46.0)
    if _boss_bar.visible:
        var bw: float = minf(460.0, v.x - 80.0)
        _boss_bar.position = Vector2(v.x * 0.5 - bw * 0.5, 96)
        _boss_bar.size = Vector2(bw, 18)
        _boss_name.position = Vector2(v.x * 0.5 - bw * 0.5, 66)
        _boss_name.size = Vector2(bw, 24)
    if _gate_plate.visible and _gate.text != "":
        var f: Font = _gate.get_theme_font("font")
        var gw: float = 200.0
        if f != null:
            gw = f.get_string_size(_gate.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 34.0
        gw = minf(gw, v.x - 60.0)
        _gate_plate.size = Vector2(gw, 34)
        _gate_plate.position = Vector2(v.x * 0.5 - gw * 0.5, v.y - 96)
        _gate.position = Vector2(0, 4)
        _gate.size = Vector2(gw, 26)

func _build_quest_rows() -> void:
    var lines := _quest_lines()
    for i in _quest_rows.size():
        var l: Label = _quest_rows[i]
        if i >= lines.size():
            l.visible = false
            continue
        var d: Dictionary = lines[i]
        var done := bool(d.get("done", false))
        var txt := String(d["t"])
        var col := Color(0.86, 0.90, 0.96)
        if done:
            txt = "x  " + txt
            col = Color(0.44, 0.50, 0.46)
        else:
            txt = ">  " + txt
            if bool(d.get("warn", false)):
                var a: float = 0.65 + 0.35 * absf(sin(Time.get_ticks_msec() / 220.0))
                col = Color(1.0, 0.42, 0.36, a)
            elif bool(d.get("gold", false)):
                col = Color(1.0, 0.84, 0.42)
            elif bool(d.get("dim", false)):
                col = Color(0.72, 0.66, 0.56)
            elif bool(d.get("hint", false)):
                col = Color(0.62, 0.84, 0.98)
        l.text = txt
        l.add_theme_color_override("font_color", col)
        l.visible = true
