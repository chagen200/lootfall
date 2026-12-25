extends RefCounted
## UIAnim - one reusable open/pulse motion for every screen in the game.
##
## Screens are CanvasLayers built on demand (`new()` -> `add_child`), so their
## `_ready()` IS the open moment: call `UIAnim.open(self)` as the last line of
## `_ready()` and the whole layer slides up a few pixels while its Controls fade
## in. Nothing about layout, focus or hit-testing is owned by this helper - it
## only tweens `offset`, `modulate:a` and (for pulse) `scale`, and every tween
## settles on the exact value the screen already had.
##
## Opt out (screenshot passes that need a settled frame on the very first tick)
## by setting the env var LF_NO_UIANIM=1.

const SLIDE := 16.0
const TIME := 0.16
const PULSE_TIME := 0.14

static func _disabled() -> bool:
	return OS.has_environment("LF_NO_UIANIM")

## Slide + fade a freshly built CanvasLayer (or a single Control) into place.
static func open(target: Node, dur: float = TIME, slide: float = SLIDE) -> void:
	if target == null or not is_instance_valid(target) or _disabled():
		return
	if not target.is_inside_tree():
		return
	if target is CanvasLayer:
		var cl := target as CanvasLayer
		cl.offset = Vector2(0.0, slide)
		var t := cl.create_tween()
		t.set_parallel(true)
		t.tween_property(cl, "offset", Vector2.ZERO, dur) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		# Fade only direct Control children (root panels / backdrops); their own
		# children inherit the alpha, so one property per layer is enough.
		for ch in cl.get_children():
			if ch is Control:
				var c := ch as Control
				c.modulate.a = 0.0
				t.tween_property(c, "modulate:a", 1.0, dur) \
					.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		return
	if target is Control:
		var c2 := target as Control
		var base := c2.position
		c2.modulate.a = 0.0
		c2.position = base + Vector2(0.0, slide)
		var t2 := c2.create_tween()
		t2.set_parallel(true)
		t2.tween_property(c2, "modulate:a", 1.0, dur) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		t2.tween_property(c2, "position", base, dur) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

## Quick confirm bump for a Control (selection moved, purchase made, row picked).
## Leaves scale at its original value; safe on Controls inside Containers
## because only `scale` (not layout) is touched.
static func pulse(node: Node, amount: float = 0.06) -> void:
	if node == null or not is_instance_valid(node) or _disabled():
		return
	if not (node is Control) or not node.is_inside_tree():
		return
	var c := node as Control
	var base := c.scale
	var peak := Vector2(base.x * (1.0 + amount), base.y * (1.0 + amount))
	var t := c.create_tween()
	t.tween_property(c, "scale", peak, PULSE_TIME * 0.4) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(c, "scale", base, PULSE_TIME * 0.6) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

## Fade a Control child in place (for rows/labels that appear after the screen
## is already open, e.g. a freshly bought row or a new toast line).
static func fade_in(node: Node, dur: float = TIME) -> void:
	if node == null or not is_instance_valid(node) or _disabled():
		return
	if not (node is Control) or not node.is_inside_tree():
		return
	var c := node as Control
	c.modulate.a = 0.0
	var t := c.create_tween()
	t.tween_property(c, "modulate:a", 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

## Slide a screen out (down + fade) and hide it when done. Optional callback
## runs after the tween. Only for CanvasLayers that stay alive between opens
## (RunSummary, VaultScreen); freed screens don't need it.
static func close_out(target: Node, dur: float = TIME, slide: float = SLIDE, cb: Callable = Callable()) -> void:
	if target == null or not is_instance_valid(target) or _disabled() or not target.is_inside_tree():
		if cb.is_valid():
			cb.call()
		return
	if target is CanvasLayer:
		var cl := target as CanvasLayer
		var t := cl.create_tween()
		t.set_parallel(true)
		t.tween_property(cl, "offset", Vector2(0.0, slide), dur) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		for ch in cl.get_children():
			if ch is Control:
				t.tween_property(ch, "modulate:a", 0.0, dur) \
					.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		t.chain().tween_callback(func() -> void:
			if is_instance_valid(cl):
				cl.offset = Vector2.ZERO
				cl.visible = false
				for ch in cl.get_children():
					if ch is Control:
						ch.modulate.a = 1.0
			if cb.is_valid():
				cb.call())
