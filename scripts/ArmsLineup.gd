extends Node2D
class_name ArmsLineup
## QA prop: one hero per weapon family, at rest and mid-strike, so a screenshot
## can answer "is the iron actually in hand, and does it move with the swing?"
## Draws through Looks.draw_hero with the pose layer - the exact call the live
## player uses - so the lineup can never flatter art the game would fumble.

const LooksData = preload("res://scripts/Looks.gd")

var families: Array = ["sword", "gun", "magic"]
var labels: Array = []          # optional captions, parallel to `families`
var poses: Array = [["idle", 0.0], ["strike", 0.42]]
var spacing := 132.0
var row_gap := 132.0
var hero_scale := 2.6
var facing := Vector2(1, 0)
var race := "human"
var caption := true

func _draw() -> void:
	var font := ThemeDB.fallback_font
	var n: int = families.size()
	var x0: float = -spacing * float(n - 1) * 0.5
	for r in poses.size():
		var state: String = String(poses[r][0])
		var prog: float = float(poses[r][1])
		for i in n:
			var at := Vector2(x0 + spacing * float(i), row_gap * float(r))
			LooksData.draw_hero(self, at, hero_scale, LooksData.default(), facing, race, 0.0, "male", true,
				state, prog, String(families[i]), Vector2.ZERO)
			if caption:
				var label: String = String(labels[i]) if (i < labels.size() and String(labels[i]) != "") else String(families[i])
				var w: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
				var ly: float = at.y - 104.0 if r == 0 else at.y + 104.0
				draw_string(font, Vector2(at.x - w * 0.5, ly), label,
					HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.72, 0.84, 1.0, 0.92))
