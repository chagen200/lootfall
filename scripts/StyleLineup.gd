extends Node2D
class_name StyleLineup
## QA prop: one hero per silhouette, painted the same palette, so a screenshot can
## answer "do these read as the same art family?" without opening the Look screen
## once per style. Draws through Looks.draw_hero, the exact call the live player
## uses - so the line-up can never flatter art the game would fumble.

const LooksData = preload("res://scripts/Looks.gd")

var styles: Array = []
var spacing := 46.0
var row_gap := 74.0          # vertical pitch when the row wraps
var per_row := 0             # 0 = one long row; set it to wrap a big catalogue
var hero_scale := 2.0
var facing := Vector2(0, 1)
var caption := true
var race := "human"          # the body the lineup is built on (skins are race-locked)
var gender := "male"         # "female" hangs the same skins on the other form
var labels: Array = []       # optional captions, parallel to `styles` (else style_name)

func _draw() -> void:
	var font := ThemeDB.fallback_font
	var n: int = styles.size()
	# wrap into rows when the catalogue outgrows one screen-width band: a single row
	# of 16 runs the last names under the minimap and reads as a smear, not a family
	var cols: int = n if per_row <= 0 else mini(per_row, n)
	for i in n:
		var id := String(styles[i])
		var look: Dictionary = LooksData.default()
		# one palette across the row: colour drift is the thing we are NOT testing
		look["body"] = 1
		look["cloak"] = 0
		look["accent"] = 0
		look["glow"] = 0
		look["style"] = id
		var col: int = i % cols
		var rowi: int = int(floor(float(i) / float(cols)))
		var in_row: int = mini(cols, n - rowi * cols)
		var x0: float = -spacing * float(in_row - 1) * 0.5
		var at := Vector2(x0 + spacing * float(col), row_gap * float(rowi))
		LooksData.draw_hero(self, at, hero_scale, look, facing, race, 0.0, gender, false)
		if caption:
			var label: String = String(labels[i]) if (i < labels.size() and String(labels[i]) != "") else LooksData.style_name(id)
			var w: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			draw_string(font, at + Vector2(-w * 0.5, 30.0), label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.72, 0.84, 1.0, 0.9))
