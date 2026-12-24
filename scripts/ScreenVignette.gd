extends Control
## SCREEN VIGNETTE - the single cheapest thing that makes a flat 2D floor read as a
## place instead of a texture. The old falloff lived in FloorArt and drew nested
## world-space rects at alpha 0.024, which is why the 2026-12-23 gallery shot looked
## uniformly lit from corner to corner. This one is screen space: it sits under every
## HUD panel, never moves with the camera, and darkens the edges of the *frame* so the
## eye lands on the hero.
##
## Tuned dark and soft on purpose. A hard ring looks like a filter; a wide, weak
## falloff looks like the room has depth and the torches are the only light.

const STRENGTH := 0.52      ## corner alpha. 0.5 reads as shadow, 0.8 reads as a bug.
const INNER := 0.34         ## fraction of the half-diagonal that stays untouched
const OUTER := 1.02         ## where the darkness is at full strength

const SHADER_CODE := """
shader_type canvas_item;
render_mode blend_mix, unshaded;

uniform float strength : hint_range(0.0, 1.0) = 0.52;
uniform float inner : hint_range(0.0, 1.0) = 0.34;
uniform float outer : hint_range(0.0, 1.5) = 1.02;
uniform vec4 tint : source_color = vec4(0.0, 0.0, 0.0, 1.0);

void fragment() {
	// Aspect-corrected distance from the centre of the frame, 0.0 middle, ~1.0 corner.
	vec2 d = (SCREEN_UV - vec2(0.5)) * vec2(1.0, 1.0);
	d.x *= 1.0;
	float r = length(d) * 1.41421;
	float v = smoothstep(inner, outer, r) * strength;
	COLOR = vec4(tint.rgb, v);
}
"""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER_CODE
	mat.shader = sh
	mat.set_shader_parameter("strength", STRENGTH)
	mat.set_shader_parameter("inner", INNER)
	mat.set_shader_parameter("outer", OUTER)
	mat.set_shader_parameter("tint", Color(0.0, 0.0, 0.0, 1.0))
	material = mat


## The veil card and the death screen both need to *lose* the vignette for a beat;
## one call instead of every caller poking the material.
func set_strength(s: float) -> void:
	if material is ShaderMaterial:
		(material as ShaderMaterial).set_shader_parameter("strength", s)
