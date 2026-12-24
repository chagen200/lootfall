class_name Ground
extends RefCounted
## Ground contact. Everything that stands on the floor gets a soft ellipse under it
## and nothing else - without it sprites read as stickers hovering over the brick.

## Soft contact shadow under a body, centred on the canvas item's origin.
## radius is the body's half-width in pixels; squash flattens it onto the ground.
static func contact(ci: CanvasItem, radius: float, squash := 0.40, alpha := 0.34, at := Vector2.ZERO) -> void:
	var layers := 3
	var base := at + Vector2(0.0, radius * squash * 0.62)
	for i in layers:
		var k := float(i) / float(layers)
		ci.draw_set_transform(base, 0.0, Vector2(1.0, squash) * (1.0 - 0.24 * k))
		ci.draw_circle(Vector2.ZERO, radius * (0.62 - 0.14 * k), Color(0.0, 0.0, 0.0, alpha * (0.52 - 0.14 * k)))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A soft rectangular shadow for a flat-ish top-down object (crates, blocks).
## Draws outward-in so the darkest, tightest pass ends up on top.
static func slab(ci: CanvasItem, r: Rect2, col: Color, offset := Vector2(6.0, 8.0)) -> void:
	var passes := 3
	for i in range(passes - 1, -1, -1):
		var grow := 3.0 * float(i)
		var c := col
		c.a = col.a * (0.34 + 0.22 * float(passes - 1 - i))
		var off := offset + Vector2(1.5, 2.0) * float(i)
		ci.draw_rect(Rect2(r.position + off - Vector2(grow, grow), r.size + Vector2(grow, grow) * 2.0), c, true)


## Ambient occlusion band: the darkening where a body or block meets the floor.
static func ao_band(ci: CanvasItem, r: Rect2, alpha := 0.10, depth := 9.0) -> void:
	var steps := 4
	for i in steps:
		var f := float(i) / float(steps)
		var h: float = depth / float(steps)
		ci.draw_rect(Rect2(r.position.x - 1.5 - f * 3.0, r.position.y + r.size.y + 1.0 + float(i) * h,
			r.size.x + 3.0 + f * 6.0, h + 0.6), Color(0.0, 0.0, 0.0, alpha * (1.0 - f * 0.75)), true)
