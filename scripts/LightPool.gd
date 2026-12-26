class_name LightPool
extends Node2D
## Pooled light over the floor. The hero carries a faint lantern glow and the
## stone warms up around them; additive, so it brightens the brick without
## tinting the sprites that stand on it. Costs one stretched texture per light.

var hero: Node2D = null
var tint := Color(1.0, 0.87, 0.64)
var hero_alpha := 0.36
var hero_radius := 330.0

var _tex: GradientTexture2D = null
var _t := 0.0

## QA LIGHT PREVIEW (no effect unless the env is set): LF_HERO_RADIUS, LF_HERO_ALPHA
## and LF_DUSK retune the lantern so a lighting look can be compared shot for shot.
func _qa_knobs() -> void:
	if OS.has_environment("LF_HERO_RADIUS"):
		hero_radius = float(OS.get_environment("LF_HERO_RADIUS"))
	if OS.has_environment("LF_HERO_ALPHA"):
		hero_alpha = float(OS.get_environment("LF_HERO_ALPHA"))
	if OS.has_environment("LF_DUSK"):
		dusk_alpha = float(OS.get_environment("LF_DUSK"))
	if OS.has_environment("LF_AMBIENT"):
		ambient = float(OS.get_environment("LF_AMBIENT"))


## The dark half of a lantern: a cool multiplicative dusk that deepens away from the
## hero. Additive light alone leaves the far floor exactly as bright as the near floor,
## which is what makes a top-down room read flat. Subtract blending is the cheapest way
## to get real falloff without a lighting pass.
var dusk_alpha := 0.40
var dusk_radius_k := 2.45

## Ambient darkness: how much the unlit floor gives up everywhere, hero or not.
## The lantern and the wall torches add it back where they reach, so a room reads
## as dark stone with warm pockets instead of one evenly lit sheet.
var ambient := 0.26

class Dusk extends Node2D:
	var tex: GradientTexture2D = null
	var pool: Node = null
	var _t := 0.0

	func _ready() -> void:
		if pool != null:
			(pool as Node).call("_qa_knobs")
		z_as_relative = false
		z_index = -13            # over the additive pool (-14), still under every body
		var g := Gradient.new()
		g.set_color(0, Color(0.52, 0.50, 0.64, 0.0))
		g.set_color(1, Color(0.52, 0.50, 0.64, 1.0))
		g.add_point(0.30, Color(0.52, 0.50, 0.64, 0.06))
		g.add_point(0.62, Color(0.52, 0.50, 0.64, 0.45))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 128
		gt.height = 128
		tex = gt
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_SUB
		material = mat

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		if tex == null or pool == null:
			return
		var h: Variant = pool.get("hero")
		if not (h is Node2D) or not is_instance_valid(h):
			return
		var amb: float = float(pool.get("ambient"))
		if amb > 0.0:
			draw_rect(Rect2(-4000.0, -4000.0, 8000.0, 8000.0), Color(amb, amb, amb, 1.0), true)
		var r: float = float(pool.get("hero_radius")) * float(pool.get("dusk_radius_k"))
		var at: Vector2 = to_local((h as Node2D).global_position) + Vector2(0.0, 8.0)
		var flick: float = 1.0 + 0.05 * sin(_t * 2.7) + 0.03 * sin(_t * 6.1)
		draw_texture_rect(tex, Rect2(at - Vector2(r, r * 0.9), Vector2(r * 2.0, r * 1.8)),
			false, Color(1.0, 1.0, 1.0, float(pool.get("dusk_alpha")) * flick))

func _ready() -> void:
	z_index = -14            # above the floor art (-15), below props and bodies
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	g.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	g.add_point(0.18, Color(1.0, 1.0, 1.0, 0.80))
	g.add_point(0.42, Color(1.0, 1.0, 1.0, 0.40))
	g.add_point(0.70, Color(1.0, 1.0, 1.0, 0.12))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	_tex = gt
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat
	var dusk_node := Dusk.new()
	dusk_node.pool = self
	add_child(dusk_node)

func _process(delta: float) -> void:
	_t += delta
	if not is_instance_valid(hero):
		var p := get_parent()
		if p != null:
			var cand: Variant = p.get("player")
			if cand is Node2D:
				hero = cand
	queue_redraw()

func _draw() -> void:
	if OS.has_environment("LOOT_LIGHTDBG"):
		print("LIGHTDBG draw tex=", _tex != null, " hero=", is_instance_valid(hero), " pos=", global_position)
	if _tex == null or not is_instance_valid(hero):
		return
	var at: Vector2 = to_local(hero.global_position) + Vector2(0.0, 8.0)
	# a slow breath so the glow is alive instead of a painted sticker
	var flick: float = 1.0 + 0.035 * sin(_t * 2.7) + 0.02 * sin(_t * 6.1)
	var r: float = hero_radius * flick
	draw_texture_rect(_tex, Rect2(at - Vector2(r, r * 0.84), Vector2(r * 2.0, r * 1.68)),
		false, Color(tint.r, tint.g, tint.b, hero_alpha))
