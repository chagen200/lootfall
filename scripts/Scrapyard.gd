extends CanvasLayer
## THE SCRAPYARD - the hub's furnace. Smelt what you outgrew, or gamble a slot
## back at the depth you have earned.
##
## Opened from the hub with Y. Same skin as the Kennel: rows on the left, a live
## plate on the right, nothing hidden. Two verbs on the row you stand on:
##   ENTER  REFORGE - pay the furnace's price and draw a FRESH piece for the SAME
##          slot out of the deepest floor you have ever reached. The piece that was
##          in the slot is NEVER destroyed - it stays in your collection; you are
##          re-rolling the SLOT, not spending the item.
##   X      SMELT - cash the slot's piece in for its pawn price. One-way: the piece
##          leaves your loadout for good and the credits land in your purse.
##
## The furnace never hands back junk from above your depth: a crawler who has only
## ever seen floor 3 rolls tier-1 pieces, one who reached floor 12 rolls tier-3.
## Deeper legs, better rerolls - that is the whole economy. No stat is invented here;
## the plate only prints what the world already rolls and pays.

const ItemsData := preload("res://scripts/Items.gd")

signal closed

const SLOT_LABEL := {"weapon": "WEAPON", "armor": "ARMOR", "trinket": "TRINKET", "charm": "CHARM", "relic": "RELIC"}

var _slots: Array = []
var _sel := 0
var _rows: Array[Label] = []
var _subs: Array[Label] = []
var _plate: Control
var _head: Label
var _purse: Label
var _detail: Label
var _flash: Label

func _ready() -> void:
	layer = 27
	add_to_group("menu_open")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_collect_slots()
	_build()
	_refresh()

## Rows are the slots the item table actually has, in its own order - so a new
## slot added to Items.gd appears here without touching this file.
func _collect_slots() -> void:
	_slots.clear()
	for id in ItemsData.ITEMS:
		var s := String(ItemsData.ITEMS[id].get("slot", ""))
		if s != "" and not _slots.has(s):
			_slots.append(s)
	if _slots.is_empty():
		_slots.append("weapon")

func _row_count() -> int:
	return _slots.size()

func _row_slot(i: int) -> String:
	if i < 0 or i >= _slots.size():
		return ""
	return String(_slots[i])

func _label(slot: String) -> String:
	return String(SLOT_LABEL.get(slot, slot.to_upper()))

func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.035, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)

	var panel := Panel.new()
	panel.position = Vector2(84, 40)
	panel.size = Vector2(1112, 626)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.065, 1.0)
	sb.border_color = Color(0.50, 0.30, 0.16, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	root.add_child(panel)

	var head := _mk(Vector2(26, 16), Vector2(760, 40), 30, Color(1.0, 0.66, 0.34))
	head.text = "THE SCRAPYARD  -  smelt it down, or roll the dice on the same slot"
	panel.add_child(head)

	_head = _mk(Vector2(640, 22), Vector2(446, 32), 18, Color(0.85, 0.72, 0.5))
	_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel.add_child(_head)

	var sub := _mk(Vector2(26, 60), Vector2(1060, 24), 16, Color(0.55, 0.55, 0.62))
	sub.text = "A reforge never destroys what you are wearing - it re-rolls the slot at the depth you have earned."
	panel.add_child(sub)

	for i in _row_count():
		var y := 108 + i * 74
		var l := _mk(Vector2(26, y), Vector2(420, 30), 22, Color(0.88, 0.88, 0.92))
		_rows.append(l)
		panel.add_child(l)
		var s := _mk(Vector2(26, y + 30), Vector2(440, 24), 15, Color(0.5, 0.5, 0.58))
		_subs.append(s)
		panel.add_child(s)

	_plate = Control.new()
	_plate.position = Vector2(486, 100)
	_plate.size = Vector2(602, 384)
	_plate.draw.connect(_draw_plate)
	panel.add_child(_plate)

	_purse = _mk(Vector2(486, 470), Vector2(602, 28), 17, Color(0.86, 0.78, 0.5))
	_purse.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel.add_child(_purse)

	var div := ColorRect.new()
	div.color = Color(0.26, 0.20, 0.14, 0.8)
	div.position = Vector2(26, 524)
	div.size = Vector2(1060, 1)
	panel.add_child(div)

	_detail = _mk(Vector2(26, 534), Vector2(1060, 34), 17, Color(0.72, 0.72, 0.8))
	panel.add_child(_detail)

	_flash = _mk(Vector2(26, 566), Vector2(1060, 26), 16, Color(0.9, 0.72, 0.42))
	panel.add_child(_flash)

	var hint := _mk(Vector2(26, 592), Vector2(1060, 26), 15, Color(0.46, 0.46, 0.54))
	hint.text = "W/S pick a slot   ENTER reforge it   X smelt it for credits   ESC back to the hub   (Y opens this from the hub)"
	panel.add_child(hint)

func _mk(pos: Vector2, size: Vector2, px: int, col: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = size
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	return l

## The plate: what sits in the slot now, what it would pay if smelted, what the
## furnace wants to reforge it, and the honest size of the bet - how many pieces
## the roll can land on at your depth.
func _draw_plate() -> void:
	if not is_instance_valid(_plate):
		return
	var r: Rect2 = Rect2(Vector2.ZERO, _plate.size)
	_plate.draw_rect(r, Color(0.085, 0.07, 0.06), true)
	_plate.draw_rect(r, Color(0.42, 0.26, 0.14), false, 1.0)
	var f := ThemeDB.fallback_font
	var slot := _row_slot(_sel)
	var id := String(GameState.equipped.get(slot, ""))
	var cost := ItemsData.reforge_cost(GameState.best_floor)
	var band := _band_pool(slot)

	# a furnace glow behind the plate, breathing with the counter
	var t := float(Time.get_ticks_msec()) / 1000.0
	var glow := 0.10 + 0.05 * sin(t * 2.4)
	_plate.draw_circle(Vector2(r.size.x * 0.5, r.size.y * 0.30), 92.0, Color(1.0, 0.5, 0.2, glow))
	_plate.draw_circle(Vector2(r.size.x * 0.5, r.size.y * 0.30), 56.0, Color(1.0, 0.62, 0.28, glow * 1.4))

	if id == "":
		_plate.draw_string(f, Vector2(28, 44), "%s  -  EMPTY" % _label(slot), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.72, 0.72, 0.8))
		_plate.draw_string(f, Vector2(28, 84), "nothing equipped in this slot.", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.5, 0.5, 0.58))
		_plate.draw_string(f, Vector2(28, 118), "Equip a piece from the market, then bring it here.", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.44, 0.44, 0.52))
		return

	var it: Dictionary = ItemsData.get_item(id)
	var nm := String(it.get("name", id))
	var tier := int(it.get("tier", 1))
	_plate.draw_string(f, Vector2(28, 44), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color(1.0, 0.86, 0.5))
	_plate.draw_string(f, Vector2(28, 74), "%s  -  tier %d" % [_label(slot), tier], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.6, 0.6, 0.68))

	var per: Dictionary = it.get("per", {})
	var yy := 108
	for key in per:
		var k := String(key)
		var v := float(per[key])
		var val_s := "%+d" % int(round(v)) if k == "hp" else "%+d%%" % int(round(v * 100.0))
		_plate.draw_string(f, Vector2(28, yy), "%s   %s" % [val_s, _per_word(k)],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.80, 0.88, 0.92))
		yy += 26

	var blur: String = String(it.get("blurb", ""))
	if blur != "":
		yy += 8
		_plate.draw_string(f, Vector2(28, yy), blur, HORIZONTAL_ALIGNMENT_LEFT, 560.0, 15, Color(0.55, 0.6, 0.66))
		yy += 26

	# the honest ledger: what it pays, what a roll costs, how big the pool is
	yy = maxi(yy + 10, 260)
	_plate.draw_string(f, Vector2(28, yy), "SMELT VALUE      %d credits" % GameState.smelt_value(slot),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.82, 0.78, 0.6))
	_plate.draw_string(f, Vector2(28, yy + 28), "REFORGE COST     %d credits" % cost,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.95, 0.66, 0.4) if GameState.credits >= cost else Color(0.8, 0.44, 0.4))
	_plate.draw_string(f, Vector2(28, yy + 56), "the roll can land on %d %s piece%s at deepest floor %d" % [
		band, _label(slot).to_lower(), "" if band == 1 else "s", GameState.best_floor],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.54, 0.54, 0.62))

## How many pieces the reforge can pull for this slot at the current depth band.
func _band_pool(slot: String) -> int:
	var f := maxi(1, GameState.best_floor)
	var tier := clampi(1 + int(f / 4), 1, 3)
	var n := 0
	for id in ItemsData.ITEMS:
		var it: Dictionary = ItemsData.ITEMS[id]
		if String(it.get("slot", "")) == slot and int(it.get("tier", 1)) == tier:
			n += 1
	if n == 0:
		for id in ItemsData.ITEMS:
			if String(ItemsData.ITEMS[id].get("slot", "")) == slot:
				n += 1
	return n

func _per_word(k: String) -> String:
	match k:
		"dmg": return "all damage"
		"cd": return "cooldown"
		"sword": return "sword damage"
		"gun": return "gun damage"
		"magic": return "magic damage"
		"hp": return "max health"
		"armor": return "armour"
		"taken": return "damage taken"
		_: return k

func _refresh() -> void:
	_head.text = "reforges fired: %d" % GameState.reforges
	_purse.text = "banked credits: %d" % GameState.credits
	for i in _rows.size():
		var slot := _row_slot(i)
		var id := String(GameState.equipped.get(slot, ""))
		var mark := ">" if i == _sel else " "
		var ink := Color(1.0, 0.92, 0.55) if i == _sel else Color(0.88, 0.88, 0.92)
		if id == "":
			_rows[i].text = "%s %s   -  empty" % [mark, _pad(_label(slot), 14)]
			_subs[i].text = "nothing in this slot yet"
			_subs[i].add_theme_color_override("font_color", Color(0.44, 0.44, 0.52))
			if i == _sel:
				ink = Color(0.7, 0.7, 0.78)
		else:
			var nm := String(ItemsData.get_item(id).get("name", id))
			_rows[i].text = "%s %s   %s" % [mark, _pad(_label(slot), 14), nm]
			_subs[i].text = "smelt %d  /  reforge %d credits" % [GameState.smelt_value(slot), ItemsData.reforge_cost(GameState.best_floor)]
			_subs[i].add_theme_color_override("font_color", Color(0.5, 0.5, 0.58))
		_rows[i].add_theme_color_override("font_color", ink)

	var slot2 := _row_slot(_sel)
	var id2 := String(GameState.equipped.get(slot2, ""))
	if id2 == "":
		_detail.text = "%s is empty - there is nothing here to smelt or reforge." % _label(slot2)
	else:
		_detail.text = "%s: ENTER to reforge the slot (%d credits) - your %s stays in the collection.   X to smelt it for %d." % [
			_label(slot2), ItemsData.reforge_cost(GameState.best_floor),
			String(ItemsData.get_item(id2).get("name", id2)), GameState.smelt_value(slot2)]
	if is_instance_valid(_plate):
		_plate.queue_redraw()

func _pad(s: String, n: int) -> String:
	while s.length() < n:
		s += " "
	return s

func _reforge() -> void:
	var slot := _row_slot(_sel)
	var r := GameState.reforge_slot(slot)
	if r.get("ok", false):
		_flash.text = "the furnace hands back %s - %s stays in the collection." % [
			String(ItemsData.get_item(String(r["id"])).get("name", r["id"])),
			String(ItemsData.get_item(String(r["kept"])).get("name", r["kept"]))]
		Achievements.note("reforges")
	else:
		match String(r.get("reason", "")):
			"empty":
				_flash.text = "nothing in %s to reforge." % _label(slot)
			"poor":
				_flash.text = "the furnace wants %d credits - you have %d." % [int(r.get("cost", 0)), GameState.credits]
			_:
				_flash.text = "the furnace refuses."
	_refresh()

func _smelt() -> void:
	var slot := _row_slot(_sel)
	var gain := GameState.smelt_slot(slot)
	if gain < 0:
		_flash.text = "nothing in %s to smelt." % _label(slot)
	else:
		_flash.text = "smelted for %d credits. the slot is bare." % gain
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	var k := Pad.k_of(event)
	if k != 0:
		match k:
			KEY_W, KEY_UP:
				_sel = wrapi(_sel - 1, 0, _row_count())
				_flash.text = ""
				_refresh()
			KEY_S, KEY_DOWN:
				_sel = wrapi(_sel + 1, 0, _row_count())
				_flash.text = ""
				_refresh()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_reforge()
			KEY_X:
				_smelt()
			KEY_ESCAPE, KEY_Y, KEY_Q:
				closed.emit()
				queue_free()
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if is_instance_valid(_plate):
		_plate.queue_redraw()
