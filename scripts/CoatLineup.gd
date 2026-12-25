extends Node2D
## QA painter for the mimic coats: per coat, the chest prop it pretends to be on
## top and the thing that comes out underneath. The point of the shot is that the
## top row is a colour the player already trusts and the bottom row is the liar.

const MIMIC := preload("res://scripts/Enemy.gd")

var coats: Array = ["mimic", "mimic_gold", "mimic_iron", "mimic_cursed"]
var spacing := 132.0
var art_scale := 2.4
var row_gap := 96.0
var bite_t := 0.55          # 0 = lid shut, 1 = teeth out
var caption := true

const NAMES := {"mimic": "WOOD", "mimic_gold": "GOLD",
	"mimic_iron": "IRON", "mimic_cursed": "CURSED"}
const BITE := {"mimic": "mimic_attack", "mimic_gold": "mimic_attack_gold",
	"mimic_iron": "mimic_attack_iron", "mimic_cursed": "mimic_attack_cursed"}


## Art is Sprite2D children, NOT draw_texture calls: custom draws of the 64px
## prop/mob pngs come out as flat white blocks in 4.8 once more than one shares a
## _draw (the first survives, the rest white out). Sprites also make a bite strip
## frame just an hframes/vframes index.
func _ready() -> void:
	var n: int = coats.size()
	for i in n:
		var look := String(coats[i])
		var x: float = -spacing * float(n - 1) * 0.5 + spacing * float(i)
		var prop := String(MIMIC.MIMIC_DISGUISE.get(look, "chest_loot"))
		var prop_path := "res://assets/sprites/props/" + prop + ".png"
		# land the chest's visible bottom on the row baseline: the 64px cell has
		# 20px of empty padding under the art, so -55*scale left every chest hanging
		var ptex: Texture2D = load(prop_path)
		var foot: float = 46.0
		if ptex != null:
			foot = SpriteSheets.prop_art(ptex, prop).end.y
		_add_sprite(prop_path, 1, 1, 0,
			Vector2(x - 32.0 * art_scale, -foot * art_scale))
		var strip := String(BITE.get(look, "mimic_attack"))
		_add_sprite("res://assets/sprites/enemy/" + strip + ".png", 3, 2,
			clampi(int(round(bite_t * 5.0)), 0, 5),
			Vector2(x - 32.0 * art_scale, row_gap - 32.0 * art_scale))


func _add_sprite(path: String, cols: int, rows: int, frame: int, at: Vector2) -> void:
	var tex: Texture2D = load(path)
	if tex == null:
		return
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.centered = false
	sp.hframes = cols
	sp.vframes = rows
	sp.frame = frame
	sp.scale = Vector2(art_scale, art_scale)
	sp.position = at
	add_child(sp)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var n: int = coats.size()
	for i in n:
		var look := String(coats[i])
		var x: float = -spacing * float(n - 1) * 0.5 + spacing * float(i)
		if not caption:
			continue
		var label := String(NAMES.get(look, look))
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		# captions ride ABOVE the props: below row two the sprite children paint over
		# them (a parent's _draw lands under its own children)
		draw_string(font, Vector2(x - w * 0.5, -142.0), label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.86, 0.88, 0.95))
	# row tags on the left so the pair reads in the right order
	var left: float = -spacing * float(n - 1) * 0.5 - 92.0
	draw_string(font, Vector2(left, 4.0), "asleep", HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
		Color(0.62, 0.66, 0.74))
	draw_string(font, Vector2(left, row_gap + 4.0), "biting", HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
		Color(0.62, 0.66, 0.74))
