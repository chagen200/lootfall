extends CanvasLayer
const UIAnim := preload("res://scripts/UIAnim.gd")
## The Vault overlay - the lobby's long game.
## Six permanent upgrades bought with banked credits. Every rank survives death
## because ranks live in GameState.vault and Player._apply_ranks() folds them in
## next to race/class ranks and gear.

const VaultData := preload("res://scripts/Vault.gd")

signal closed

var _sel := 0
var _msg := ""
var _msg_t := 0.0

var _root: Control
var _head_r: Label
var _rows: Array[Label] = []
var _detail: Label
var _totals: Label
var _icons: Array[TextureRect] = []
var _icon_cache := {}

func _ready() -> void:
	layer = 26
	add_to_group("menu_open")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_refresh()
	UIAnim.open(self)

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.035, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)

	var panel := Panel.new()
	panel.position = Vector2(84, 40)
	panel.size = Vector2(1112, 626)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.055, 0.07, 1.0)
	sb.border_color = Color(0.42, 0.34, 0.20, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	_root.add_child(panel)

	var head := _mk(Vector2(26, 16), Vector2(700, 40), 30, Color(1.0, 0.85, 0.45))
	head.text = "THE VAULT  -  permanent upgrades"
	panel.add_child(head)

	_head_r = _mk(Vector2(700, 22), Vector2(386, 32), 20, Color(0.75, 0.85, 0.6))
	_head_r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel.add_child(_head_r)

	var sub := _mk(Vector2(26, 60), Vector2(1060, 24), 16, Color(0.55, 0.55, 0.62))
	sub.text = "Banked credits only - extraction pays for power that outlives the run."
	panel.add_child(sub)

	for i in VaultData.count():
		# upgrade icon (assets/art/icons/<id>.png) - a missing icon just leaves the gap
		var ic := TextureRect.new()
		ic.position = Vector2(24, 96 + i * 46 + 2)
		ic.size = Vector2(38, 38)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(ic)
		_icons.append(ic)
		var l := _mk(Vector2(72, 96 + i * 46), Vector2(1014, 42), 19, Color(0.88, 0.88, 0.92))
		_rows.append(l)
		panel.add_child(l)

	var div := ColorRect.new()
	div.color = Color(0.22, 0.22, 0.26, 0.8)
	div.position = Vector2(26, 386)
	div.size = Vector2(1060, 1)
	panel.add_child(div)

	_totals = _mk(Vector2(26, 398), Vector2(1060, 46), 17, Color(0.62, 0.88, 1.0))
	panel.add_child(_totals)

	_detail = _mk(Vector2(26, 456), Vector2(1060, 80), 18, Color(0.72, 0.72, 0.8))
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_detail)

	var flavor := _mk(Vector2(26, 512), Vector2(1060, 44), 16, Color(0.45, 0.45, 0.52))
	flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	flavor.text = "Nothing in this room is lost when you die. Every rank folds into the same stat line as your race ranks, class ranks and gear - so depth still has to be earned, one extraction at a time."
	panel.add_child(flavor)

	var hint := _mk(Vector2(26, 574), Vector2(1060, 26), 15, Color(0.5, 0.5, 0.58))
	hint.text = "W/S select   ENTER buy rank   ESC close   (V opens this from the lobby)"
	panel.add_child(hint)

func _mk(pos: Vector2, size: Vector2, px: int, col: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = size
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	return l

func _icon(id: String) -> Texture2D:
	if _icon_cache.has(id):
		return _icon_cache[id]
	var p := "res://assets/art/icons/" + id + ".png"
	var tx: Texture2D = load(p) if ResourceLoader.exists(p) else null
	_icon_cache[id] = tx
	return tx

func _pad(s: String, n: int) -> String:
	while s.length() < n:
		s += " "
	return s

func _buy(i: int) -> void:
	var e: Dictionary = VaultData.LIST[i]
	var id := String(e["id"])
	if GameState.vault_maxed(id):
		_msg = "%s is already maxed." % String(e["name"])
	else:
		var paid := GameState.vault_buy(id)
		if paid < 0:
			_msg = "Need %dg for the next rank." % GameState.vault_cost(id)
		else:
			_msg = "%s -> rank %d/%d for %dg. It follows you in." % [
				String(e["name"]), GameState.vault_rank(id), VaultData.max_of(id), paid]
			Achievements.note("vault_buys")
	_msg_t = 2.4
	_refresh()

func _refresh() -> void:
	if not is_instance_valid(_head_r):
		return
	_head_r.text = "%dg banked" % GameState.credits
	for i in _rows.size():
		var e: Dictionary = VaultData.LIST[i]
		var id := String(e["id"])
		if i < _icons.size():
			_icons[i].texture = _icon(id)
		var rank := GameState.vault_rank(id)
		var maxed := GameState.vault_maxed(id)
		var cost := GameState.vault_cost(id)
		var mark := ">" if i == _sel else " "
		var price := "MAX" if maxed else "%dg" % cost
		var pips := ""
		for r in VaultData.max_of(id):
			pips += "\u25A0" if r < rank else "\u25A1"
		_rows[i].text = "%s %s %s  %s  %s  %s" % [
			mark, _pad(String(e["name"]), 11), pips, _pad(VaultData.rank_tag(id, rank), 6),
			_pad(price, 6), String(e["desc"])]
		var col := Color(0.88, 0.88, 0.92)
		if maxed:
			col = Color(0.55, 0.72, 0.55)
		elif i == _sel:
			col = Color(1.0, 0.92, 0.55)
		elif cost > GameState.credits:
			col = Color(0.62, 0.55, 0.55)
		_rows[i].add_theme_color_override("font_color", col)

	var b := {}
	for key in ["hp", "dmg", "gold", "armor", "speed", "startgold"]:
		b[key] = GameState.vault_bonus(key)
	_totals.text = "YOUR VAULT PAYS: +%d max HP   +%d%% damage   +%d%% gold   -%d taken   +%d%% speed   +%dg at spawn" % [
		int(b["hp"]), int(round(b["dmg"] * 100.0)), int(round(b["gold"] * 100.0)),
		int(b["armor"]), int(round(b["speed"] * 100.0)), int(b["startgold"])]

	if _msg != "":
		_detail.text = _msg
		_detail.add_theme_color_override("font_color", Color(0.95, 0.72, 0.45))
	elif _sel < VaultData.count():
		var e2: Dictionary = VaultData.LIST[_sel]
		var id2 := String(e2["id"])
		if GameState.vault_maxed(id2):
			_detail.text = "%s is finished - every rank owned." % String(e2["name"])
		else:
			_detail.text = "%s (%d/%d): %s. Next rank costs %dg, %dg left in the bank." % [
				String(e2["name"]), GameState.vault_rank(id2), VaultData.max_of(id2),
				String(e2["desc"]), GameState.vault_cost(id2), GameState.credits]
		_detail.add_theme_color_override("font_color", Color(0.72, 0.72, 0.8))

func _unhandled_input(event: InputEvent) -> void:
	var k := Pad.k_of(event)
	if k != 0:
		match k:
			KEY_W, KEY_UP:
				_sel = wrapi(_sel - 1, 0, VaultData.count())
				_msg = ""
				_refresh()
			KEY_S, KEY_DOWN:
				_sel = wrapi(_sel + 1, 0, VaultData.count())
				_msg = ""
				_refresh()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_buy(_sel)
			KEY_ESCAPE, KEY_V, KEY_Q:
				closed.emit()
				queue_free()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _msg_t > 0.0:
		_msg_t -= delta
		if _msg_t <= 0.0:
			_msg = ""
			_refresh()
