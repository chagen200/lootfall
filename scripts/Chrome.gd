extends RefCounted
## CHROME - the shared visual language every sheet speaks.
##
## Dark panels, thin bright borders, header rules and flat vector glyphs: one
## place, so the front door, the muster, the shop and the rule desk all read as
## one game instead of nine apps. No assets, no font dependency - every glyph
## is a polygon, every surface a StyleBoxFlat.

## The house panel: dark fill, thin border, soft corners.
static func panel(bg := Color(0.055, 0.06, 0.075), border := Color(0.2, 0.3, 0.32), radius := 4, border_w := 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	return sb

## Dress a button so it stops looking like engine defaults.
static func btn(b: Button, bg := Color(0.08, 0.085, 0.1), border := Color(0.24, 0.34, 0.36)) -> void:
	b.add_theme_stylebox_override("normal", panel(bg, border))
	b.add_theme_stylebox_override("hover", panel(bg.lightened(0.05), border.lightened(0.22)))
	b.add_theme_stylebox_override("pressed", panel(bg.darkened(0.03), border))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("disabled", panel(Color(0.05, 0.05, 0.06), Color(0.12, 0.13, 0.15)))

## Dress a text field the same way.
static func line(e: LineEdit) -> void:
	e.add_theme_stylebox_override("normal", panel(Color(0.05, 0.055, 0.07), Color(0.22, 0.3, 0.32)))
	e.add_theme_stylebox_override("focus", panel(Color(0.06, 0.07, 0.09), Color(0.4, 0.6, 0.62)))
	e.add_theme_stylebox_override("read_only", panel(Color(0.05, 0.05, 0.06), Color(0.14, 0.15, 0.17)))
	e.add_theme_color_override("font_color", Color(0.85, 0.9, 0.9))
	e.add_theme_color_override("font_placeholder_color", Color(0.4, 0.45, 0.5))
	e.add_theme_color_override("caret_color", Color(0.95, 0.83, 0.35))

## A header band: darker strip with a bright accent rule along its bottom edge.
static func band(parent: Control, y: float, h: float, w: float, fill := Color(0.06, 0.062, 0.085), accent := Color(0.26, 0.4, 0.42)) -> void:
	var r := ColorRect.new()
	r.position = Vector2(0, y)
	r.size = Vector2(w, h)
	r.color = fill
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	var accent_bar := ColorRect.new()
	accent_bar.position = Vector2(0, y + h - 2.0)
	accent_bar.size = Vector2(w, 2.0)
	accent_bar.color = accent
	accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(accent_bar)

## Thin horizontal rule - the cheapest "designed" move there is.
static func rule(parent: Control, pos: Vector2, w: float, color := Color(0.2, 0.24, 0.26), h := 1.0) -> void:
	var r := ColorRect.new()
	r.position = pos
	r.size = Vector2(w, h)
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)

## Flat vector glyphs as polygons. kind: blade | diamond | coin | chevron |
## house | spark | gun | orb. Unit-space art, scaled by s; origin at the glyph's
## middle. Points first, node second: a Control that draws in _draw needs the
## outline, not a child Polygon2D.
static func glyph_points(kind: String, s := 1.0) -> PackedVector2Array:
	var u: Array = []
	match kind:
		"blade":
			u = [[0, -14], [2.5, -8], [2.5, 4], [7, 4], [7, 7], [1.5, 7], [1.5, 11],
				[3, 12.5], [-3, 12.5], [-1.5, 11], [-1.5, 7], [-7, 7], [-7, 4],
				[-2.5, 4], [-2.5, -8]]
		"diamond":
			u = [[0, -8], [6, 0], [0, 8], [-6, 0]]
		"coin":
			u = [[7, 0], [4.95, 4.95], [0, 7], [-4.95, 4.95], [-7, 0], [-4.95, -4.95], [0, -7], [4.95, -4.95]]
		"chevron":
			u = [[0, -7], [7, 2], [3.5, 2], [0, -2], [-3.5, 2], [-7, 2]]
		"house":
			u = [[-8, -1], [0, -9], [8, -1], [8, 8], [-8, 8]]
		"spark":
			u = [[0, -9], [2, -2], [9, 0], [2, 2], [0, 9], [-2, 2], [-9, 0], [-2, -2]]
		"gun":
			# side-on pistol, muzzle to the right: slide, grip, trigger guard notch
			u = [[-9, -6], [2, -6], [4, -8], [9, -8], [9, -3], [2, -3], [0, 2],
				[0, 6], [-6, 6], [-6, 2], [-9, 2]]
		"orb":
			u = [[0, -8], [5.66, -5.66], [8, 0], [5.66, 5.66], [0, 8], [-5.66, 5.66], [-8, 0], [-5.66, -5.66]]
		_:
			u = [[0, -6], [6, 6], [-6, 6]]
	var pts := PackedVector2Array()
	for v in u:
		pts.append(Vector2(float(v[0]), float(v[1])) * s)
	return pts

static func glyph(parent: Node, kind: String, pos: Vector2, color: Color, s := 1.0) -> Polygon2D:
	var g := Polygon2D.new()
	g.color = color
	g.position = pos
	g.z_index = 5
	g.polygon = glyph_points(kind, s)
	parent.add_child(g)
	return g


## ---- cards, tabs and stamps (the stall grid, 2026-12-26) ----------------------
## One card look for every shop page, and for any later screen that shows a rack of
## things: a panel that changes clothes by state, a tab that lights when it is the
## page you are on, and a chip that carries a price or an OWNED-style stamp.

const CARD_W := 344
const CARD_H := 158

## 0 empty, 1 on sale, 2 chosen, 3 too dear right now, 4 locked teaser.
static func card_paint(p: Panel, state: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(6)
	sb.bg_color = Color(0.075, 0.075, 0.095, 1.0)
	sb.border_color = Color(0.2, 0.18, 0.13, 1.0)
	sb.set_border_width_all(1)
	match state:
		2:
			sb.bg_color = Color(0.14, 0.115, 0.05, 1.0)
			sb.border_color = Color(0.95, 0.85, 0.45, 1.0)
			sb.set_border_width_all(2)
		3:
			sb.bg_color = Color(0.05, 0.05, 0.07, 1.0)
			sb.border_color = Color(0.28, 0.14, 0.12, 1.0)
		4:
			sb.bg_color = Color(0.045, 0.045, 0.06, 1.0)
			sb.border_color = Color(0.14, 0.14, 0.18, 1.0)
	p.add_theme_stylebox_override("panel", sb)

static func tab_paint(l: Label, lit: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(3.0)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.set_border_width_all(1)
	if lit:
		sb.bg_color = Color(0.14, 0.115, 0.05, 1.0)
		sb.border_color = Color(0.95, 0.85, 0.45, 1.0)
		l.add_theme_color_override("font_color", Color(1.0, 0.92, 0.55))
	else:
		sb.bg_color = Color(0.04, 0.04, 0.06, 1.0)
		sb.border_color = Color(0.2, 0.18, 0.13, 1.0)
		l.add_theme_color_override("font_color", Color(0.62, 0.62, 0.7))
	l.add_theme_stylebox_override("normal", sb)

## A price or a stamp on a card: the label sizes itself to its text.
static func chip(l: Label, fg: Color, border: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.04, 0.06, 0.9)
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(3.0)
	sb.content_margin_left = 9.0
	sb.content_margin_right = 9.0
	l.add_theme_stylebox_override("normal", sb)
	l.add_theme_color_override("font_color", fg)

## Gear with no icon yet still gets a mark on its card: the slot picks the shape.
static func glyph_for(id: String, hint: String) -> String:
	var s := id.to_lower()
	if s.contains("gun") or s.contains("pistol"):
		return "gun"
	match hint:
		"weapon":
			return "blade"
		"armor":
			return "chevron"
		"trinket":
			return "diamond"
		"draught":
			return "orb"
		"box":
			return "house"
		_:
			return "spark"
