extends CanvasLayer
const UIAnim := preload("res://scripts/UIAnim.gd")
## Intake lobby: the choice before every descent.
##
## Three columns: the RACE WALL (nine real dolls, painted by SelectTile), a lit
## stage showing the crawler you are picking at four times life size, and the
## TRADE WALL. The old screen was eighteen text rows; this one is a poster wall
## with a body on it.
##
## Keys: W/S walk the roster, A/D swap walls, G form, ENTER descend. Mouse and
## touch click straight onto a card.

const SHOP_SCRIPT := preload("res://scripts/Shop.gd")
const BOUNTY_SCRIPT := preload("res://scripts/Bounty.gd")
const LOOK_SCRIPT := preload("res://scripts/LookScreen.gd")
const VAULT_SCRIPT := preload("res://scripts/VaultScreen.gd")
const VaultData := preload("res://scripts/Vault.gd")
const TILE_SCRIPT := preload("res://scripts/SelectTile.gd")
const STAGE_SCRIPT := preload("res://scripts/SelectStage.gd")
const Defs := preload("res://scripts/Defs.gd")
const Chrome := preload("res://scripts/Chrome.gd")

signal started(race_id: String, class_id: String, gender: String)

# --- board geometry (1280x720) ----------------------------------------------
const COLS := 3
const RACE_X := 36.0
const RACE_Y := 196.0
const RACE_W := 92.0
const RACE_H := 92.0
const RACE_PITCH_X := 102.0
const RACE_PITCH_Y := 102.0
const CLASS_X := 756.0
const CLASS_Y := 196.0
const CLASS_W := 156.0
const CLASS_H := 92.0
const CLASS_PITCH_X := 166.0

## Each race gets its own light, so the wall reads as nine doorways instead of
## nine copies of one panel.
const RACE_ACCENT := {
	"vampire": Color(0.86, 0.26, 0.32),
	"catfolk": Color(0.95, 0.72, 0.30),
	"automaton": Color(0.56, 0.72, 0.88),
	"fungal": Color(0.56, 0.86, 0.46),
	"goblin": Color(0.72, 0.86, 0.36),
	"human": Color(0.95, 0.83, 0.35),
	"incubus": Color(0.90, 0.36, 0.72),
	"undead": Color(0.60, 0.78, 0.72),
	"mimic": Color(0.82, 0.62, 0.34),
}

## A trade is drawn by the weapon it is built around.
const CLASS_ICON := {
	"wretch": ["blade", Color(0.66, 0.68, 0.72)],
	"warden": ["blade", Color(0.56, 0.76, 0.96)],
	"gunner": ["gun", Color(0.95, 0.62, 0.30)],
	"hexer": ["orb", Color(0.72, 0.55, 0.96)],
	"ravager": ["blade", Color(0.90, 0.42, 0.40)],
	"mimic": ["chevron", Color(0.86, 0.56, 0.76)],
	"peddler": ["coin", Color(0.95, 0.83, 0.35)],
	"chanter": ["spark", Color(0.50, 0.90, 0.80)],
	"hexblade": ["diamond", Color(0.72, 0.80, 0.96)],
}

var _races: Array = []
var _classes: Array = []
var _r := 0
var _c := 0
var _col := 0
var _gender := "male"
var _race_tiles: Array = []
var _class_tiles: Array = []
var _stage
var _name_lbl: Label
var _sub_lbl: Label
var _blurb_lbl: Label
var _form_btn: Button
var _look_btn: Button
var _shop: Node = null
var _vault
var _look_scr
var _bounty: Node = null
var _meta: Label
## A body that has gone down cannot be re-rolled in the lobby: the pick is shut
## behind the character and only a NEW BODY opens it again.
var _locked := false
var _notice: Label
var _notice_t := 0.0
var _new_btn: Button
## The crawl has a voice: a chat line that doubles as the solo player's only
## company, so the lobby is never a silent waiting room.
var _chat_box: Panel
var _chat_log: Label
var _chat_edit: LineEdit
var _chat_lines: Array[String] = []
var _chat_open := false
var _new_armed := 0.0
var _drop_btn: Button
var _team_btn: Button
var _fill_btn: Button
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
	_locked = GameState.identity_locked()
	if _locked:
		_adopt_identity()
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
	title.position = Vector2(36, 18)
	title.size = Vector2(420, 64)
	title.text = "LOOTFALL"
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color(0.95, 0.83, 0.35))
	root.add_child(title)
	Chrome.rule(root, Vector2(38, 82), 336.0, Color(0.95, 0.83, 0.35, 0.5), 3.0)
	Chrome.glyph(root, "blade", Vector2(360, 50), Color(0.95, 0.83, 0.35, 0.85), 1.5)

	var sub := Label.new()
	sub.position = Vector2(40, 88)
	sub.size = Vector2(660, 24)
	sub.text = "INTAKE  --  nobody comes back the same shape they went down as"
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color(0.55, 0.55, 0.62))
	root.add_child(sub)

	_meta = Label.new()
	_meta.position = Vector2(40, 114)
	_meta.size = Vector2(620, 24)
	_meta.add_theme_font_size_override("font_size", 16)
	_meta.add_theme_color_override("font_color", Color(0.95, 0.72, 0.42))
	root.add_child(_meta)

	_notice = Label.new()
	_notice.position = Vector2(40, 138)
	_notice.size = Vector2(680, 22)
	_notice.add_theme_font_size_override("font_size", 15)
	_notice.add_theme_color_override("font_color", Color(0.95, 0.55, 0.42))
	_notice.text = ""
	root.add_child(_notice)

	_header(root, "RACE", RACE_X, "blade")
	_header(root, "TRADE", CLASS_X, "diamond")

	for i in _races.size():
		_race_tiles.append(_race_tile(root, i))
	for i in _classes.size():
		_class_tiles.append(_class_tile(root, i))

	_stage = STAGE_SCRIPT.new()
	_stage.position = Vector2(344, 196)
	_stage.size = Vector2(396, 300)
	root.add_child(_stage)

	## cosmetic body axis: G or this button flips male/female; never a stat
	_form_btn = Button.new()
	_form_btn.position = Vector2(344, 504)
	_form_btn.size = Vector2(190, 30)
	_form_btn.focus_mode = Control.FOCUS_NONE
	_form_btn.add_theme_font_size_override("font_size", 14)
	Chrome.btn(_form_btn, Color(0.09, 0.06, 0.08), Color(0.55, 0.3, 0.45))
	_form_btn.pressed.connect(_cycle_gender)
	root.add_child(_form_btn)

	## the doll on the stage is wearing your look, so the look sheet is one click away
	_look_btn = Button.new()
	_look_btn.position = Vector2(550, 504)
	_look_btn.size = Vector2(190, 30)
	_look_btn.text = "LOOK [C]"
	_look_btn.focus_mode = Control.FOCUS_NONE
	_look_btn.add_theme_font_size_override("font_size", 14)
	Chrome.btn(_look_btn, Color(0.06, 0.07, 0.09), Color(0.3, 0.4, 0.45))
	_look_btn.pressed.connect(_open_look)
	root.add_child(_look_btn)

	_name_lbl = Label.new()
	_name_lbl.position = Vector2(344, 534)
	_name_lbl.size = Vector2(396, 40)
	_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_lbl.add_theme_font_size_override("font_size", 28)
	_name_lbl.add_theme_color_override("font_color", Color(0.95, 0.86, 0.55))
	root.add_child(_name_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.position = Vector2(344, 574)
	_sub_lbl.size = Vector2(396, 22)
	_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_lbl.add_theme_font_size_override("font_size", 16)
	_sub_lbl.add_theme_color_override("font_color", Color(0.62, 0.72, 0.74))
	root.add_child(_sub_lbl)

	_blurb_lbl = Label.new()
	_blurb_lbl.position = Vector2(344, 598)
	_blurb_lbl.size = Vector2(396, 62)
	_blurb_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_blurb_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_blurb_lbl.add_theme_font_size_override("font_size", 13)
	_blurb_lbl.add_theme_color_override("font_color", Color(0.58, 0.58, 0.66))
	root.add_child(_blurb_lbl)

	_coop_strip(root)

	## one click from the front door to the dungeon: a stranger never has to
	## read a single card before something is happening
	var quick := Button.new()
	quick.text = "START A RUN"
	quick.position = Vector2(944, 70)
	quick.size = Vector2(296, 50)
	quick.add_theme_font_size_override("font_size", 22)
	quick.focus_mode = Control.FOCUS_NONE
	Chrome.btn(quick, Color(0.13, 0.1, 0.04), Color(0.85, 0.68, 0.25))
	quick.pressed.connect(_quick_start)
	root.add_child(quick)

	var qhint := Label.new()
	qhint.position = Vector2(946, 124)
	qhint.size = Vector2(296, 20)
	qhint.text = ("your crawler, straight back in" if GameState.identity_locked() else "human wretch, no reading required")
	qhint.add_theme_font_size_override("font_size", 13)
	qhint.add_theme_color_override("font_color", Color(0.45, 0.45, 0.52))
	root.add_child(qhint)

	var go := Button.new()
	go.text = "GO IN"
	go.position = Vector2(756, 550)
	go.size = Vector2(488, 60)
	go.add_theme_font_size_override("font_size", 24)
	go.focus_mode = Control.FOCUS_NONE
	Chrome.btn(go, Color(0.05, 0.1, 0.08), Color(0.35, 0.75, 0.5))
	go.pressed.connect(_start)
	root.add_child(go)

	## The pick shuts behind the first descent, so the door to a different body has to
	## exist in the open where a player can see it - never buried behind a reset.
	_new_btn = Button.new()
	_new_btn.position = Vector2(756, 668)
	_new_btn.size = Vector2(488, 30)
	_new_btn.focus_mode = Control.FOCUS_NONE
	_new_btn.add_theme_font_size_override("font_size", 13)
	Chrome.btn(_new_btn, Color(0.1, 0.05, 0.05), Color(0.62, 0.34, 0.3))
	_new_btn.pressed.connect(_new_character)
	_new_btn.visible = false
	root.add_child(_new_btn)

	_chat_box = Panel.new()
	_chat_box.position = Vector2(36, 474)
	_chat_box.size = Vector2(1208, 210)
	_chat_box.add_theme_stylebox_override("panel", Chrome.panel(Color(0.028, 0.032, 0.042, 1.0), Color(0.24, 0.33, 0.33)))
	_chat_box.z_index = 30
	_chat_box.visible = false
	root.add_child(_chat_box)

	var chat_title := Label.new()
	chat_title.text = "THE CRAWL  //  say   [ESC] to close"
	chat_title.position = Vector2(16, 8)
	chat_title.size = Vector2(1176, 20)
	chat_title.add_theme_font_size_override("font_size", 12)
	chat_title.add_theme_color_override("font_color", Color(0.35, 0.46, 0.46))
	_chat_box.add_child(chat_title)

	_chat_log = Label.new()
	_chat_log.position = Vector2(16, 34)
	_chat_log.size = Vector2(1176, 124)
	_chat_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chat_log.clip_text = true
	_chat_log.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_chat_log.add_theme_font_size_override("font_size", 14)
	_chat_log.add_theme_color_override("font_color", Color(0.72, 0.77, 0.76))
	_chat_box.add_child(_chat_log)

	_chat_edit = LineEdit.new()
	_chat_edit.position = Vector2(16, 164)
	_chat_edit.size = Vector2(1176, 34)
	_chat_edit.placeholder_text = "type, then ENTER   -   nothing you say moves an item or a coin"
	_chat_edit.max_length = 120
	_chat_edit.add_theme_font_size_override("font_size", 14)
	Chrome.line(_chat_edit)
	_chat_box.add_child(_chat_edit)
	_chat_edit.text_submitted.connect(_on_chat_submitted)

	if not Net.chat_in.is_connected(_on_chat_in):
		Net.chat_in.connect(_on_chat_in)
	if OS.get_cmdline_user_args().has("--chat"):
		_demo_chat()

	var hint := Label.new()
	hint.position = Vector2(756, 624)
	hint.size = Vector2(488, 46)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.text = "W/S walk   A/D walls   G form   ENTER descend   H host   T say   B shop   Q bounties   V vault   C look   N new body"
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.45, 0.45, 0.52))
	root.add_child(hint)

	_refresh()
	UIAnim.open(self)

func _header(root: Control, text: String, x: float, kind: String = "") -> void:
	var h := Label.new()
	h.position = Vector2(x + (30.0 if kind != "" else 0.0), 156)
	h.size = Vector2(488, 28)
	h.text = text
	h.add_theme_font_size_override("font_size", 20)
	h.add_theme_color_override("font_color", Color(0.72, 0.68, 0.55))
	root.add_child(h)
	if kind != "":
		Chrome.glyph(root, kind, Vector2(x + 12, 172), Color(0.72, 0.68, 0.55), 1.0)
	Chrome.rule(root, Vector2(x, 188), 488.0 if x > 700.0 else 292.0)

func _tile_pos(i: int, x0: float, y0: float, pitch_x: float) -> Vector2:
	return Vector2(x0 + float(i % COLS) * pitch_x, y0 + float(i / COLS) * RACE_PITCH_Y)

func _race_tile(root: Control, i: int) -> Node:
	var t = TILE_SCRIPT.new()
	t.kind = "race"
	t.id = String(_races[i])
	t.size = Vector2(RACE_W, RACE_H)
	t.position = _tile_pos(i, RACE_X, RACE_Y, RACE_PITCH_X)
	t.picked.connect(_on_race_picked)
	t.hovered.connect(_on_race_hovered)
	root.add_child(t)
	return t

func _class_tile(root: Control, i: int) -> Node:
	var t = TILE_SCRIPT.new()
	t.kind = "class"
	t.id = String(_classes[i])
	t.size = Vector2(CLASS_W, CLASS_H)
	t.position = _tile_pos(i, CLASS_X, CLASS_Y, CLASS_PITCH_X)
	t.picked.connect(_on_class_picked)
	t.hovered.connect(_on_class_hovered)
	root.add_child(t)
	return t

func _on_race_picked(id: String) -> void:
	var i: int = _races.find(id)
	if i < 0:
		return
	if _locked and i != _r:
		_refuse()
		return
	Sfx.play("nav", -10.0)
	_r = i
	_col = 0
	_refresh()

func _on_class_picked(id: String) -> void:
	var i: int = _classes.find(id)
	if i < 0:
		return
	if _locked and i != _c:
		_refuse()
		return
	Sfx.play("nav", -10.0)
	_c = i
	_col = 1
	_refresh()

func _on_race_hovered(id: String) -> void:
	var i: int = _races.find(id)
	if i < 0 or i == _r:
		return
	if _locked:
		return                    # no preview of a body the menu will not hand over
	_r = i
	_col = 0
	_refresh()

func _on_class_hovered(id: String) -> void:
	var i: int = _classes.find(id)
	if i < 0 or i == _c:
		return
	if _locked:
		return
	_c = i
	_col = 1
	_refresh()

func _refresh() -> void:
	_refresh_meta()
	_refresh_new_btn()
	var look: Dictionary = GameState.look
	for i in _race_tiles.size():
		var t = _race_tiles[i]
		var rid := String(_races[i])
		t.title = Defs.display_name(rid, _gender)
		t.accent = RACE_ACCENT.get(rid, Color(0.95, 0.83, 0.35))
		t.gender = _gender
		t.look = look
		t.sel = i == _r
		t.locked = _locked and i != _r
		t.queue_redraw()
	for i in _class_tiles.size():
		var t = _class_tiles[i]
		var cid := String(_classes[i])
		var icon: Array = CLASS_ICON.get(cid, ["blade", Color(0.66, 0.68, 0.72)])
		t.title = String(Defs.hero_class(cid)["name"])
		t.tag = String(Defs.hero_class(cid)["tag"])
		t.glyph_kind = String(icon[0])
		t.accent = icon[1]
		t.sel = i == _c
		t.locked = _locked and i != _c
		t.queue_redraw()

	var rid := String(_races[_r])
	var cid := String(_classes[_c])
	var r: Dictionary = Defs.race(rid)
	var c: Dictionary = Defs.hero_class(cid)
	var hp: int = int(int(r["hp"]) + int(c["hp"]))
	if is_instance_valid(_stage):
		_stage.race = rid
		_stage.gender = _gender
		_stage.look = look
		_stage.accent = RACE_ACCENT.get(rid, Color(0.95, 0.83, 0.35))
	if is_instance_valid(_name_lbl):
		_name_lbl.text = "%s %s" % [Defs.display_name(rid, _gender), String(c["name"])]
	if is_instance_valid(_sub_lbl):
		_sub_lbl.text = "%d HP   SPD %d%%   %s" % [
			hp, roundi(float(r["speed"]) * float(c["speed"]) * 100.0),
			String(c["weapon"]).to_upper()]
	if is_instance_valid(_blurb_lbl):
		_blurb_lbl.text = "%s\n%s" % [String(r["blurb"]), String(c["blurb"])]
	if is_instance_valid(_form_btn):
		_form_btn.text = "FORM: " + String(_gender).to_upper() + "  [G]"

## Adopt the body already in the save. The menu still shows every race - it just
## will not hand over one that is not yours.
func _adopt_identity() -> void:
	var ri: int = _races.find(GameState.char_race)
	var ci: int = _classes.find(GameState.char_cls)
	if ri >= 0:
		_r = ri
	if ci >= 0:
		_c = ci
	if Defs.GENDERS.has(GameState.char_gender):
		_gender = String(GameState.char_gender)

## The pick is shut: say so, once, on the notice line rather than in a popup.
func _refuse() -> void:
	Sfx.play("nav", -4.0)
	_say("%s already went down. THAT body is yours - press N for a new character (the vault and the levels stay banked)." % _body_name())
	_refresh()

func _body_name() -> String:
	var rid := String(_races[_r])
	var cid := String(_classes[_c])
	return "%s %s" % [Defs.display_name(rid, _gender), String(Defs.hero_class(cid)["name"])]

func _say(text: String) -> void:
	if not is_instance_valid(_notice):
		return
	_notice.text = text
	_notice_t = 6.0

## A new character reopens the pick. It costs the body, never the bank: vault rank,
## level, contracts, look and gear all stay because they were always account-side.
func _new_character() -> void:
	if not _locked:
		return
	if _new_armed <= 0.0:
		_new_armed = 5.0
		_refresh_new_btn()
		_say("A new character starts at the bottom of the floor you have never seen. Press N again within 5s to give up this body. Banked gold, vault, level and contracts stay.")
		return
	_new_armed = 0.0
	Sfx.play("descend", -6.0)
	GameState.clear_identity()
	_locked = false
	_refresh()
	_say("The pick is open. This crawler starts where every crawler starts - and keeps everything you banked.")

## Lobby chat. There is no party yet in solo, and the log says so plainly rather
## than pretending a message went somewhere.
func _open_chat() -> void:
	if _chat_open:
		return
	if is_instance_valid(_shop) or is_instance_valid(_vault) or is_instance_valid(_bounty) or is_instance_valid(_look_scr):
		return
	_chat_open = true
	Sfx.play("open", -10.0)
	_chat_box.visible = true
	_chat_edit.text = ""
	_render_chat()
	_chat_edit.grab_focus()

func _close_chat() -> void:
	_chat_open = false
	Sfx.play("close", -12.0)
	if is_instance_valid(_chat_box):
		_chat_box.visible = false
	if is_instance_valid(_chat_edit):
		_chat_edit.release_focus()
		_chat_edit.text = ""

func _on_chat_submitted(t: String) -> void:
	var line: String = t.strip_edges()
	_chat_edit.text = ""
	if line == "":
		_close_chat()
		return
	_chat_push("you: " + line)
	if not Net.say(line):
		_chat_push("   (no party in earshot - a solo crawl keeps its own counsel)")
	_chat_edit.grab_focus()

func _on_chat_in(pid: int, t: String) -> void:
	_chat_push(Net.name_of(pid) + ": " + t)
	Sfx.play("nav", -16.0)
	if not _chat_open and is_instance_valid(_notice):
		_say(Net.name_of(pid) + ": " + t)

func _chat_push(line: String) -> void:
	_chat_lines.append(line)
	while _chat_lines.size() > 6:
		_chat_lines.pop_front()
	_render_chat()

func _render_chat() -> void:
	if not is_instance_valid(_chat_log):
		return
	if _chat_lines.is_empty():
		_chat_log.text = "quiet. nobody has said a word since the last bell."
		return
	var out := ""
	for i in range(_chat_lines.size()):
		if i > 0:
			out += "\n"
		out += _chat_lines[i]
	_chat_log.text = out

## QA: `--chat` paints the log with a plausible night and leaves it open for a shot.
## Demo words only - nothing here ever reaches a peer.
func _demo_chat() -> void:
	_chat_push("host: bell rings in 90. no re-roll, no bail - we go down together.")
	_chat_push("crawler 2: anyone got a spare draught? mine broke on the fourth bell")
	_chat_push("host: stall's open. buy before you drop, it never follows you down")
	_chat_push("you: taking the left passage this time. the right one ate me")
	_open_chat()

func _refresh_new_btn() -> void:
	if not is_instance_valid(_new_btn):
		return
	_new_btn.visible = _locked
	_new_btn.text = "NEW BODY  [N]" if _new_armed <= 0.0 else "SURE?  [N]"

func _cycle_gender() -> void:
	if _locked:
		_refuse()
		return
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

func _unhandled_input(event: InputEvent) -> void:
	var k := Pad.k_of(event)
	if k == 0:
		return
	if _chat_open:
		# The line edit swallows letters; only the way out is left to the lobby.
		if k == KEY_ESCAPE or k == KEY_T:
			_close_chat()
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_bounty) or is_instance_valid(_vault):
		return
	if k == KEY_W or k == KEY_UP:
		if _locked:
			_refuse()
		elif _col == 0:
			_r = (_r - 1 + _races.size()) % _races.size()
			Sfx.play("nav", -12.0)
			_refresh()
		else:
			_c = (_c - 1 + _classes.size()) % _classes.size()
			Sfx.play("nav", -12.0)
			_refresh()
	elif k == KEY_S or k == KEY_DOWN:
		if _locked:
			_refuse()
		elif _col == 0:
			_r = (_r + 1) % _races.size()
			Sfx.play("nav", -12.0)
			_refresh()
		else:
			_c = (_c + 1) % _classes.size()
			Sfx.play("nav", -12.0)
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
	elif k == KEY_N:
		_new_character()
	elif k == KEY_T or k == KEY_SLASH:
		_open_chat()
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
	Sfx.play("open", -8.0)
	## A lobby draught is not gear: the shop banks it into the stash itself (spent on
	## the next dive, loaded then cleared in Game). Here we only settle the gold.
	_shop.bought_consumable.connect(func(_id: String, _cost: int) -> void:
		GameState.credits = _shop.purse
		GameState.save_game()
		_refresh())
	## The buy-back counter banks itself (it writes the stash/owned directly, the same
	## way a lobby buy does). Here we only settle the credits the sale raised.
	_shop.sold.connect(func(_id: String, _pay: int, _kind: String) -> void:
		GameState.credits = _shop.purse
		GameState.save_game()
		_refresh())
	_shop.bought.connect(func(id: String, _cost: int) -> void:
		GameState.grant_and_equip(id)            # permanent: this is banked gear
		GameState.credits = _shop.purse
		GameState.save_game()
		_shop.sync(GameState.owned, GameState.equipped)
		_refresh())
	_shop.closed.connect(func() -> void:
		GameState.credits = _shop.purse
		GameState.save_game()
		Sfx.play("back", -10.0)
		_shop = null
		_refresh())

## The Vault: banked credits turn into permanent stats that follow you down.
func _open_vault() -> void:
	if is_instance_valid(_vault):
		return
	_vault = VAULT_SCRIPT.new()
	_vault.name = "VaultScreen"
	add_child(_vault)
	Sfx.play("open", -8.0)
	_vault.closed.connect(func() -> void:
		Sfx.play("back", -10.0)
		_vault = null
		_refresh())

## Cosmetic sheet: body, cloak, accent, blade glow. Always free.
func _open_look() -> void:
	if is_instance_valid(_look_scr):
		return
	_look_scr = LOOK_SCRIPT.new()
	_look_scr.name = "LookScreen"
	add_child(_look_scr)
	Sfx.play("open", -8.0)
	_look_scr.closed.connect(func() -> void:
		Sfx.play("back", -10.0)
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
	Sfx.play("open", -8.0)
	_bounty.closed.connect(func() -> void:
		Sfx.play("back", -10.0)
		_bounty = null
		_refresh())

## Co-op at the door: host or join without ever touching a command line.
func _coop_strip(root: Control) -> void:
	_host_btn = Button.new()
	_host_btn.position = Vector2(700, 30)
	_host_btn.size = Vector2(160, 30)
	_host_btn.text = "HOST A PARTY"
	_host_btn.focus_mode = Control.FOCUS_NONE
	Chrome.btn(_host_btn, Color(0.05, 0.09, 0.1), Color(0.3, 0.55, 0.58))
	_host_btn.add_theme_font_size_override("font_size", 15)
	_host_btn.pressed.connect(_toggle_host)
	root.add_child(_host_btn)

	_ip_edit = LineEdit.new()
	_ip_edit.position = Vector2(866, 30)
	_ip_edit.size = Vector2(176, 30)
	_ip_edit.placeholder_text = "host ip"
	_ip_edit.add_theme_font_size_override("font_size", 15)
	Chrome.line(_ip_edit)
	root.add_child(_ip_edit)

	_join_btn = Button.new()
	_join_btn.position = Vector2(1048, 30)
	_join_btn.size = Vector2(88, 30)
	_join_btn.text = "JOIN"
	_join_btn.focus_mode = Control.FOCUS_NONE
	Chrome.btn(_join_btn, Color(0.05, 0.09, 0.1), Color(0.3, 0.55, 0.58))
	_join_btn.add_theme_font_size_override("font_size", 15)
	_join_btn.pressed.connect(_toggle_join)
	root.add_child(_join_btn)

	_drop_btn = Button.new()
	_drop_btn.position = Vector2(756, 504)
	_drop_btn.size = Vector2(160, 38)
	_drop_btn.tooltip_text = "how the host seats a floor"
	_team_btn = Button.new()
	_team_btn.position = Vector2(920, 504)
	_team_btn.size = Vector2(160, 38)
	_team_btn.focus_mode = Control.FOCUS_NONE
	_team_btn.add_theme_font_size_override("font_size", 16)
	Chrome.btn(_team_btn, Color(0.1, 0.09, 0.05), Color(0.6, 0.5, 0.25))
	_team_btn.tooltip_text = "1 = you alone. Raise it to fill a team - AI crewmates hold the open seats until friends join."
	_team_btn.pressed.connect(_cycle_team)
	root.add_child(_team_btn)
	_fill_btn = Button.new()
	_fill_btn.position = Vector2(1084, 504)
	_fill_btn.size = Vector2(160, 38)
	_fill_btn.focus_mode = Control.FOCUS_NONE
	_fill_btn.add_theme_font_size_override("font_size", 16)
	Chrome.btn(_fill_btn, Color(0.1, 0.09, 0.05), Color(0.6, 0.5, 0.25))
	_fill_btn.tooltip_text = "The host pads empty seats with NPC rivals so a short floor still reads as a full 64-crawl. Off by default."
	_fill_btn.pressed.connect(_cycle_fill)
	root.add_child(_fill_btn)

	_drop_btn.focus_mode = Control.FOCUS_NONE
	_drop_btn.add_theme_font_size_override("font_size", 16)
	Chrome.btn(_drop_btn, Color(0.1, 0.09, 0.05), Color(0.6, 0.5, 0.25))
	_drop_btn.pressed.connect(_cycle_drop)
	root.add_child(_drop_btn)

	_coop = Label.new()
	_coop.position = Vector2(36, 502)
	_coop.size = Vector2(292, 92)
	_coop.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_coop.add_theme_font_size_override("font_size", 11)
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

## TEAM: how many crawlers drop together - 1 by default (Chase, 2026-12-25: "team
## size should be 1 unless they want to fill team"). Hosting, it is the fireteam size
## (1..4) every crawler is seated by; not hosting, it is how many AI crewmates drop
## beside you (0..3). Nobody fills your team unless you ask.
func _cycle_team() -> void:
	Sfx.play("nav", -8.0)
	var g = get_parent()
	if bool(g._net_host) or Net.mode == "host":
		Net.set_fire_team(Net.fire_team % Net.FIRE_TEAM + Net.FIRE_TEAM_MIN)
	else:
		GameState.set_crew_size((GameState.crew_size + 1) % (GameState.CREW_MAX + 1))
	_refresh_coop()


func _cycle_fill() -> void:
	Sfx.play("nav", -8.0)
	Net.set_npc_fill(not Net.npc_fill)
	_refresh_coop()


func _team_text() -> String:
	var g = get_parent()
	if bool(g._net_host) or Net.mode == "host":
		var n: int = clampi(Net.fire_team, Net.FIRE_TEAM_MIN, Net.FIRE_TEAM)
		return "TEAM: %d%s" % [n, "  FULL" if n >= Net.FIRE_TEAM else ""]
	return "TEAM: %d%s" % [GameState.crew_size + 1, "" if GameState.crew_size == 0 else "  +CREW"]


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
		_team_btn.text = _team_text()
		_fill_btn.text = "NPC FILL:  " + ("ON" if Net.npc_fill else "OFF")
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
	_close_chat()
	started.emit(_races[_r], _classes[_c], _gender)
	queue_free()

## Default body: human warden. Skips the whole menu for a first-time player - and
## for a returning one it drops the body they already own, never a fresh default.
func _quick_start() -> void:
	if _locked:
		_adopt_identity()
		_start()
		return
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
	_queue_lbl.add_theme_font_size_override("font_size", 14)
	_queue_lbl.add_theme_color_override("font_color", Color(0.62, 0.95, 0.9))
	_queue_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# under the race wall, clear of the stage copy and the GO IN button
	_queue_lbl.position = Vector2(36, 600)
	_queue_lbl.size = Vector2(292, 60)
	add_child(_queue_lbl)
	_queue_tick(0.0)

func _process(delta: float) -> void:
	if _notice_t > 0.0:
		_notice_t = maxf(0.0, _notice_t - delta)
		if _notice_t == 0.0 and is_instance_valid(_notice):
			_notice.text = ""
	if _new_armed > 0.0:
		_new_armed = maxf(0.0, _new_armed - delta)
		if _new_armed == 0.0:
			_refresh_new_btn()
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
	_queue_lbl.text = "CRAWL DROPS IN %d:%02d\n%s  -  ENTER drops now" % [t / 60, t % 60, who]
