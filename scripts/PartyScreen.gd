extends CanvasLayer
const UIAnim := preload("res://scripts/UIAnim.gd")
## THE MUSTER - the party sheet.
## Co-op is real (Net.gd + RemoteHero.gd); this is the board where a crawler sees
## who is down here with them and how to get a friend in. Read-only by design:
## the wire owns the truth, this only draws it.

const Looks := preload("res://scripts/Looks.gd")
const Chrome := preload("res://scripts/Chrome.gd")

signal closed

var _head: Label
var _sub: Label
var _rows: Array = []      # { panel, name, tag, bar_bg, bar, hp_lbl }
var _foot: Label
var _host_ip: Label

const ROW_H := 62.0
const ROW_W := 640.0
const ROWS := 4

func _ready() -> void:
	layer = 27
	add_to_group("menu_open")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_refresh()
	UIAnim.open(self)

func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var bg := ColorRect.new()
	bg.color = Color(0.015, 0.015, 0.025, 0.86)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)

	var panel := Panel.new()
	panel.position = Vector2(300, 70)
	panel.size = Vector2(680, 486)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.045, 0.05, 0.062, 1.0)
	sb.border_color = Color(0.26, 0.4, 0.42, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	root.add_child(panel)

	var title := _label(Vector2(24, 14), Vector2(400, 34), 28, Color(0.62, 0.95, 0.9))
	title.text = "THE MUSTER"
	panel.add_child(title)
	Chrome.glyph(panel, "chevron", Vector2(238, 30), Color(0.62, 0.95, 0.9, 0.85), 1.1)
	Chrome.rule(panel, Vector2(24, 47), 632.0, Color(0.26, 0.4, 0.42), 2.0)

	_head = _label(Vector2(24, 50), Vector2(620, 24), 15, Color(0.66, 0.72, 0.75))
	panel.add_child(_head)

	_sub = _label(Vector2(24, 72), Vector2(620, 22), 12, Color(0.48, 0.55, 0.58))
	panel.add_child(_sub)

	for i in ROWS:
		var y := 104.0 + float(i) * (ROW_H + 8.0)
		var row := Panel.new()
		row.position = Vector2(20, y)
		row.size = Vector2(ROW_W, ROW_H)
		var rsb := StyleBoxFlat.new()
		rsb.bg_color = Color(0.07, 0.08, 0.09, 1.0)
		rsb.border_color = Color(0.14, 0.18, 0.2, 1.0)
		rsb.set_border_width_all(1)
		rsb.set_corner_radius_all(4)
		row.add_theme_stylebox_override("panel", rsb)
		panel.add_child(row)

		var nm := _label(Vector2(12, 6), Vector2(300, 22), 17, Color(0.86, 0.9, 0.9))
		row.add_child(nm)
		var tg := _label(Vector2(12, 28), Vector2(340, 18), 12, Color(0.52, 0.6, 0.62))
		row.add_child(tg)

		var barbg := ColorRect.new()
		barbg.position = Vector2(360, 14)
		barbg.size = Vector2(260, 10)
		barbg.color = Color(0.12, 0.14, 0.16, 1.0)
		row.add_child(barbg)

		var bar := ColorRect.new()
		bar.position = Vector2(360, 14)
		bar.size = Vector2(260, 10)
		bar.color = Color(0.4, 0.85, 0.55, 1.0)
		row.add_child(bar)

		var hl := _label(Vector2(360, 28), Vector2(260, 18), 12, Color(0.6, 0.68, 0.7))
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(hl)

		_rows.append({ "row": row, "name": nm, "tag": tg, "barbg": barbg, "bar": bar, "hp": hl })

	_host_ip = _label(Vector2(24, 388), Vector2(620, 40), 13, Color(0.58, 0.72, 0.85))
	panel.add_child(_host_ip)

	_foot = _label(Vector2(24, 436), Vector2(620, 40), 12, Color(0.45, 0.5, 0.52))
	panel.add_child(_foot)

func _label(pos: Vector2, size: Vector2, px: int, col: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = size
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	return l

func _game():
	return get_parent()

func _refresh() -> void:
	var g = _game()
	if g == null:
		return
	# the demo scene fakes a live party for screenshots; never touch the real net
	var demo: bool = bool(g._party_demo)
	var mode: String = "host" if demo else String(Net.mode)
	var peers: int = 1 + g._remotes.size() if bool(g._party_demo) else Net.peer_count()
	match mode:
		"host":
			var with_me: int = maxi(peers - 1, g._remotes.size())
			_head.text = "HOSTING - %d crawler%s down here with you - port %d" % [with_me, "" if with_me == 1 else "s", Net.PORT]
			_host_ip.text = "friends launch:  lootfall.exe --join=%s" % _local_ip()
			_foot.text = "The floor is yours: you spawn the monsters, you own their health, kills pay the whole party."
		"client":
			var st := "connected" if Net.connected else "dialing / dropped (%s)" % Net.last_error
			_head.text = "JOINED a party on floor %d - %s" % [int(g.fm.floor_num) if is_instance_valid(g.fm) else 1, st]
			_host_ip.text = "the host runs the dungeon - your exit opens when a Gatekeeper falls, for anyone."
			_foot.text = "P close     attacks and hits travel to the host; your look is what everyone else sees."
		_:
			_head.text = "SOLO - nobody down here but you and the dark"
			_host_ip.text = "to host:  lootfall.exe --host      to join:  lootfall.exe --join=<host ip>"
			_foot.text = "Up to 4 crawlers. Gatekeeper kills pay everyone still standing in the party."

	# roster: you first
	var rows := []
	var me_hp: int = 0
	var me_mhp: int = 1
	if is_instance_valid(g.player):
		me_hp = int(g.player.health)
		me_mhp = maxi(1, int(g.player.max_health))
	var me_lbl := "you"
	if is_instance_valid(g.player) and g.has_method("_hero_name"):
		me_lbl = "%s  (you)" % String(g._hero_name())
	var me_tag := "HOST" if mode == "host" else ("SOLO" if mode == "solo" else "CLIENT")
	if is_instance_valid(g.player):
		me_tag = "%s / %s   floor %d   %s" % [String(g.player.race_id).capitalize(),
			String(g.player.class_id).capitalize(),
			int(g.fm.floor_num) if is_instance_valid(g.fm) else 1, me_tag]
	rows.append({
		"name": me_lbl,
		"tag": me_tag,
		"hp": me_hp, "mhp": me_mhp,
	})

	var ids: Array = g._remotes.keys()
	ids.sort()
	for id in ids:
		var r = g._remotes[id]
		if not is_instance_valid(r):
			continue
		var st: Dictionary = r.last_state
		var rn := "%s / %s   floor %d   crawler %d" % [String(st.get("race", "?")).capitalize(),
			String(st.get("cls", "?")).capitalize(), int(st.get("floor", 1)), int(id)]
		rows.append({
			"name": String(st.get("name", "crawler %d" % int(id))),
			"tag": rn,
			"hp": int(r.hp), "mhp": maxi(1, int(r.max_hp)),
		})

	for i in ROWS:
		var r: Dictionary = _rows[i]
		var row: Panel = r["row"]
		var bar: ColorRect = r["bar"]
		row.visible = true
		if i >= rows.size():
			# spare chair: say so, so a 4-slot party reads as capacity, not a bug
			(r["name"] as Label).text = "open slot"
			(r["name"] as Label).modulate = Color(1, 1, 1, 0.45)
			(r["tag"] as Label).text = "a friend can join here"
			bar.size = Vector2(0, 10)
			(r["hp"] as Label).text = ""
			continue
		var d: Dictionary = rows[i]
		(r["name"] as Label).modulate = Color(1, 1, 1, 1)
		(r["name"] as Label).text = String(d["name"])
		(r["tag"] as Label).text = String(d["tag"])
		var frac := clampf(float(d["hp"]) / float(d["mhp"]), 0.0, 1.0)
		bar.size = Vector2(260.0 * frac, 10.0)
		bar.color = Color(0.38, 0.86, 0.52) if frac > 0.55 else (Color(0.95, 0.78, 0.3) if frac > 0.25 else Color(0.9, 0.3, 0.3))
		(r["hp"] as Label).text = "%d / %d" % [int(d["hp"]), int(d["mhp"])]

func _local_ip() -> String:
	var s: String = Net.local_ip()
	return s if s != "" else "127.0.0.1"

func _process(_d: float) -> void:
	_refresh()

func _close() -> void:
	Sfx.play("back", -10.0)
	closed.emit()
	queue_free()

func _unhandled_input(event: InputEvent) -> void:
	var k := Pad.k_of(event)
	if k == 0:
		return
	if k == KEY_P or k == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()
