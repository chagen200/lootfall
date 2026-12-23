extends CanvasLayer

const SHOP_SCRIPT := preload("res://scripts/Shop.gd")
const BOUNTY_SCRIPT := preload("res://scripts/Bounty.gd")
const LOOK_SCRIPT := preload("res://scripts/LookScreen.gd")
const VAULT_SCRIPT := preload("res://scripts/VaultScreen.gd")
const VaultData := preload("res://scripts/Vault.gd")
## Intake lobby: the choice before every descent. Pick a race and a class.
## Keys: W/S move, A/D switch column, ENTER descend. Mouse also works.

signal started(race_id: String, class_id: String, gender: String)

const Defs := preload("res://scripts/Defs.gd")
const Chrome := preload("res://scripts/Chrome.gd")

const ROW_H := 30.0            # 11 class rows must clear the info block
const ROW_GAP := 4.0
const COL_L := 110.0
const COL_R := 690.0
const COL_W := 480.0
const ROWS_Y := 208.0

var _races: Array = []
var _classes: Array = []
var _r := 0
var _c := 0
var _col := 0
var _gender := "male"
var _race_btns: Array = []
var _class_btns: Array = []
var _form_btn: Button
var _info: Label
var _shop: Node = null
var _vault
var _look_scr
var _bounty: Node = null
var _meta: Label
var _drop_btn: Button
var _coop: Label
var _host_btn: Button
var _ip_edit: LineEdit
var _join_btn: Button

func _ready() -> void:
    layer = 10
    add_to_group("menu_open")
    Sfx.music("lobby")
    _races = Defs.race_ids()
    _classes = Defs.class_ids()
    _queue_setup.call_deferred()

    var root := Control.new()
    root.set_anchors_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_PASS
    add_child(root)

    var bg := ColorRect.new()
    bg.set_anchors_preset(Control.PRESET_FULL_RECT)
    bg.color = Color(0.045, 0.045, 0.062)
    root.add_child(bg)

    var title := Label.new()
    title.position = Vector2(COL_L, 58)
    title.size = Vector2(540, 64)
    title.text = "LOOTFALL"
    title.add_theme_font_size_override("font_size", 52)
    title.add_theme_color_override("font_color", Color(0.95, 0.83, 0.35))
    root.add_child(title)
    Chrome.rule(root, Vector2(COL_L + 2, 119), 430.0, Color(0.95, 0.83, 0.35, 0.5), 3.0)
    Chrome.glyph(root, "blade", Vector2(505, 88), Color(0.95, 0.83, 0.35, 0.85), 1.5)

    var sub := Label.new()
    sub.position = Vector2(COL_L + 4, 126)
    sub.size = Vector2(1060, 30)
    sub.text = "INTAKE  --  nobody comes back the same shape they went down as"
    sub.add_theme_font_size_override("font_size", 18)
    sub.add_theme_color_override("font_color", Color(0.55, 0.55, 0.62))
    root.add_child(sub)

    _meta = Label.new()
    _meta.position = Vector2(COL_L + 4, 150)
    _meta.size = Vector2(1060, 24)
    _meta.add_theme_font_size_override("font_size", 17)
    _meta.add_theme_color_override("font_color", Color(0.95, 0.72, 0.42))
    root.add_child(_meta)

    _header(root, "RACE", COL_L, "blade")
    _header(root, "CLASS", COL_R, "diamond")

    ## cosmetic body axis: G or this button flips male/female; never a stat
    _form_btn = Button.new()
    _form_btn.position = Vector2(COL_L + 250, 168)
    _form_btn.size = Vector2(220, 30)
    _form_btn.focus_mode = Control.FOCUS_NONE
    _form_btn.add_theme_font_size_override("font_size", 15)
    Chrome.btn(_form_btn, Color(0.09, 0.06, 0.08), Color(0.55, 0.3, 0.45))
    _form_btn.pressed.connect(_cycle_gender)
    root.add_child(_form_btn)

    for i in _races.size():
        _race_btns.append(_row(root, i, COL_L, true, i))
    for i in _classes.size():
        _class_btns.append(_row(root, i, COL_R, false, i))

    _info = Label.new()
    _info.position = Vector2(COL_L, 592)
    _info.size = Vector2(1060, 62)
    _info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _info.add_theme_font_size_override("font_size", 17)
    root.add_child(_info)

    _coop_strip(root)

    ## one click from the front door to the dungeon: a stranger never has to
    ## read a single row before something is happening
    var quick := Button.new()
    quick.text = "START A RUN"
    quick.position = Vector2(COL_R + 100, 96)
    quick.size = Vector2(280, 56)
    quick.add_theme_font_size_override("font_size", 24)
    quick.focus_mode = Control.FOCUS_NONE
    Chrome.btn(quick, Color(0.13, 0.1, 0.04), Color(0.85, 0.68, 0.25))
    quick.pressed.connect(_quick_start)
    root.add_child(quick)

    var qhint := Label.new()
    qhint.position = Vector2(COL_R + 104, 156)
    qhint.size = Vector2(280, 22)
    qhint.text = "human warden, no reading required"
    qhint.add_theme_font_size_override("font_size", 14)
    qhint.add_theme_color_override("font_color", Color(0.45, 0.45, 0.52))
    root.add_child(qhint)

    var go := Button.new()
    go.text = "GO IN"
    go.position = Vector2(COL_R + 100, 660)
    go.size = Vector2(380, 54)
    go.add_theme_font_size_override("font_size", 22)
    go.focus_mode = Control.FOCUS_NONE
    Chrome.btn(go, Color(0.05, 0.1, 0.08), Color(0.35, 0.75, 0.5))
    go.pressed.connect(_start)
    root.add_child(go)

    var hint := Label.new()
    hint.position = Vector2(COL_L, 682)
    hint.size = Vector2(640, 24)
    hint.text = "W/S select   A/D column   G form   ENTER descend   H host   B shop   Q bounties   V vault   C look"
    hint.add_theme_font_size_override("font_size", 14)
    hint.add_theme_color_override("font_color", Color(0.45, 0.45, 0.52))
    root.add_child(hint)

    _refresh()

func _header(root: Control, text: String, x: float, kind: String = "") -> void:
    var h := Label.new()
    h.position = Vector2(x + (30.0 if kind != "" else 0.0), 172)
    h.size = Vector2(COL_W, 28)
    h.text = text
    h.add_theme_font_size_override("font_size", 20)
    h.add_theme_color_override("font_color", Color(0.72, 0.68, 0.55))
    root.add_child(h)
    if kind != "":
        Chrome.glyph(root, kind, Vector2(x + 12, 186), Color(0.72, 0.68, 0.55), 1.0)
    Chrome.rule(root, Vector2(x, 202), COL_W)

func _row(root: Control, i: int, x: float, is_race: bool, idx: int) -> Button:
    var b := Button.new()
    b.position = Vector2(x, ROWS_Y + float(i) * (ROW_H + ROW_GAP))
    b.size = Vector2(COL_W, ROW_H)
    b.alignment = HORIZONTAL_ALIGNMENT_LEFT
    b.focus_mode = Control.FOCUS_NONE
    b.add_theme_font_size_override("font_size", 18)
    b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
    Chrome.btn(b)
    if is_race:
        b.pressed.connect(_pick_race.bind(idx))
        b.mouse_entered.connect(_hover_race.bind(idx))
    else:
        b.pressed.connect(_pick_class.bind(idx))
        b.mouse_entered.connect(_hover_class.bind(idx))
    root.add_child(b)
    return b

func _pick_race(i: int) -> void:
    _r = i
    _col = 0
    _refresh()

func _pick_class(i: int) -> void:
    _c = i
    _col = 1
    _refresh()

func _hover_race(i: int) -> void:
    _r = i
    _col = 0
    _refresh()

func _hover_class(i: int) -> void:
    _c = i
    _col = 1
    _refresh()

func _refresh() -> void:
    _refresh_meta()
    for i in _race_btns.size():
        _style(_race_btns[i], Defs.display_name(_races[i], _gender), String(Defs.race(_races[i])["tag"]), i == _r)
    for i in _class_btns.size():
        _style(_class_btns[i], String(Defs.hero_class(_classes[i])["name"]), String(Defs.hero_class(_classes[i])["tag"]), i == _c)
    var r: Dictionary = Defs.race(_races[_r])
    var c: Dictionary = Defs.hero_class(_classes[_c])
    var hp := int(int(r["hp"]) + int(c["hp"]))
    _info.text = "%s %s   --   %d HP\n%s\n%s" % [Defs.display_name(_races[_r], _gender), c["name"], hp, String(r["blurb"]), String(c["blurb"])]
    if is_instance_valid(_form_btn):
        _form_btn.text = "FORM: " + String(_gender).to_upper() + "  [G]"

func _cycle_gender() -> void:
    Sfx.play("nav", -8.0)
    var i: int = Defs.GENDERS.find(_gender)
    _gender = String(Defs.GENDERS[(i + 1) % Defs.GENDERS.size()])
    _refresh()

func _refresh_meta() -> void:
    if not is_instance_valid(_meta):
        return
    var vranks := 0
    for e in VaultData.LIST:
        vranks += GameState.vault_rank(String(e["id"]))
    _meta.text = "LEVEL %d   %d/%d xp   %d contracts   %d/%d pocket   %dg banked   vault %d/%d" % [
        GameState.level(), GameState.xp_into_level(), GameState.XP_PER_LEVEL,
        GameState.bounties_done, GameState.bounties.size(), GameState.MAX_BOUNTIES,
        GameState.credits, vranks, _vault_rank_total()]

func _vault_rank_total() -> int:
    var n := 0
    for e in VaultData.LIST:
        n += int(e["max"])
    return n

func _style(b: Button, name: String, tag: String, sel: bool) -> void:
    b.text = ("\u25B6 " if sel else "   ") + name + "   [" + tag + "]"
    b.add_theme_stylebox_override("normal", Chrome.panel(
        Color(0.11, 0.095, 0.05) if sel else Color(0.07, 0.075, 0.09),
        Color(0.85, 0.68, 0.25) if sel else Color(0.17, 0.2, 0.23)))
    b.add_theme_stylebox_override("hover", Chrome.panel(
        Color(0.12, 0.1, 0.05) if sel else Color(0.09, 0.1, 0.12),
        Color(0.95, 0.78, 0.35) if sel else Color(0.3, 0.35, 0.38)))
    if sel:
        b.add_theme_color_override("font_color", Color(1.0, 0.86, 0.4))
        b.add_theme_color_override("font_hover_color", Color(1.0, 0.9, 0.55))
    else:
        b.add_theme_color_override("font_color", Color(0.6, 0.6, 0.67))
        b.add_theme_color_override("font_hover_color", Color(0.82, 0.82, 0.88))

func _unhandled_input(event: InputEvent) -> void:
    var k := Pad.k_of(event)
    if k == 0:
        return
    if is_instance_valid(_bounty) or is_instance_valid(_vault):
        return
    if k == KEY_W or k == KEY_UP:
        if _col == 0:
            _r = (_r - 1 + _races.size()) % _races.size()
        else:
            _c = (_c - 1 + _classes.size()) % _classes.size()
        _refresh()
    elif k == KEY_S or k == KEY_DOWN:
        if _col == 0:
            _r = (_r + 1) % _races.size()
        else:
            _c = (_c + 1) % _classes.size()
        _refresh()
    elif k == KEY_A or k == KEY_LEFT:
        _col = 0
        _refresh()
    elif k == KEY_D or k == KEY_RIGHT:
        _col = 1
        _refresh()
    elif k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE:
        _start()
    elif k == KEY_B:
        _open_shop()
    elif k == KEY_Q:
        _open_bounties()
    elif k == KEY_V:
        _open_vault()
    elif k == KEY_C:
        _open_look()
    elif k == KEY_G:
        _cycle_gender()
    elif k == KEY_H:
        _toggle_host()
    else:
        return
    get_viewport().set_input_as_handled()

## Lobby vendor: spends banked credits, so extraction pays for permanent kit.
func _open_shop() -> void:
    if is_instance_valid(_shop):
        return
    _shop = SHOP_SCRIPT.new()
    _shop.name = "LobbyShop"
    _shop.floor_no = maxi(1, GameState.best_floor)
    _shop.mode = "lobby"
    _shop.purse = GameState.credits
    _shop.owned = GameState.owned.duplicate()
    _shop.scope = GameState.equipped.duplicate()
    add_child(_shop)
    _shop.bought.connect(func(id: String, _cost: int) -> void:
        GameState.grant_and_equip(id)            # permanent: this is banked gear
        GameState.credits = _shop.purse
        GameState.save_game()
        _shop.sync(GameState.owned, GameState.equipped)
        _refresh())
    _shop.closed.connect(func() -> void:
        GameState.credits = _shop.purse
        GameState.save_game()
        _shop = null
        _refresh())

## The Vault: banked credits turn into permanent stats that follow you down.
func _open_vault() -> void:
    if is_instance_valid(_vault):
        return
    _vault = VAULT_SCRIPT.new()
    _vault.name = "VaultScreen"
    add_child(_vault)
    _vault.closed.connect(func() -> void:
        _vault = null
        _refresh())

## Cosmetic sheet: body, cloak, accent, blade glow. Always free.
func _open_look() -> void:
    if is_instance_valid(_look_scr):
        return
    _look_scr = LOOK_SCRIPT.new()
    _look_scr.name = "LookScreen"
    add_child(_look_scr)
    _look_scr.closed.connect(func() -> void:
        _look_scr = null
        _refresh())

## Bounty board: repeatable contracts, paid into the persistent XP track.
func _open_bounties() -> void:
    if is_instance_valid(_bounty):
        return
    _bounty = BOUNTY_SCRIPT.new()
    _bounty.name = "BountyBoard"
    _bounty.depth = maxi(1, GameState.best_floor)
    add_child(_bounty)
    _bounty.closed.connect(func() -> void:
        _bounty = null
        _refresh())

## Co-op at the door: host or join without ever touching a command line.
func _coop_strip(root: Control) -> void:
    var g = get_parent()
    _host_btn = Button.new()
    _host_btn.position = Vector2(700, 58)
    _host_btn.size = Vector2(170, 32)
    _host_btn.text = "HOST A PARTY"
    _host_btn.focus_mode = Control.FOCUS_NONE
    Chrome.btn(_host_btn, Color(0.05, 0.09, 0.1), Color(0.3, 0.55, 0.58))
    _host_btn.add_theme_font_size_override("font_size", 16)
    _host_btn.pressed.connect(_toggle_host)
    root.add_child(_host_btn)

    _ip_edit = LineEdit.new()
    _ip_edit.position = Vector2(882, 58)
    _ip_edit.size = Vector2(180, 32)
    _ip_edit.placeholder_text = "host ip"
    _ip_edit.add_theme_font_size_override("font_size", 16)
    Chrome.line(_ip_edit)
    root.add_child(_ip_edit)

    _join_btn = Button.new()
    _join_btn.position = Vector2(1066, 58)
    _join_btn.size = Vector2(100, 32)
    _join_btn.text = "JOIN"
    _join_btn.focus_mode = Control.FOCUS_NONE
    Chrome.btn(_join_btn, Color(0.05, 0.09, 0.1), Color(0.3, 0.55, 0.58))
    _join_btn.add_theme_font_size_override("font_size", 16)
    _join_btn.pressed.connect(_toggle_join)
    root.add_child(_join_btn)

    _drop_btn = Button.new()
    _drop_btn.position = Vector2(COL_R + 100, 540)
    _drop_btn.size = Vector2(380, 40)
    _drop_btn.focus_mode = Control.FOCUS_NONE
    _drop_btn.add_theme_font_size_override("font_size", 17)
    Chrome.btn(_drop_btn, Color(0.1, 0.09, 0.05), Color(0.6, 0.5, 0.25))
    _drop_btn.pressed.connect(_cycle_drop)
    root.add_child(_drop_btn)

    _coop = Label.new()
    _coop.position = Vector2(110, 645)
    _coop.size = Vector2(668, 40)
    _coop.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _coop.add_theme_font_size_override("font_size", 12)
    _coop.add_theme_color_override("font_color", Color(0.5, 0.62, 0.6))
    root.add_child(_coop)
    _refresh_coop()

## The host picks how a full floor is seated: squads of four, everybody solo, or the
## mixed drop (friends keep their squad, strangers land alone). Clients get whatever
## the host set, so the button only ever shows the local intent.
func _cycle_drop() -> void:
    Sfx.play("nav", -8.0)
    var i := Net.DROP_MODES.find(Net.drop_mode)
    Net.drop_mode = String(Net.DROP_MODES[(i + 1) % Net.DROP_MODES.size()])
    if Net.mode == "host":
        Net.push_teams()
    _refresh_coop()

func _toggle_host() -> void:
    var g = get_parent()
    if bool(g._net_host):
        g._net_host = false
        g._net_join = ""
    else:
        g._net_host = true
        g._net_join = ""
    _refresh_coop()

func _toggle_join() -> void:
    var g = get_parent()
    var ip := _ip_edit.text.strip_edges()
    if ip == "":
        _coop.text = "type the host's ip first - the host sees it on their party sheet [P]"
        return
    g._net_join = ip
    g._net_host = false
    _refresh_coop()

func _refresh_coop() -> void:
    var g = get_parent()
    if not is_instance_valid(_coop):
        return
    if is_instance_valid(_drop_btn):
        _drop_btn.text = "DROP:  " + String(Net.drop_mode).to_upper()
    var btn_col := Color(1.0, 0.86, 0.4)
    _host_btn.add_theme_color_override("font_color", btn_col if bool(g._net_host) else Color(0.6, 0.6, 0.67))
    if bool(g._net_host):
        var ip: String = Net.local_ip()
        _coop.text = "HOSTING on port %d - friends type %s above and press JOIN\n%s (%d seats); you own the floor's monsters" % [Net.PORT, ip if ip != "" else "your ip", Net.drop_label(), Net.seat_cap()]
    elif String(g._net_join) != "":
        _coop.text = "JOINING %s:%d on lootfall" % [String(g._net_join), Net.PORT]
    else:
        _coop.text = "solo run. press HOST to open a crawl for up to %d crawlers" % Net.seat_cap()

func _start() -> void:
    Sfx.play("descend", -3.0)
    started.emit(_races[_r], _classes[_c], _gender)
    queue_free()

## Default body: human warden. Skips the whole menu for a first-time player.
func _quick_start() -> void:
    var ri: int = _races.find("human")
    var ci: int = _classes.find("warden")
    if ri >= 0:
        _r = ri
    if ci >= 0:
        _c = ci
    _start()

## --- the lobby queue: the crawl drops on a clock, not on a button ---------------
## Everyone waiting in the lobby is sent to the races at the same moment: the queue
## counts down from CRAWL_WAIT while you pick, shop, vault or look around; a sheet
## being open holds the clock where it is. ENTER (or the button) drops immediately.
const CRAWL_WAIT := 90.0
var crawl_left := 0.0
var crawl_running := false
var _queue_lbl: Label

func _queue_setup() -> void:
    crawl_left = CRAWL_WAIT
    crawl_running = true
    _queue_lbl = Label.new()
    _queue_lbl.add_theme_font_size_override("font_size", 15)
    _queue_lbl.add_theme_color_override("font_color", Color(0.62, 0.95, 0.9))
    # bottom-left lane, clear of the class rows and the GO IN button
    _queue_lbl.position = Vector2(110, 662)
    _queue_lbl.size = Vector2(620, 22)
    add_child(_queue_lbl)
    _queue_tick(0.0)

func _process(delta: float) -> void:
    if not crawl_running:
        return
    if is_instance_valid(_shop) or is_instance_valid(_vault) or is_instance_valid(_bounty) or is_instance_valid(_look_scr):
        return                       # a sheet is up: the lobby clock waits for you
    crawl_left = maxf(0.0, crawl_left - delta)
    _queue_tick(delta)
    if crawl_left <= 0.0:
        crawl_running = false
        _start()

func _queue_tick(_delta: float) -> void:
    if not is_instance_valid(_queue_lbl):
        return
    var t: int = int(ceil(crawl_left))
    var who := "1 crawler waiting"
    if Net.is_online():
        who = "%d crawlers in the lobby" % maxi(1, int(Net.peer_count()))
    _queue_lbl.text = "CRAWL DROPS IN %d:%02d  -  %s  -  ENTER drops now" % [t / 60, t % 60, who]
