extends CanvasLayer
## A floor build costs one beat of shader/texture upload on first draw. AAA
## games never let the player watch that: the screen is black from the descent,
## the floor's name holds there for a beat, and the world is already drawn by the
## time the lid comes up. This is that cover.

const HOLD := 0.42          # black with the name on it
const IN_FADE := 0.14       # name fades up inside the black
const OUT_FADE := 0.46      # black lifts off the finished floor

var _rect: ColorRect
var _title: Label
var _sub: Label
var _rule: ColorRect
var _t := 0.0
var _wait_frames := 2
var _armed := false

func _ready() -> void:
	layer = 2
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)

	_title = _label(66)
	_sub = _label(18)
	_rule = ColorRect.new()
	_rule.color = Color(0.80, 0.66, 0.34, 1.0)
	_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rule)
	_rect.visible = false
	_title.visible = false
	_sub.visible = false
	_rule.visible = false
	_fit()
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_fit):
		get_viewport().size_changed.connect(_fit)

## A Control under a CanvasLayer has no parent rect to anchor against: its size stays
## zero and centred text collapses to the top-left corner. Size every piece by hand.
func _fit() -> void:
	if _rect == null:
		return
	var vs := get_viewport().get_visible_rect().size
	_rect.position = Vector2.ZERO
	_rect.size = vs
	for l in [_title, _sub]:
		l.position = Vector2.ZERO
		l.size = vs

func _label(size: int) -> Label:
	var l := Label.new()
	var s := LabelSettings.new()
	s.font_size = size
	s.font_color = Color(0.94, 0.90, 0.80, 1.0)
	s.shadow_size = 0
	l.label_settings = s
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

func _layout() -> void:
	if _title == null:
		return
	_title.offset_top = -60.0
	_title.offset_bottom = 10.0
	_sub.offset_top = 34.0
	_sub.offset_bottom = 70.0

## Plain black-out, no copy: deaths and rebuilds that are not a descent.
func cover(strength: float = 1.0) -> void:
	if _rect == null:
		return
	_armed = false
	_t = 0.0
	_wait_frames = 2
	_rect.color.a = clampf(strength, 0.0, 1.0)
	_rect.visible = _rect.color.a > 0.001
	_title.visible = false
	_sub.visible = false
	_rule.visible = false

## The descent card: FLOOR 4 / THE SUNKEN WARD, held on black, then lifted.
func descend_card(floor_no: int, place: String, note := "") -> void:
	if _rect == null:
		return
	_armed = true
	_t = 0.0
	_wait_frames = 2
	_rect.color.a = 1.0
	_rect.visible = true
	_title.text = "FLOOR %d" % floor_no
	_sub.text = place.to_upper() if note == "" else "%s  -  %s" % [place.to_upper(), note.to_upper()]
	_title.visible = true
	_sub.visible = true
	_rule.visible = true
	_title.modulate.a = 0.0
	_sub.modulate.a = 0.0
	_rule.modulate.a = 0.0
	_fit()
	_layout()

## QA only: hold the card at full strength so a headless shot can read it.
func freeze_card(floor_no: int, place: String, note := "") -> void:
	descend_card(floor_no, place, note)
	set_process(false)
	_rect.color.a = 1.0
	_title.modulate.a = 1.0
	_sub.modulate.a = 1.0
	_rule.modulate.a = 1.0
	var vs := get_viewport().get_visible_rect().size
	_rule.size = Vector2(240.0, 2.0)
	_rule.position = Vector2(vs.x * 0.5 - 120.0, vs.y * 0.5 + 22.0)

func _process(delta: float) -> void:
	if _rect == null or not _rect.visible:
		return
	if _wait_frames > 0:
		_wait_frames -= 1
		return
	_t += delta
	if not _armed:
		_rect.color.a = clampf(1.0 - maxf(0.0, _t - 0.10) / 0.42, 0.0, 1.0)
		if _rect.color.a <= 0.001:
			_rect.visible = false
		return
	var vs := get_viewport().get_visible_rect().size
	## name up inside the black
	var kin: float = clampf(_t / IN_FADE, 0.0, 1.0)
	_title.modulate.a = kin
	_sub.modulate.a = kin
	_rule.modulate.a = kin
	_rule.size = Vector2(240.0 * kin, 2.0)
	_rule.position = Vector2(vs.x * 0.5 - _rule.size.x * 0.5, vs.y * 0.5 + 22.0)
	if _t <= IN_FADE + HOLD:
		return
	## lift the lid; the name rides up and clears a touch sooner than the world
	var k: float = clampf((_t - IN_FADE - HOLD) / OUT_FADE, 0.0, 1.0)
	_rect.color.a = 1.0 - k
	_title.modulate.a = 1.0 - minf(1.0, k * 1.9)
	_sub.modulate.a = 1.0 - minf(1.0, k * 2.4)
	_rule.modulate.a = 1.0 - minf(1.0, k * 2.4)
	_title.offset_top = -60.0 - 26.0 * k
	_title.offset_bottom = 10.0 - 26.0 * k
	if k >= 1.0:
		_rect.visible = false
		_title.visible = false
		_sub.visible = false
		_rule.visible = false
