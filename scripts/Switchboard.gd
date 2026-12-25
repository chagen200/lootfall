extends CanvasLayer
## THE SWITCHBOARD - the host's rule desk, mid-floor. [G]
##
## One panel: who is down here, how the drop is seated, which event is running,
## and every mechanic knob. The host (or a solo crawler, whose floor it already
## is) flips live - the wire carries every change to clients the moment it
## lands. Clients get a read-only mirror and a polite "the host runs the board".
##
## Keys/pad: W/S select, A/D act on the selection, ENTER confirms, B/ESC close.
## Every row is built from the Rules tables, so a new switch is data, not surgery.

signal closed

const Teams := preload("res://scripts/Teams.gd")
const STEP := 0.25
const ROW_H := 26.0
const CHIP_W := 96.0
const CHIP_GAP := 5.0

var _rows: Array = []          # {kind, key, panel, name, val}
var _chips: Array = []         # event chips: {panel, lbl, name}
var _sel := 0
var _ev_cursor := 0
var _title: Label
var _sub: Label
var _peers: Label
var _blurb: Label
var _summary: Label
var _deny_t := 0.0
var _t := 0.0

func _ready() -> void:
	layer = 26
	add_to_group("menu_open")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ev_cursor = maxi(0, Rules.EVENT_ORDER.find(Rules.event))
	_build()
	if not Rules.rules_changed.is_connected(_on_rules):
		Rules.rules_changed.connect(_on_rules)
	_refresh()

# ---- construction ------------------------------------------------------------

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
	panel.position = Vector2(200, 52)
	panel.size = Vector2(880, 616)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.045, 0.05, 0.062, 1.0)
	sb.border_color = Color(0.26, 0.4, 0.42, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	root.add_child(panel)

	_title = _label(Vector2(24, 12), Vector2(600, 38), 30, Color(0.62, 0.95, 0.9))
	_title.text = "THE SWITCHBOARD"
	panel.add_child(_title)
	_sub = _label(Vector2(24, 52), Vector2(832, 22), 14, Color(0.66, 0.72, 0.75))
	panel.add_child(_sub)
	_peers = _label(Vector2(24, 74), Vector2(832, 20), 13, Color(0.55, 0.68, 0.7))
	panel.add_child(_peers)

	var y := 102.0
	y = _section(panel, y, "THE DROP")
	_rows.append(_row(panel, y, "drop", "", "DROP MODE"))
	y += ROW_H + 6.0

	y = _section(panel, y, "EVENTS  -  one click, whole new night")
	_build_chips(panel, y)
	y += 30.0

	y = _section(panel, y, "MECHANICS")
	for k in Rules.KNOBS:
		_rows.append(_row(panel, y, "knob", String(k), String(Rules.KNOB_LABELS[k])))
		y += ROW_H + 2.0
	for k in Rules.FLAGS:
		_rows.append(_row(panel, y, "flag", String(k), String(Rules.KNOB_LABELS[k])))
		y += ROW_H + 2.0

	_summary = _label(Vector2(24, 560), Vector2(832, 24), 16, Color(0.95, 0.82, 0.4))
	panel.add_child(_summary)
	_blurb = _label(Vector2(24, 584), Vector2(832, 20), 13, Color(0.58, 0.63, 0.68))
	panel.add_child(_blurb)

func _build_chips(parent: Panel, y: float) -> void:
	var strip := Control.new()
	strip.position = Vector2(24, y)
	strip.size = Vector2(832, 28)
	parent.add_child(strip)
	for i in Rules.EVENT_ORDER.size():
		var ev_name := String(Rules.EVENT_ORDER[i])
		var chip := Panel.new()
		chip.position = Vector2(float(i) * (CHIP_W + CHIP_GAP), 0)
		chip.size = Vector2(CHIP_W, 26)
		var cs := StyleBoxFlat.new()
		cs.bg_color = Color(0.07, 0.08, 0.1, 1.0)
		cs.border_color = Color(0.16, 0.2, 0.22, 1.0)
		cs.set_border_width_all(1)
		cs.set_corner_radius_all(4)
		chip.add_theme_stylebox_override("panel", cs)
		strip.add_child(chip)
		var lbl := _label(Vector2(0, 4), Vector2(CHIP_W, 18), 12, Color(0.62, 0.68, 0.72))
		lbl.text = _event_label(ev_name)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip.add_child(lbl)
		chip.gui_input.connect(_chip_click.bind(i))
		_chips.append({"panel": chip, "lbl": lbl, "name": ev_name})

## Display name for an event id: gold_rush -> GOLD RUSH. The id IS the label.
func _event_label(id: String) -> String:
	return id.to_upper().replace("_", " ")

func _section(parent: Panel, y: float, text: String) -> float:
	var s := _label(Vector2(24, y), Vector2(832, 18), 13, Color(0.45, 0.55, 0.58))
	s.text = text.to_upper()
	parent.add_child(s)
	var rule := ColorRect.new()
	rule.position = Vector2(24, y + 18)
	rule.size = Vector2(832, 1)
	rule.color = Color(0.16, 0.22, 0.24, 1.0)
	parent.add_child(rule)
	return y + 24.0

func _row(parent: Panel, y: float, kind: String, key: String, label: String) -> Dictionary:
	var p := Panel.new()
	p.position = Vector2(24, y)
	p.size = Vector2(832, ROW_H)
	var rs := StyleBoxFlat.new()
	rs.bg_color = Color(0.06, 0.07, 0.085, 1.0)
	rs.border_color = Color(0.13, 0.17, 0.19, 1.0)
	rs.set_border_width_all(1)
	rs.set_corner_radius_all(4)
	p.add_theme_stylebox_override("panel", rs)
	parent.add_child(p)
	var nm := _label(Vector2(12, 5), Vector2(420, 18), 15, Color(0.8, 0.85, 0.86))
	nm.text = label
	p.add_child(nm)
	var vl := _label(Vector2(440, 5), Vector2(380, 18), 15, Color(0.6, 0.66, 0.7))
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	p.add_child(vl)
	return {"kind": kind, "key": key, "panel": p, "style": rs, "name": nm, "val": vl}

func _label(pos: Vector2, size: Vector2, px: int, col: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = size
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	return l

# ---- input -------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	_deny_t = max(0.0, _deny_t - delta)
	if Input.is_action_just_pressed("nav_down"):
		_sel = (_sel + 1) % _rows.size()
	elif Input.is_action_just_pressed("nav_up"):
		_sel = (_sel - 1 + _rows.size()) % _rows.size()
	elif Input.is_action_just_pressed("nav_left"):
		_act(-1)
	elif Input.is_action_just_pressed("nav_right"):
		_act(1)
	elif Input.is_action_just_pressed("nav_confirm"):
		_confirm()
	elif Input.is_action_just_pressed("nav_back"):
		_close()
		return
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	var k := Pad.k_of(event)
	if k == 0:
		return
	if k == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()

func _chip_click(ev: InputEvent, idx: int) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		_ev_cursor = idx
		_apply_event_at_cursor()

func _act(dir: int) -> void:
	if not Rules.may_edit():
		_deny()
		return
	var row: Dictionary = _rows[_sel]
	match String(row["kind"]):
		"drop":
			_cycle_drop()
		"knob":
			Rules.bump(String(row["key"]), dir * STEP)
		"flag":
			Rules.toggle_flag(String(row["key"]))
		"event":
			_ev_cursor = clampi(_ev_cursor + dir, 0, _chips.size() - 1)

func _confirm() -> void:
	if not Rules.may_edit():
		_deny()
		return
	var row: Dictionary = _rows[_sel]
	match String(row["kind"]):
		"event":
			_apply_event_at_cursor()
		"knob":
			Rules.set_knob(String(row["key"]), 1.0)     # confirm resets a knob to neutral
		"flag":
			Rules.toggle_flag(String(row["key"]))

func _cycle_drop() -> void:
	var modes: Array = Net.DROP_MODES
	var i := modes.find(Net.drop_mode)
	var next := String(modes[(i + 1) % modes.size()])
	if Net.mode == "host":
		Net.set_drop_mode(next)          # reseats the floor and pushes the table
	else:
		Net.drop_mode = next             # solo/local intent, same as the intake chip
	_net_note()

func _apply_event_at_cursor() -> void:
	var name := String(_chips[_ev_cursor]["name"])
	if Rules.apply_event(name):
		_net_note()

func _net_note() -> void:
	if Net.mode == "host" and Net.peers.size() > 1:
		if _sub != null:
			_sub.text = "BOARD PUSHED - every crawler down here just felt that"

func _deny() -> void:
	_deny_t = 1.6

func _close() -> void:
	Sfx.play("back", -10.0)
	closed.emit()
	queue_free()

# ---- refresh -----------------------------------------------------------------

func _on_rules(_table: Dictionary) -> void:
	_refresh()

func _refresh() -> void:
	if _title == null:
		return
	# authority line
	match Net.mode:
		"host":
			_sub.text = "HOST DESK - your flips land on every crawler's floor instantly"
		"client":
			_sub.text = "THE HOST RUNS THE BOARD TONIGHT - you are along for the ride"
		_:
			_sub.text = "SOLO DESK - your floor, your rules, no audience to impress"
	# who is down here
	var g = get_parent()
	var staged: bool = g != null and bool(g.get("_party_demo"))
	var crawlers: int = maxi(1, Net.peer_count()) if not staged else 3
	var teams_n: int = maxi(1, Teams.teams_in(Net.teams)) if not staged else 2
	_peers.text = "DOWN HERE: %d crawler%s · %d team%s · %s" % [
		crawlers, "" if crawlers == 1 else "s",
		teams_n, "" if teams_n == 1 else "s", Net.drop_label()]
	# rows
	for i in _rows.size():
		var row: Dictionary = _rows[i]
		var sel: bool = i == _sel
		var st: StyleBoxFlat = row["style"]
		var val: Label = row["val"]
		st.border_color = Color(0.35, 0.75, 0.72, 0.6 + 0.4 * absf(sin(_t * 5.0))) if sel else Color(0.13, 0.17, 0.19, 1.0)
		st.bg_color = Color(0.09, 0.11, 0.12, 1.0) if sel else Color(0.06, 0.07, 0.085, 1.0)
		match String(row["kind"]):
			"drop":
				val.text = Net.drop_label()
				val.add_theme_color_override("font_color", Color(0.7, 0.78, 0.82))
			"knob":
				var k := String(row["key"])
				var m := Rules.mult(k)
				val.text = "x%.2f" % m
				val.add_theme_color_override("font_color",
					Color(0.95, 0.82, 0.4) if not is_equal_approx(m, 1.0) else Color(0.5, 0.55, 0.6))
			"flag":
				var f := Rules.flag(String(row["key"]))
				val.text = "ON" if f else "OFF"
				val.add_theme_color_override("font_color",
					Color(0.45, 0.85, 0.55) if f else Color(0.85, 0.4, 0.4))
			"event":
				pass
		if not Rules.may_edit():
			row["panel"].modulate.a = 0.55
		else:
			row["panel"].modulate.a = 1.0
	# chips: applied = gold wash, cursor = bright border
	for i in _chips.size():
		var c: Dictionary = _chips[i]
		var applied: bool = String(c["name"]) == Rules.event
		var cs: StyleBoxFlat = c["panel"].get_theme_stylebox("panel")
		cs.bg_color = Color(0.16, 0.13, 0.05, 1.0) if applied else Color(0.07, 0.08, 0.1, 1.0)
		cs.border_color = Color(0.95, 0.8, 0.35, 1.0) if i == _ev_cursor else (Color(0.55, 0.45, 0.2, 1.0) if applied else Color(0.16, 0.2, 0.22, 1.0))
		(c["lbl"] as Label).add_theme_color_override("font_color",
			Color(0.95, 0.86, 0.5) if applied else Color(0.62, 0.68, 0.72))
	# footer
	var sum := Rules.summary()
	if _deny_t > 0.0:
		_summary.text = "THE HOST RUNS THE BOARD - hands off the knobs, crawler"
		_summary.add_theme_color_override("font_color", Color(0.9, 0.45, 0.4))
	elif sum != "":
		_summary.text = "BOARD: " + sum
		_summary.add_theme_color_override("font_color", Color(0.95, 0.82, 0.4))
	else:
		_summary.text = "BOARD: classic - the game as shipped"
		_summary.add_theme_color_override("font_color", Color(0.5, 0.6, 0.55))
	var sel_row: Dictionary = _rows[_sel]
	match String(sel_row["kind"]):
		"event":
			var cur := String(_chips[_ev_cursor]["name"])
			_blurb.text = "%s - %s   [A/D browse · ENTER applies]" % [
				_event_label(cur), String(Rules.EVENT_BLURBS[cur])]
		"knob":
			_blurb.text = "%s - [A/D nudges by %.2f · ENTER resets to x1.00]" % [String(sel_row["name"].text), STEP]
		"drop":
			_blurb.text = "How the floor is seated - [A/D cycles the drop mode] (campaign caps the crawl at four)"
		"flag":
			_blurb.text = "%s - [A/D or ENTER flips it]" % String(sel_row["name"].text)
	if _deny_t <= 0.0 and String(sel_row["kind"]) != "event":
		_blurb.text += "   [W/S select · B/ESC close]"