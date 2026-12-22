extends CanvasLayer

const SHOP_SCRIPT := preload("res://scripts/Shop.gd")
const BOUNTY_SCRIPT := preload("res://scripts/Bounty.gd")
const LOOK_SCRIPT := preload("res://scripts/LookScreen.gd")
const VAULT_SCRIPT := preload("res://scripts/VaultScreen.gd")
const VaultData := preload("res://scripts/Vault.gd")
## Intake lobby: the choice before every descent. Pick a race and a class.
## Keys: W/S move, A/D switch column, ENTER descend. Mouse also works.

signal started(race_id: String, class_id: String)

const Defs := preload("res://scripts/Defs.gd")

const ROW_H := 46.0
const ROW_GAP := 8.0
const COL_L := 110.0
const COL_R := 690.0
const COL_W := 480.0
const ROWS_Y := 208.0

var _races: Array = []
var _classes: Array = []
var _r := 0
var _c := 0
var _col := 0
var _race_btns: Array = []
var _class_btns: Array = []
var _info: Label
var _shop: Node = null
var _vault
var _look_scr
var _bounty: Node = null
var _meta: Label

func _ready() -> void:
    layer = 10
    _races = Defs.race_ids()
    _classes = Defs.class_ids()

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
    title.size = Vector2(1060, 64)
    title.text = "THE DESCENT"
    title.add_theme_font_size_override("font_size", 52)
    title.add_theme_color_override("font_color", Color(0.95, 0.83, 0.35))
    root.add_child(title)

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

    _header(root, "RACE", COL_L)
    _header(root, "CLASS", COL_R)

    for i in _races.size():
        _race_btns.append(_row(root, i, COL_L, true, i))
    for i in _classes.size():
        _class_btns.append(_row(root, i, COL_R, false, i))

    _info = Label.new()
    _info.position = Vector2(COL_L, 560)
    _info.size = Vector2(1060, 90)
    _info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _info.add_theme_font_size_override("font_size", 20)
    root.add_child(_info)

    var go := Button.new()
    go.text = "ENTER THE DESCENT"
    go.position = Vector2(COL_R + 100, 660)
    go.size = Vector2(380, 54)
    go.add_theme_font_size_override("font_size", 22)
    go.focus_mode = Control.FOCUS_NONE
    go.pressed.connect(_start)
    root.add_child(go)

    var hint := Label.new()
    hint.position = Vector2(COL_L, 668)
    hint.size = Vector2(640, 40)
    hint.text = "W/S select   A/D switch column   ENTER descend   B quartermaster   Q bounties"
    hint.add_theme_font_size_override("font_size", 17)
    hint.add_theme_color_override("font_color", Color(0.45, 0.45, 0.52))
    root.add_child(hint)

    _refresh()

func _header(root: Control, text: String, x: float) -> void:
    var h := Label.new()
    h.position = Vector2(x, 172)
    h.size = Vector2(COL_W, 28)
    h.text = text
    h.add_theme_font_size_override("font_size", 20)
    h.add_theme_color_override("font_color", Color(0.72, 0.68, 0.55))
    root.add_child(h)

func _row(root: Control, i: int, x: float, is_race: bool, idx: int) -> Button:
    var b := Button.new()
    b.position = Vector2(x, ROWS_Y + float(i) * (ROW_H + ROW_GAP))
    b.size = Vector2(COL_W, ROW_H)
    b.alignment = HORIZONTAL_ALIGNMENT_LEFT
    b.focus_mode = Control.FOCUS_NONE
    b.add_theme_font_size_override("font_size", 22)
    b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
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
        _style(_race_btns[i], String(Defs.race(_races[i])["name"]), String(Defs.race(_races[i])["tag"]), i == _r)
    for i in _class_btns.size():
        _style(_class_btns[i], String(Defs.hero_class(_classes[i])["name"]), String(Defs.hero_class(_classes[i])["tag"]), i == _c)
    var r: Dictionary = Defs.race(_races[_r])
    var c: Dictionary = Defs.hero_class(_classes[_c])
    var hp := int(int(r["hp"]) + int(c["hp"]))
    _info.text = "%s %s   --   %d HP\n%s\n%s" % [r["name"], c["name"], hp, String(r["blurb"]), String(c["blurb"])]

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
    if sel:
        b.add_theme_color_override("font_color", Color(1.0, 0.86, 0.4))
        b.add_theme_color_override("font_hover_color", Color(1.0, 0.9, 0.55))
    else:
        b.add_theme_color_override("font_color", Color(0.6, 0.6, 0.67))
        b.add_theme_color_override("font_hover_color", Color(0.82, 0.82, 0.88))

func _unhandled_input(event: InputEvent) -> void:
    if not (event is InputEventKey) or not event.pressed or event.echo:
        return
    if is_instance_valid(_bounty) or is_instance_valid(_vault):
        return
    var k: int = event.physical_keycode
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

func _start() -> void:
    started.emit(_races[_r], _classes[_c])
    queue_free()
