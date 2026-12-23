extends CanvasLayer
## Readout: floor / clock / kills / currencies, an HP bar, and a center message.

const Items := preload("res://scripts/Items.gd")
const Themes := preload("res://scripts/Themes.gd")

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

var _lbl: Label
var _hp_bg: ColorRect
var _hp_fill: ColorRect
var _hp: Label
var _gold: Label
var _ranks: Label
var _contracts: Label
var _pack: Label
var _boxes: Label
var _boss_bg: ColorRect
var _boss_fill: ColorRect
var _boss_name: Label
var _msg: Label
var _msg_bg: Panel
var _q: Label
var _e: Label
var _keys: Label
var _party: Label
var _rules: Label
var _team: Label
var _msg_t := 0.0
var radar: Control = null
var _gate: Label = null
var _gate_t := 0.0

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

func _ready() -> void:
    _lbl = Label.new()
    _lbl.position = Vector2(16, 12)
    _shadow(_lbl)
    add_child(_lbl)

    _hp_bg = ColorRect.new()
    _hp_bg.position = Vector2(16, 40)
    _hp_bg.size = Vector2(222, 16)
    _hp_bg.color = Color(0.13, 0.13, 0.16)
    add_child(_hp_bg)

    _hp_fill = ColorRect.new()
    _hp_fill.position = Vector2(18, 42)
    _hp_fill.size = Vector2(218, 12)
    _hp_fill.color = Color(0.35, 0.85, 0.45)
    add_child(_hp_fill)

    _hp = Label.new()
    _hp.position = Vector2(248, 38)
    _shadow(_hp)
    add_child(_hp)

    _gold = _stack_label(60)
    _ranks = _stack_label(82)
    _contracts = _stack_label(96)
    _pack = _stack_label(152)
    _boxes = _stack_label(174)

    _boss_bg = ColorRect.new()
    _boss_bg.position = Vector2(450, 84)
    _boss_bg.size = Vector2(380, 16)
    _boss_bg.color = Color(0.12, 0.06, 0.09)
    _boss_bg.visible = false
    add_child(_boss_bg)

    _boss_fill = ColorRect.new()
    _boss_fill.position = Vector2(452, 86)
    _boss_fill.size = Vector2(376, 12)
    _boss_fill.color = Color(0.85, 0.22, 0.28)
    _boss_fill.visible = false
    add_child(_boss_fill)

    _boss_name = Label.new()
    _boss_name.position = Vector2(450, 60)
    _boss_name.size = Vector2(380, 22)
    _boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _boss_name.add_theme_font_size_override("font_size", 18)
    _boss_name.text = "THE KEEPER"
    _boss_name.visible = false
    _shadow(_boss_name)
    add_child(_boss_name)

    _q = Label.new()
    _q.position = Vector2(16, 640)          # pinned above the key line in _process
    _q.add_theme_font_size_override("font_size", 16)
    _q.text = ""
    _shadow(_q)
    add_child(_q)

    _e = Label.new()
    _e.position = Vector2(16, 662)
    _e.add_theme_font_size_override("font_size", 16)
    _e.text = ""
    _shadow(_e)
    add_child(_e)

    _rules = Label.new()
    _rules.position = Vector2(16, 218)
    _rules.add_theme_font_size_override("font_size", 14)
    _rules.text = ""
    _shadow(_rules)
    add_child(_rules)

    _party = Label.new()
    _party.position = Vector2(16, 196)
    _party.add_theme_font_size_override("font_size", 14)
    _party.add_theme_color_override("font_color", Color(0.55, 0.78, 0.76))
    _party.text = ""
    _shadow(_party)
    add_child(_party)

    _team = Label.new()
    _team.position = Vector2(1096, 506)     # just above the radar, clear of the play area
    _team.size = Vector2(168, 22)
    _team.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    _team.add_theme_font_size_override("font_size", 15)
    _team.text = ""
    _shadow(_team)
    add_child(_team)

    _keys = Label.new()
    _keys.position = Vector2(16, 690)      # pinned to the floor of the screen in _process
    _keys.add_theme_font_size_override("font_size", 13)
    _keys.add_theme_color_override("font_color", Color(0.42, 0.50, 0.58))
    _keys.text = "[B] shop   [H] safehouse   [Q] descend   [E] extract   [G] rules"
    _shadow(_keys)
    add_child(_keys)

    ## The banner is the one line the player is meant to read mid-fight, so it sits
    ## on a plate under the top band instead of floating across the arena. Raw text
    ## over a torchlit floor competes with the monsters it is warning you about.
    _msg_bg = Panel.new()
    _msg_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var plate := StyleBoxFlat.new()
    plate.bg_color = Color(0.028, 0.032, 0.046, 0.86)
    plate.border_color = Color(0.30, 0.34, 0.42, 0.75)
    plate.set_border_width_all(1)
    plate.set_corner_radius_all(6)
    _msg_bg.add_theme_stylebox_override("panel", plate)
    _msg_bg.visible = false
    add_child(_msg_bg)

    _msg = Label.new()
    _msg.position = Vector2(0, 116)
    _msg.size = Vector2(1280, 26)
    _msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _msg.add_theme_font_size_override("font_size", 18)
    _msg.text = ""
    _shadow(_msg)
    add_child(_msg)

    _gate = Label.new()
    _gate.position = Vector2(0, 232)
    _gate.size = Vector2(1280, 26)
    _gate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _gate.add_theme_font_size_override("font_size", 18)
    _gate.add_theme_color_override("font_color", Color(0.62, 0.9, 0.72))
    _gate.text = ""
    _shadow(_gate)
    add_child(_gate)

    var radar_script := load("res://scripts/Radar.gd")
    if radar_script != null:
        radar = radar_script.new()
        radar.name = "Radar"
        radar.position = Vector2(1280 - 184, 720 - 184)
        add_child(radar)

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
    _gate.modulate.a = 0.72 + 0.28 * absf(sin(_gate_t * 2.0))

## Pure so the headless harness can read the exact line the player will see.
func gate_text(bank: int, next_floor: int, mult: float) -> String:
    var place := Themes.label(Themes.for_floor(next_floor))
    return "E  BANK %dg      |      Q  DESCEND - FLOOR %d %s  (loot x%.2f, %dg rides the dark)" % [bank, next_floor, place, mult, bank]

func hide_gate() -> void:
    if _gate != null:
        _gate.text = ""

## A readout line that is empty takes no space and holds no stale colour.
func _line(l: Label, text: String, col: Color) -> void:
    if l == null:
        return
    l.text = text
    l.visible = text != ""
    if text != "":
        l.add_theme_color_override("font_color", col)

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
                out += "  "
            out += "[%d] %s" % [i + 1, Items.consumable_name(id)]
            if n > 1:
                out += " x%d" % n
    return out

## The box rides its own line: it is not a slot, and it wants a strongbox, not a key.
func _box_line() -> String:
    if boxes <= 0:
        return ""
    if boxes == 1:
        return "1 GATEKEEPER'S BOX - crack it at a strongbox"
    return "%d GATEKEEPER'S BOXES - crack them at a strongbox" % boxes

## One label per line of the left-hand readout. Stacking them inside a single
## label cost each line its own colour: the last font override won for the whole
## block, so the pack readout painted the gold, the ranks and the contracts green.
func _stack_label(y: float) -> Label:
    var l := Label.new()
    l.position = Vector2(16, y)
    l.add_theme_font_size_override("font_size", 17)
    l.text = ""
    _shadow(l)
    add_child(l)
    return l

func show_message(text: String, seconds: float = 2.5) -> void:
    if _msg == null:
        return
    _msg.text = text
    _msg_t = seconds
    if _msg_bg:
        ## the plate hugs the words: a fixed-width bar looks like a second HUD
        var f: Font = _msg.get_theme_font("font")
        var w: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 30.0
        w = minf(w, 1240.0)
        _msg_bg.size = Vector2(w, 30.0)
        _msg_bg.position = Vector2(640.0 - w * 0.5, 114.0)
        _msg_bg.visible = true
        _msg_bg.modulate.a = 1.0

func clear_message() -> void:
    _msg_t = 0.0
    if _msg:
        _msg.text = ""
    if _msg_bg:
        _msg_bg.visible = false

func _process(delta: float) -> void:
    if _lbl == null:
        return
    if radar != null and floor_mgr != null:
        radar.extent = floor_mgr.arena_extent(floor_mgr.floor_num)   # the rim tracks the arena as floors tighten
    if _keys:
        _keys.position = Vector2(16, get_viewport().get_visible_rect().size.y - 26)   # bottom-left, clear of the message band
    _msg_t = max(0.0, _msg_t - delta)
    _gate_t += delta
    if _msg and _msg_t <= 0.0:
        _msg.text = ""
        if _msg_bg:
            _msg_bg.visible = false
    elif _msg and _msg_bg:
        var fade: float = clampf(_msg_t / 0.45, 0.0, 1.0)   # last half-second bleeds out
        _msg.modulate.a = fade
        _msg_bg.modulate.a = fade * 0.96
    if _q:
        _q.position = Vector2(16, get_viewport().get_visible_rect().size.y - 86)
    if _e:
        _e.position = Vector2(16, get_viewport().get_visible_rect().size.y - 62)

    var t := 0.0
    if clock:
        t = clock.time_left
    var fl := 0
    if floor_mgr:
        fl = floor_mgr.floor_num
    var mins := int(t) / 60
    var secs := int(t) % 60
    var tag := ""
    if build != "":
        tag = "  |  " + build
    var place := ""
    if floor_mgr and String(floor_mgr.theme) != "":
        place = "  " + Themes.label(String(floor_mgr.theme))
    _lbl.text = "Floor %d%s  |  Clock %02d:%02d  |  Kills %d/%d  |  Credits %d  |  AP %d%s" % [
        fl, place, mins, secs, kills, kills_goal, GameState.credits, GameState.achievement_points, tag]

    if _gold:
        if carried > 0:
            _gold.text = "CARRIED %dg  --  extract to bank it" % carried
            _gold.add_theme_color_override("font_color", Color(1.0, 0.82, 0.3))
        else:
            _gold.text = "carried 0g"
            _gold.add_theme_color_override("font_color", Color(0.55, 0.55, 0.6))
        _line(_ranks, ranks, Color(0.72, 0.66, 0.95))
        _line(_contracts, contracts, Color(0.95, 0.72, 0.42))
        _line(_pack, _pack_line(), Color(0.62, 0.88, 0.72))
        _line(_boxes, _box_line(), Color(0.98, 0.84, 0.40))

    var live_boss: bool = is_instance_valid(boss) and boss.health > 0
    if _boss_bg:
        _boss_bg.visible = live_boss
        _boss_fill.visible = live_boss
        _boss_name.visible = live_boss
        if live_boss and is_instance_valid(boss):
            _boss_name.text = String(boss.boss_name).to_upper()
        if live_boss and boss.max_health > 0:
            _boss_fill.size.x = 376.0 * clampf(float(boss.health) / float(boss.max_health), 0.0, 1.0)

    if _q and player and is_instance_valid(player) and player.has_method("class_spell_name"):
        var q_txt := "[F] " + String(player.class_spell_name())
        if player.spell_cd > 0.0:
            q_txt += "  %.1fs" % player.spell_cd
        _q.text = q_txt
        _q.add_theme_color_override("font_color", Color(0.55, 0.7, 1.0) if player.spell_cd <= 0.0 else Color(0.42, 0.44, 0.52))
        var e_txt := "[C] " + String(player.race_active_name())
        if player.race_cd > 0.0:
            e_txt += "  %.1fs" % player.race_cd
        _e.text = e_txt
        _e.add_theme_color_override("font_color", Color(0.95, 0.7, 0.45) if player.race_cd <= 0.0 else Color(0.42, 0.44, 0.52))

    if _rules:
        if Rules != null and Rules.is_deviant():
            _rules.text = "SWITCHBOARD: " + Rules.summary()
            _rules.add_theme_color_override("font_color", Color(0.95, 0.82, 0.4))
        else:
            _rules.text = ""

    if _party:
        if Net.is_online():
            _party.text = "[P] party  %d crawler%s" % [Net.peer_count(), "" if Net.peer_count() == 1 else "s"]
        else:
            _party.text = "[P] the muster"
        ## The banner sits on the same line as this prompt; step aside while it speaks.
        _party.visible = _msg_t <= 0.0

    if player and is_instance_valid(player):
        var frac := 0.0
        if player.max_health > 0:
            frac = float(player.health) / float(player.max_health)
        frac = clampf(frac, 0.0, 1.0)
        _hp_fill.size.x = 218.0 * frac
        _hp_fill.color = Color(0.85, 0.3, 0.3).lerp(Color(0.35, 0.85, 0.45), frac)
        _hp.text = "HP %d/%d" % [player.health, player.max_health]
