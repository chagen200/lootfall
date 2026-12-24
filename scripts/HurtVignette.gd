extends Control
## A soft red breath at the screen edge the moment something lands on you.
##
## Numbers popping over the hero tell you the maths after the fact; the edge of the
## screen going red tells you that you are in trouble without reading a single glyph,
## which is the whole point of a hurt flash. It is a vignette rather than a full-screen
## wash on purpose - a flat red rectangle reads as a debug overlay, an edge that bleeds
## inward reads as blood in the corner of the eye.
##
## Parented to the HUD's CanvasLayer and pushed to the bottom of its child list, so it
## sits over the world but under every panel and label. A HUD that goes red with the
## screen is unreadable exactly when the player needs to read it.

const ROUGE := Color(0.78, 0.06, 0.07)

var _tex: GradientTexture2D = null
var _a := 0.0
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := Gradient.new()
	g.set_color(0, Color(ROUGE.r, ROUGE.g, ROUGE.b, 0.0))
	g.set_color(1, Color(ROUGE.r, ROUGE.g, ROUGE.b, 1.0))
	# keep the middle of the screen clean; the red only lives in the outer fifth
	g.add_point(0.74, Color(ROUGE.r, ROUGE.g, ROUGE.b, 0.0))
	g.add_point(0.86, Color(ROUGE.r, ROUGE.g, ROUGE.b, 0.14))
	g.add_point(0.95, Color(ROUGE.r, ROUGE.g, ROUGE.b, 0.55))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 0.5)
	gt.width = 128
	gt.height = 128
	_tex = gt
	_fit()
	get_viewport().size_changed.connect(_fit)


func _fit() -> void:
	position = Vector2.ZERO
	size = get_viewport().get_visible_rect().size


## Wire this to Player.hurt. A big hit can push it harder than a chip.
func pulse(amount: float = 1.0) -> void:
	_a = minf(0.55, _a + 0.36 * clampf(amount, 0.2, 2.0))


## QA: freeze the flash at a given strength so a headless screenshot can catch it.
func hold(amount: float) -> void:
	_a = clampf(amount, 0.0, 1.0)
	set_process(false)
	queue_redraw()


func clear() -> void:
	_a = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if _a <= 0.0:
		return
	_a = maxf(0.0, _a - delta * 2.1)
	queue_redraw()


func _draw() -> void:
	if _tex == null or _a <= 0.001:
		return
	# a fast shallow flicker so a multi-hit clump throbs instead of holding one tone
	var a := _a * (0.86 + 0.14 * sin(_t * 26.0))
	draw_texture_rect(_tex, Rect2(Vector2.ZERO, size), false, Color(1, 1, 1, a))
