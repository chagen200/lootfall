extends CanvasLayer
## Vendor overlay - one stall, one purse, two places it shows up.
## Down in the dungeon it spends the gold you are CARRYING and the gear dies with
## the run; back in the lobby it spends banked credits and the gear is permanent.
## A sale banks itself: a LOBBY purchase writes straight into the stash and the
## buy-back counter takes gold out of it, so neither is lost when nothing is
## listening. Everything else is reported (`bought` / `bought_consumable` / `sold`)
## and the owning scene decides what a transaction means in the wider save.

const Items := preload("res://scripts/Items.gd")
const Chrome := preload("res://scripts/Chrome.gd")
const ICON_DIR := "res://assets/art/icons/"

signal bought(item_id: String, cost: int)
signal bought_consumable(id: String, cost: int)
signal sold(id: String, pay: int, kind: String)   # kind: "draught" | "gear"
signal closed

var floor_no := 1
var purse := 0                  # what the vendor can charge
var mode := "run"               # "run" | "lobby"
var scope: Dictionary = {}      # slot -> item id, as equipped RIGHT NOW
var owned: Array = []           # item ids owned RIGHT NOW
var _offers: Array[String] = []
var shelf: Array[String] = []   # the draught shelf: consumables, second page
var page := 0                   # 0 = wares (gear), 1 = draughts, 2 = buy-back (lobby only)
var _sel := 0
var _msg := ""
var _msg_t := 0.0

var _root: Control
var _purse_lbl: Label
var _rows: Array[Label] = []
var _rowbgs: Array[ColorRect] = []
var _detail: Label
var _sub_lbl: Label
var _sub_base := ""
var _hint: Label
var _icons: Array[TextureRect] = []
var _icon_cache := {}

func _ready() -> void:
	layer = 25
	add_to_group("menu_open")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_offers = Items.offers(floor_no, 6)
	## The draught shelf exists in both places. Down in the dark it stocks the run,
	## back in the lobby it pre-loads the pack you carry into the next one.
	shelf.clear()
	for cid in Items.shelf_for(floor_no):
		shelf.append(String(cid))
	for a in OS.get_cmdline_user_args():   # QA: open straight onto a page for screenshots
		if String(a).begins_with("--shop-page="):
			page = clampi(int(String(a).substr(12)), 0, 2)
	_build()
	_refresh()

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Opaque backing so the floor never bleeds through the stall.
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.035, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)

	var panel := Panel.new()
	panel.position = Vector2(84, 30)
	panel.size = Vector2(1112, 646)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.05, 0.075, 1.0)
	sb.border_color = Color(0.35, 0.27, 0.12, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	_root.add_child(panel)

	var title := "BLACK MARKET" if mode == "run" else "QUARTERMASTER"
	var head := _mk(Vector2(56, 18), Vector2(660, 40), 30, Color(0.95, 0.85, 0.45))
	head.text = "%s  -  Floor %d" % [title, floor_no]
	panel.add_child(head)
	Chrome.glyph(panel, "coin", Vector2(30, 38), Color(0.95, 0.85, 0.45, 0.9), 1.2)
	Chrome.rule(panel, Vector2(26, 92), 1060.0, Color(0.35, 0.27, 0.12, 1.0), 2.0)

	_purse_lbl = _mk(Vector2(720, 24), Vector2(366, 32), 22, Color(0.6, 0.85, 0.6))
	_purse_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel.add_child(_purse_lbl)

	_sub_lbl = _mk(Vector2(26, 62), Vector2(1060, 26), 16, Color(0.55, 0.55, 0.62))
	_sub_base = ("Carried gold, carried gear: die and both are gone." if mode == "run"
		else "Banked gold, permanent gear - and draughts that load your next dive.")
	_sub_lbl.text = _sub_base
	panel.add_child(_sub_lbl)

	for i in 6:
		var rb := ColorRect.new()
		rb.position = Vector2(20, 104 + i * 62)
		rb.size = Vector2(1072, 58)
		rb.color = Color(0.075, 0.075, 0.095, 1.0)
		panel.add_child(rb)
		_rowbgs.append(rb)
		# item icon (assets/art/icons/<item id>.png) - a missing icon just leaves the gap
		var ic := TextureRect.new()
		ic.position = Vector2(24, 104 + i * 62 + 3)
		ic.size = Vector2(52, 52)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(ic)
		_icons.append(ic)
		var l := _mk(Vector2(86, 108 + i * 62), Vector2(1000, 56), 20, Color(0.88, 0.88, 0.92))
		_rows.append(l)
		panel.add_child(l)

	_detail = _mk(Vector2(26, 512), Vector2(1060, 52), 18, Color(0.72, 0.72, 0.8))
	_hint = _mk(Vector2(26, 588), Vector2(1060, 30), 16, Color(0.5, 0.5, 0.58))
	var tabs := "wares/draughts/sell" if mode == "lobby" else "wares/draughts"
	_hint.text = "W/S select   ENTER buy/equip   %sB or ESC close" % (
		("TAB " + tabs + "   ") if shelf.size() > 0 else "")
	panel.add_child(_detail)
	panel.add_child(_hint)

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
	var p := ICON_DIR + id + ".png"
	var tx: Texture2D = load(p) if ResourceLoader.exists(p) else null
	_icon_cache[id] = tx
	return tx

func _pad(s: String, n: int) -> String:
	while s.length() < n:
		s += " "
	return s

## Owner reports the scope after a purchase (or on open) so the tags stay honest.
func sync(owned_ids: Array, equipped_map: Dictionary) -> void:
	owned = owned_ids.duplicate()
	scope = equipped_map.duplicate()
	_refresh()

func set_purse(v: int) -> void:
	purse = v
	_refresh()

func _owns(id: String) -> bool:
	return owned.has(id)

func _equipped(id: String, slot: String) -> bool:
	return String(scope.get(slot, "")) == id

## One row space, two pages: gear on the first, draughts on the second. TAB swaps
## and the selection resets, so a crawler never buys the wrong thing mid-fight.
func _ids() -> Array:
	if page == 2:
		return _sell_ids()
	return shelf if page == 1 else _offers

## TAB walks the pages the stall actually has: gear, then the draught shelf, then -
## back in the lobby - the buy-back counter where you cash in what you no longer want.
func _next_page() -> int:
	var pages: Array = [0, 1, 2] if mode == "lobby" else [0, 1]   # untyped: a ternary of literals is not Array[int]
	var at := pages.find(page)
	return pages[(at + 1) % pages.size()] if at != -1 else 0

func _total() -> int:
	return _ids().size()

func _cost(id: String) -> int:
	return 0 if _owns(id) else Items.price_at(id, floor_no)

func _unhandled_input(event: InputEvent) -> void:
	var k := Pad.k_of(event)
	if k != 0:
		match k:
			KEY_TAB:
				if shelf.size() > 0:
					page = _next_page()
					_sel = 0
					_refresh()
			KEY_W, KEY_UP:
				if _total() > 0:
					_sel = wrapi(_sel - 1, 0, _total())
					_refresh()
			KEY_S, KEY_DOWN:
				if _total() > 0:
					_sel = wrapi(_sel + 1, 0, _total())
					_refresh()
			KEY_ENTER, KEY_KP_ENTER: _buy(_sel)
			KEY_B, KEY_ESCAPE:
				closed.emit()
				queue_free()

func _process(delta: float) -> void:
	if _msg_t > 0.0:
		_msg_t -= delta
		if _msg_t <= 0.0:
			_msg = ""
			_refresh()

func _line(i: int) -> String:
	var id: String = _ids()[i]
	var mark := ">" if i == _sel else " "
	if page == 2:
		if _sell_kind(id) == "draught":
			return "%s %s DRAUGHT x%d   %s %s" % [
				mark, _pad(Items.consumable_name(id), 17), int(GameState.stash.get(id, 0)),
				_pad("+%dg" % Items.draught_pawn_value(id), 8),
				String(Items.consumable(id).get("blurb", ""))]
		var git := Items.get_item(id)
		return "%s %s %s T%d   %s  %s" % [
			mark, _pad(String(git["name"]), 17), _pad(String(git["slot"]), 8), int(git["tier"]),
			_pad("SPARE +%dg" % Items.pawn_value(id), 11), String(git["blurb"])]
	if page == 1:
		var c := Items.consumable(id)
		return "%s %s %s %s %s" % [
			mark, _pad(String(c.get("name", id)), 17), "DRAUGHT",
			_pad("%dg" % Items.consumable_price(id, floor_no), 9), String(c.get("blurb", ""))]
	var it := Items.get_item(id)
	var slot := String(it["slot"])
	var tag := "EQUIPPED" if _equipped(id, slot) else ("OWNED" if _owns(id) else "%dg" % _cost(id))
	return "%s %s %s T%d   %s  %s" % [
		mark, _pad(String(it["name"]), 17), _pad(slot, 8), int(it["tier"]), _pad(tag, 9), String(it["blurb"])]

func _refresh() -> void:
	if not is_instance_valid(_purse_lbl):
		return
	_purse_lbl.text = "%s: %dg   [%s]" % ["CARRIED" if mode == "run" else "BANKED", purse,
		["WARES", "DRAUGHTS", "SELL"][clampi(page, 0, 2)]]
	## In the lobby the tag also counts what is already bought and waiting, so a
	## player can see the stash they are building toward the next dive.
	## The subtitle carries the stash count in the lobby: what is bought, paid for
	## and waiting for the next dive. Kept off the purse line so nothing overruns.
	if is_instance_valid(_sub_lbl):
		var st := 0
		for k in GameState.stash:
			st += int(GameState.stash[k])
		_sub_lbl.text = _sub_base if st == 0 else "%s  STASH: %d ready." % [_sub_base, st]
	## Draughts that are not for sale yet get a dim teaser in the empty slots, so a
	## shallow shelf reads as "more later" instead of broken.
	var teasers: Array = []
	if page == 1:
		for lid in Items.shelf_locked(floor_no):
			teasers.append(String(lid))
	for i in _rows.size():
		var l := _rows[i]
		if i < _rowbgs.size():
			var rb: ColorRect = _rowbgs[i]
			if i >= _total():
				rb.color = Color(0, 0, 0, 0)
			elif i == _sel:
				rb.color = Color(0.14, 0.115, 0.05, 1.0)
			else:
				rb.color = Color(0.075, 0.075, 0.095, 1.0)
		if i >= _total():
			var t := i - _total()
			if t < teasers.size():
				var tc := Items.consumable(teasers[t])
				l.text = "   %-14s  LOCKED - reach floor %d" % [
					String(tc.get("name", "")).to_upper(), Items.shelf_unlock(teasers[t])]
				l.add_theme_color_override("font_color", Color(0.40, 0.40, 0.47))
			else:
				l.text = ""
			if i < _icons.size():
				_icons[i].texture = null
			continue
		l.text = _line(i)
		var id: String = _ids()[i]
		if i < _icons.size():
			_icons[i].texture = _icon(id)
			_icons[i].modulate = Color(1, 1, 1, 1) if (i == _sel or _owns(id)) else Color(0.82, 0.82, 0.88, 1)
		var col := Color(0.88, 0.88, 0.92)
		if i == _sel:
			col = Color(1.0, 0.92, 0.55)
		elif page == 1 and Items.consumable_price(id, floor_no) > purse:
			col = Color(0.55, 0.4, 0.4)
		elif page == 0 and not _owns(id) and _cost(id) > purse:
			col = Color(0.55, 0.4, 0.4)
		l.add_theme_color_override("font_color", col)
	if _msg != "":
		_detail.text = _msg
		_detail.add_theme_color_override("font_color", Color(0.95, 0.6, 0.45))
	elif page == 1 and _sel < _total():
		var c := Items.consumable(_ids()[_sel])
		_detail.text = "ENTER buys %s for %dg - %s." % [
			String(c.get("name", "")), Items.consumable_price(_ids()[_sel], floor_no),
			"it rides in the pack and dies with the run" if mode == "run"
			else "it waits in the stash until you dive"]
		_detail.add_theme_color_override("font_color", Color(0.62, 0.88, 0.72))
	elif page == 2 and _sel < _total():
		var sid: String = _ids()[_sel]
		if _sell_kind(sid) == "draught":
			_detail.text = "ENTER sells a %s back for %dg - it leaves the stash, the gold stays." % [
				Items.consumable_name(sid), Items.draught_pawn_value(sid)]
		else:
			_detail.text = "ENTER pawns %s for %dg - the spare leaves your rack, the gold stays." % [
				String(Items.get_item(sid).get("name", sid)), Items.pawn_value(sid)]
		_detail.add_theme_color_override("font_color", Color(0.6, 0.8, 0.9))
	elif _sel < _total():
		var id2: String = _ids()[_sel]
		var it := Items.get_item(id2)
		if _equipped(id2, String(it["slot"])):
			_detail.text = "Equipped. %s" % String(it["blurb"])
		elif _owns(id2):
			_detail.text = "Owned - ENTER to equip it again, free."
		else:
			_detail.text = "ENTER buys and equips %s for %dg." % [String(it["name"]), _cost(id2)]
		_detail.add_theme_color_override("font_color", Color(0.72, 0.72, 0.8))

func _buy(i: int) -> void:
	if page == 2:
		_sell(i)          # the buy-back counter shares the select/ENTER row machinery
		return
	if i >= _total():
		return
	var id: String = _ids()[i]
	if page == 1:
		var price := Items.consumable_price(id, floor_no)
		if price > purse:
			_msg = "Not enough gold - %dg short." % (price - purse)
			_msg_t = 2.0
			_refresh()
			return
		purse -= price
		_msg = "Bought %s%s" % [Items.consumable_name(id), "  (-%dg)" % price]
		_msg_t = 2.0
		_refresh()
		Sfx.play("buy", -4.0)
		## The stash write belongs to the sale, not to whoever happens to be listening:
		## a lobby stall with no listener used to take the gold and deliver nothing.
		if mode == "lobby":
			GameState.stash[id] = int(GameState.stash.get(id, 0)) + 1
			GameState.save_game()
		bought_consumable.emit(id, price)
		return
	var it := Items.get_item(id)
	var cost := _cost(id)
	if cost > purse:
		_msg = "Not enough gold - %dg short." % (cost - purse)
		_msg_t = 2.0
		_refresh()
		return
	purse -= cost
	# Keep the stall self-consistent before anyone else reacts: this is the shop's
	# VIEW of the world, never saved state. The owning scene still decides whether
	# the item becomes run gear or banked gear.
	if not owned.has(id):
		owned.append(id)
	scope[String(it["slot"])] = id
	_msg = "Equipped %s%s" % [String(it["name"]), "" if cost == 0 else "  (-%dg)" % cost]
	_msg_t = 2.0
	_refresh()
	Sfx.play("buy", -4.0)
	bought.emit(id, cost)

## ---- the buy-back counter (lobby only) --------------------------------------
## What can leave your rack for gold: draughts sitting in the stash, and any gear you
## own but are NOT wearing. The counter stays OFF the schedule in a run - down in the
## dark there is no one to sell to, only the stall's two buying pages.
func _sell_ids() -> Array:
	var out: Array = []
	if mode != "lobby":
		return out
	var dr: Array = GameState.stash.keys()
	dr.sort()
	for id in dr:
		if int(GameState.stash.get(id, 0)) > 0:
			out.append(String(id))
	var ow: Array = owned.duplicate()
	ow.sort()
	for id in ow:
		var it := Items.get_item(String(id))
		if it.is_empty():
			continue
		if not _equipped(String(id), String(it["slot"])):
			out.append(String(id))
	return out

func _sell_kind(id: String) -> String:
	return "draught" if not Items.consumable(id).is_empty() else "gear"

## A sale mutates the save directly, exactly like a lobby buy does, so the counter
## still works when nothing is listening. `sold` lets the owning scene settle the
## banner and credits; the transaction itself never rides on it.
func _sell(i: int) -> void:
	if mode != "lobby" or i >= _total():
		return
	var id: String = _ids()[i]
	if _sell_kind(id) == "draught":
		var have := int(GameState.stash.get(id, 0))
		if have <= 0:
			return
		var pay := Items.draught_pawn_value(id)
		purse += pay
		if have <= 1:
			GameState.stash.erase(id)
		else:
			GameState.stash[id] = have - 1
		GameState.save_game()
		_msg = "Sold %s  (+%dg)" % [Items.consumable_name(id), pay]
		_msg_t = 2.0
		_refresh()
		Sfx.play("buy", -4.0)
		sold.emit(id, pay, "draught")
		return
	var it := Items.get_item(id)
	if it.is_empty():
		return
	if _equipped(id, String(it["slot"])):
		_msg = "That one is on your back - unpick it before you pawn it."
		_msg_t = 2.0
		_refresh()
		return
	var pay2 := Items.pawn_value(id)
	purse += pay2
	owned.erase(id)
	GameState.owned.erase(id)
	GameState.save_game()
	_msg = "Pawned %s  (+%dg)" % [String(it["name"]), pay2]
	_msg_t = 2.0
	_refresh()
	Sfx.play("buy", -4.0)
	sold.emit(id, pay2, "gear")
