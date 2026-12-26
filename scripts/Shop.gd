extends CanvasLayer
const UIAnim := preload("res://scripts/UIAnim.gd")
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

## The peddler's behind-the-counter gambles, run-only. You pay for a ROLL, not a
## promise: the crate is opened by the same seeded roller the Gatekeeper uses, so
## the reveal is honest and a gate can pin the seed and know the contents.
const BOXES: Array = [
	{"key": "crate", "name": "CRACKED CRATE", "cost": 40, "band": 0,
		"blurb": "Sealed by someone who did not care what went in."},
	{"key": "strongbox", "name": "SEALED CRATE", "cost": 90, "band": 1,
		"blurb": "Packed for a deeper floor than the one you are on."},
	{"key": "warded", "name": "WARDED STRONGBOX", "cost": 180, "band": 2,
		"blurb": "Warded against being opened. You are opening it anyway."},
]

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
var page := 0                   # 0 = wares (gear), 1 = draughts, 2 = sell (lobby only), 3 = mystery boxes (run only)
var _box_n := 0                 # how many boxes this stall has opened (each buy rolls a fresh seed)
var box_seed_override := -1     # QA: pin the seed so a gate can expect an exact reveal
var _sel := 0
var _msg := ""
var _msg_t := 0.0

var _root: Control
var _purse_lbl: Label
## The stall is a grid of cards, not a text list: a 3x2 window onto however many
## lines the page has, counted down each column and on to the next, so DOWN is
## always the next line and a long buy-back list scrolls instead of being cut off.
const CARD_COLS := 3
const CARD_ROWS := 2
const CARDS := CARD_COLS * CARD_ROWS
var _first := 0                 # page line shown in the top-left card
var _cards: Array[Panel] = []
var _tab_lbls: Array[Label] = []
var _card_name: Array[Label] = []
var _card_tag: Array[Label] = []
var _card_chip: Array[Label] = []
var _card_glyph: Array[Polygon2D] = []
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
			page = clampi(int(String(a).substr(12)), 0, 3)
	_build()
	_refresh()

	UIAnim.open(self)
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
	Chrome.rule(panel, Vector2(26, 130), 1060.0, Color(0.35, 0.27, 0.12, 1.0), 2.0)

	_purse_lbl = _mk(Vector2(720, 24), Vector2(366, 32), 22, Color(0.6, 0.85, 0.6))
	_purse_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel.add_child(_purse_lbl)

	_sub_lbl = _mk(Vector2(26, 62), Vector2(1060, 26), 16, Color(0.55, 0.55, 0.62))
	_sub_base = ("Carried gold, carried gear: die and both are gone." if mode == "run"
		else "Banked gold, permanent gear - and draughts that load your next dive.")
	_sub_lbl.text = _sub_base
	panel.add_child(_sub_lbl)

	# Page tabs: the page you are on is lit, the others wait. TAB, a side-flick and
	# a click on a tab all walk the same ring.
	var tx := 26.0
	for pg in _pages_shown():
		var t := _mk(Vector2(tx, 96), Vector2(150, 30), 15, Color(0.62, 0.62, 0.7))
		t.text = String(["WARES", "DRAUGHTS", "SELL", "MYSTERY"][pg])
		t.text = String(["WARES", "DRAUGHTS", "SELL", "MYSTERY"][pg])
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.mouse_filter = Control.MOUSE_FILTER_STOP
		t.gui_input.connect(_tab_input.bind(int(pg)))
		panel.add_child(t)
		_tab_lbls.append(t)
		tx += 162

	# Six card slots, built once: _refresh only repaints and refills them. The icon
	# box is a clean 2x on the 64px icon art.
	for i in CARDS:
		var c := Panel.new()
		c.position = Vector2(24 + (i / CARD_ROWS) * 364, 142 + (i % CARD_ROWS) * 172)
		c.size = Vector2(Chrome.CARD_W, Chrome.CARD_H)
		c.mouse_filter = Control.MOUSE_FILTER_STOP
		c.gui_input.connect(_card_input.bind(i))
		Chrome.card_paint(c, 0)
		panel.add_child(c)
		_cards.append(c)
		var ic := TextureRect.new()
		ic.position = Vector2(14, 14)
		ic.size = Vector2(128, 128)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(ic)
		_icons.append(ic)
		# A drawn mark for anything without icon art yet, centred in the icon box.
		_card_glyph.append(Chrome.glyph(c, "spark", Vector2(78, 78), Color(0.45, 0.45, 0.55, 0.9), 4.0))
		var nm := _mk(Vector2(156, 12), Vector2(176, 46), 18, Color(0.9, 0.9, 0.94))
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c.add_child(nm)
		_card_name.append(nm)
		var tg := _mk(Vector2(156, 62), Vector2(176, 20), 13, Color(0.6, 0.55, 0.42))
		c.add_child(tg)
		_card_tag.append(tg)
		var ch := _mk(Vector2(156, 112), Vector2.ZERO, 15, Color(0.95, 0.85, 0.45))
		ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(ch)
		_card_chip.append(ch)

	_detail = _mk(Vector2(26, 488), Vector2(1060, 84), 18, Color(0.72, 0.72, 0.8))
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint = _mk(Vector2(26, 588), Vector2(1060, 30), 16, Color(0.5, 0.5, 0.58))
	## the hint names the tabs this shop actually shows, read off the tab buttons
	var names: Array[String] = []
	for pg in _pages_shown():
			names.append(String(["WARES", "DRAUGHTS", "SELL", "MYSTERY"][int(pg)]).to_lower())
	var tabs := "/".join(names)
	_hint.text = "W/S select   ENTER buy/equip   click: pick a card, click again to buy   %sB or ESC close" % (
		("TAB, side-flick or the tabs: " + tabs + "   ") if shelf.size() > 0 else "")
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

## The pages that get a tab: with no draught shelf there is no shelf page to walk to.
func _pages_shown() -> Array:
	if shelf.size() > 0:
		return _pages()
	return [0, 2] if mode == "lobby" else [0]   # untyped: a ternary of literals

## The name on the lit tab - what a gate reads instead of the old purse caption.
func tab_label() -> String:
	var pages := _pages_shown()
	var at := pages.find(page)
	return String(_tab_lbls[at].text) if (at != -1 and at < _tab_lbls.size()) else ""

## Keep the chosen line inside the 3x2 window; the window only ever moves by a
## column at a time, so cards never swap places under the pointer.
func _ensure_visible() -> void:
	if _sel < _first:
		_first = _sel - (_sel % CARD_ROWS)
	elif _sel >= _first + CARDS:
		_first = _sel - (_sel % CARD_ROWS) - (CARDS - CARD_ROWS)
	_first = maxi(0, _first)

func _tab_input(ev: InputEvent, pg: int) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		if page != pg:
			page = pg
			_sel = 0
			_first = 0
			_refresh()

## Click once to pick a card, click the picked card to buy it - the same two steps
## the keys take, so a phone reaches every card and every deal.
func _card_input(ev: InputEvent, i: int) -> void:
	if not (ev is InputEventMouseButton) or not ev.pressed:
		return
	if ev.button_index != MOUSE_BUTTON_LEFT:
		return
	if _first + i != _sel:
		_sel = _first + i
		_refresh()
	elif _sel < _total():
		_buy(_sel)

## One card slot, every page: gear, draughts, the buy-back counter, the mystery boxes
## and the locked-draught teasers all pass through here, so they share one look.
## price: -3 locked teaser, -2 equipped, -1 owned (a free re-equip), 0+ costs gold.
func _paint_card(i: int, teasers: Array) -> void:
	var idx := _first + i
	var p := _cards[i]
	var id := ""
	var nm := ""
	var tg := ""
	var hint := ""
	var price := -3
	var dim := false
	var state := 0
	if idx < _total():
		id = String(_ids()[idx])
		state = 1
		hint = String(Items.get_item(id).get("slot", "")) if page == 0 or (page == 2 and _sell_kind(id) == "gear") else ""
		if page == 3:
			var b: Dictionary = BOXES[idx]
			nm = String(b["name"])
			tg = "MYSTERY BOX"
			hint = "box"
			price = int(b["cost"])
			dim = price > purse
		elif page == 2 and _sell_kind(id) == "draught":
			nm = Items.consumable_name(id)
			tg = "DRAUGHT  x%d" % int(GameState.stash.get(id, 0))
			hint = "draught"
			price = Items.draught_pawn_value(id)
		elif page == 2:
			var git := Items.get_item(id)
			nm = String(git.get("name", id))
			tg = "%s  T%d  SPARE" % [String(git.get("slot", "")).to_upper(), int(git.get("tier", 1))]
			price = Items.pawn_value(id)
		elif page == 1:
			var c := Items.consumable(id)
			nm = String(c.get("name", id))
			tg = "DRAUGHT"
			hint = "draught"
			price = Items.consumable_price(id, floor_no)
			dim = price > purse
		else:
			var it := Items.get_item(id)
			var slot := String(it.get("slot", ""))
			nm = String(it.get("name", id))
			tg = "%s  T%d" % [slot.to_upper(), int(it.get("tier", 1))]
			if _equipped(id, slot):
				price = -2
			elif _owns(id):
				price = -1
			else:
				price = _cost(id)
				dim = price > purse
		if idx == _sel:
			state = 2
		elif dim:
			state = 3
	elif page == 1 and idx - _total() < teasers.size():
		## Draughts that are not for sale yet get a dim teaser card, so a shallow
		## shelf reads as "more later" instead of broken.
		id = String(teasers[idx - _total()])
		var tc := Items.consumable(id)
		nm = String(tc.get("name", ""))
		hint = "draught"
		state = 4
	Chrome.card_paint(p, state)
	p.visible = state != 0
	_card_name[i].text = nm
	_card_name[i].add_theme_color_override("font_color",
		Color(1.0, 0.92, 0.55) if state == 2 else (Color(0.42, 0.42, 0.5) if state >= 3 else Color(0.9, 0.9, 0.94)))
	_card_tag[i].text = tg
	_card_tag[i].visible = tg != ""
	_card_tag[i].add_theme_color_override("font_color",
		Color(0.72, 0.64, 0.44) if state == 2 else Color(0.6, 0.55, 0.42))
	var tx := _icon(id) if id != "" else null
	_icons[i].texture = tx
	_icons[i].visible = tx != null
	_icons[i].modulate = (Color(1, 1, 1, 1) if state == 2
		else (Color(0.5, 0.5, 0.58, 0.55) if state >= 3 else Color(0.82, 0.82, 0.88, 1)))
	var g := _card_glyph[i]
	g.visible = tx == null and state != 0
	if g.visible:
		g.polygon = Chrome.glyph_points(Chrome.glyph_for(id, hint), 4.0)
		g.color = (Color(0.95, 0.85, 0.45, 0.95) if state == 2
			else (Color(0.4, 0.4, 0.48, 0.5) if state >= 3 else Color(0.45, 0.45, 0.55, 0.9)))
	var chip := _card_chip[i]
	chip.visible = state != 0
	match price:
		-3:
			chip.text = "LOCKED - FLOOR %d" % Items.shelf_unlock(id)
			Chrome.chip(chip, Color(0.42, 0.42, 0.5), Color(0.2, 0.2, 0.25))
		-2:
			chip.text = "EQUIPPED"
			Chrome.chip(chip, Color(0.6, 0.88, 0.72), Color(0.3, 0.5, 0.4))
		-1:
			chip.text = "OWNED"
			Chrome.chip(chip, Color(0.6, 0.8, 0.9), Color(0.3, 0.45, 0.5))
		_:
			chip.text = "+%dg" % price if page == 2 else "%dg" % price
			if dim:
				Chrome.chip(chip, Color(0.9, 0.5, 0.45), Color(0.45, 0.2, 0.18))
			else:
				Chrome.chip(chip, Color(0.95, 0.85, 0.45) if page != 2 else Color(0.6, 0.8, 0.9), Color(0.5, 0.4, 0.15))

## The flavour line for whatever is chosen - the cards carry the facts, the strip
## under the grid carries the story and the deal.
func _blurb(i: int) -> String:
	if i < 0 or i >= _total():
		return ""
	if page == 3:
		return String(BOXES[i].get("blurb", ""))
	var id: String = _ids()[i]
	if page == 1 or (page == 2 and _sell_kind(id) == "draught"):
		return String(Items.consumable(id).get("blurb", ""))
	return String(Items.get_item(id).get("blurb", ""))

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
	if page == 3:
		var ks: Array = []
		for b in BOXES:
			ks.append(String(b["key"]))
		return ks
	if page == 2:
		return _sell_ids()
	return shelf if page == 1 else _offers

## The pages the stall actually has: gear, then the draught shelf, then - back in the
## lobby - the buy-back counter, or - down in the dark - the peddler's mystery boxes.
func _pages() -> Array:
	return [0, 1, 2] if mode == "lobby" else [0, 1, 3]   # untyped: a ternary of literals is not Array[int]

## TAB - or a sideways flick on a phone - walks the pages the stall actually has.
func _next_page() -> int:
	var pages := _pages()
	var at := pages.find(page)
	return pages[(at + 1) % pages.size()] if at != -1 else 0

## The other way round the same ring: the left flick and the left arrow.
func _prev_page() -> int:
	var pages := _pages()
	var at := pages.find(page)
	return pages[(at - 1 + pages.size()) % pages.size()] if at != -1 else 0

func _total() -> int:
	return _ids().size()

func _cost(id: String) -> int:
	return 0 if _owns(id) else Items.price_at(id, floor_no)

func _unhandled_input(event: InputEvent) -> void:
	var k := Pad.k_of(event)
	if k != 0:
		match k:
			KEY_TAB, KEY_RIGHT:
				if shelf.size() > 0:
					page = _next_page()
					_sel = 0
					_first = 0
					_refresh()
			KEY_LEFT:
				if shelf.size() > 0:
					page = _prev_page()
					_sel = 0
					_first = 0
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
	if page == 3:
		var b: Dictionary = BOXES[i]
		return "%s %s %s %s" % [mark, _pad(String(b["name"]), 19),
			_pad("%dg" % int(b["cost"]), 8), String(b["blurb"])]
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
	_ensure_visible()
	_purse_lbl.text = "%s  %dg" % ["CARRIED" if mode == "run" else "BANKED", purse]
	var pages := _pages_shown()
	for i in _tab_lbls.size():
		Chrome.tab_paint(_tab_lbls[i], i < pages.size() and int(pages[i]) == page)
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
	for i in CARDS:
		_paint_card(i, teasers)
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
	elif page == 3 and _sel < _total():
		_detail.text = "ENTER opens the %s for %dg - whatever is inside is inside." % [
			String(BOXES[_sel]["name"]), int(BOXES[_sel]["cost"])]
		_detail.add_theme_color_override("font_color", Color(0.9, 0.7, 0.5))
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
	if _msg == "" and _total() == 0:
		## an empty page says why it is empty instead of showing a blank board
		_detail.text = "Nothing to sell right now - spare gear and draughts show up here." \
			if page == 2 else "Nothing on this shelf right now - come back on a later floor."
		_detail.add_theme_color_override("font_color", Color(0.72, 0.72, 0.8))
	elif _msg == "" and _sel < _total():
		var bl := _blurb(_sel)
		if bl != "":
			_detail.text = "%s  %s" % [bl, _detail.text]

func _buy(i: int) -> void:
	if page == 2:
		_sell(i)          # the buy-back counter shares the select/ENTER row machinery
		return
	if page == 3:
		_buy_box(i)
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
		Sfx.play("error", -6.0)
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

## ---- the peddler's mystery boxes (run only) ---------------------------------
## A gamble, not a shelf: you pay for a roll. The crate opens onto whatever the
## seeded roller says; a gear reveal reports through `bought` and a draught through
## `bought_consumable`, so the owning scene settles it like any other buy. A box
## rolls at its own depth band (band*3 floors deeper), so a strongbox is worth its
## price and a shallow crate can never out-punch its own band.
func _buy_box(i: int) -> void:
	if i < 0 or i >= BOXES.size():
		return
	var b: Dictionary = BOXES[i]
	var cost := int(b["cost"])
	if cost > purse:
		_msg = "Not enough gold - %dg short." % (cost - purse)
		_msg_t = 2.0
		_refresh()
		return
	purse -= cost
	_box_n += 1
	var seed_v: int = (box_seed_override + _box_n) if box_seed_override >= 0 else randi()
	var rf := maxi(1, floor_no + int(b["band"]) * 3)
	var roll: Dictionary = Items.roll_box(rf, seed_v)
	Sfx.play("buy", -4.0)
	Sfx.play("shatter", -4.0)
	if String(roll.get("kind", "")) == "gear":
		var gid := String(roll.get("id", ""))
		var git := Items.get_item(gid)
		if not owned.has(gid):
			owned.append(gid)
		scope[String(git["slot"])] = gid
		_msg = "%s opens: %s!" % [String(b["name"]), String(git.get("name", gid))]
		_msg_t = 2.6
		_refresh()
		bought.emit(gid, cost)
		return
	var cid := String(roll.get("id", "heal_potion"))
	## A lobby peddler banks the draught straight into the stash, exactly like a
	## lobby shelf buy, so the counter still works when nothing is listening.
	if mode == "lobby":
		GameState.stash[cid] = int(GameState.stash.get(cid, 0)) + 1
		GameState.save_game()
	_msg = "%s opens: %s!" % [String(b["name"]), Items.consumable_name(cid)]
	_msg_t = 2.6
	_refresh()
	bought_consumable.emit(cid, cost)

## How many boxes the peddler keeps behind the counter, and one by index - exposed
## so a headless gate can walk them without reaching into the const.
func box_count() -> int:
	return BOXES.size()

func box_at(i: int) -> Dictionary:
	return BOXES[i] if (i >= 0 and i < BOXES.size()) else {}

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
