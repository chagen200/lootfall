extends Node2D
class_name StyleLineup
## QA prop: one hero per silhouette, painted the same palette, so a screenshot can
## answer "do these read as the same art family?" without opening the Look screen
## once per style. Draws through Looks.draw_hero, the exact call the live player
## uses - so the line-up can never flatter art the game would fumble.

const LooksData = preload("res://scripts/Looks.gd")

var styles: Array = []
var spacing := 46.0
var hero_scale := 2.0
var facing := Vector2(0, 1)
var caption := true

func _draw() -> void:
	var font := ThemeDB.fallback_font
	var n: int = styles.size()
	var x0: float = -spacing * float(n - 1) * 0.5
	for i in n:
		var id := String(styles[i])
		var look: Dictionary = LooksData.default()
		# one palette across the row: colour drift is the thing we are NOT testing
		look["body"] = 1
		look["cloak"] = 0
		look["accent"] = 0
		look["glow"] = 0
		look["style"] = id
		var at := Vector2(x0 + spacing * float(i), 0.0)
		LooksData.draw_hero(self, at, hero_scale, look, facing, "human", 0.0, "male", false)
		if caption:
			var label: String = LooksData.style_name(id)
			var w: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			draw_string(font, at + Vector2(-w * 0.5, 30.0), label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.72, 0.84, 1.0, 0.9))
