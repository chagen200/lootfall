extends RefCounted
## FLOOR THEMES - the place a floor is, not just the numbers it rolls.
##
## A theme is cosmetic + layout only. It never touches a stat, a drop table or a
## rule: it changes the palette the floor is drawn in, how the wall blocks are
## scattered (city grid, cliff massif, jungle thicket) and which 64px props grow
## out of the ground. Nothing else reads it.
##
## Pure data + static funcs so the headless harness can assert them without a
## scene, exactly like Exits.gd and Safehouse.gd.
##
## Renderer contract (FloorArt.gd reads every one of these keys by name):
##   floor_a/floor_b   the two alternating floor colours (no-texture fallback)
##   seam/crack/rubble tile detail colours
##   floor_tint        multiplies the 32px flagstone texture
##   block_tint        multiplies the block-top texture
##   wall_face/top/hi/lip/shadow/edge   the wall band and the block shading
##   vignette          colour of the darkening frames
##   blocks            how many wall blocks
##   block_w/block_h   absolute pixel size range per block
##   spread_x/spread_y how much of the arena the blocks fill
##   align             0 organic scatter .. 1 grid-aligned slabs
##   cluster           0 even scatter .. 1 massifs (cliffs, city blocks)
##   rubble_n/rubble_size   scattered ground dots
##   props/prop_n      asset names under assets/sprites/props/<theme>/ + count

const DEFAULT := "crypt"
const ORDER := ["crypt", "urban", "jungle", "desert", "asylum", "foundry"]

## Deterministic: every floor is a different place, and no theme repeats until the
## rotation comes back around (six floors later).
static func for_floor(f: int) -> String:
	return String(ORDER[(maxi(1, f) - 1) % ORDER.size()])

static func all() -> Array:
	return ORDER.duplicate()

static func get_theme(id: String) -> Dictionary:
	return THEMES.get(id, THEMES[DEFAULT])

static func label(id: String) -> String:
	return String(get_theme(id)["label"])

const THEMES := {
	# ---------------------------------------------------------------- the house look
	"crypt": {
		"id": "crypt", "label": "CRYPT", "blurb": "laid stone, cold air, nothing living",
		"floor_a": Color(0.128, 0.134, 0.158), "floor_b": Color(0.148, 0.155, 0.182),
		"seam": Color(0.074, 0.078, 0.094), "crack": Color(0.062, 0.065, 0.080),
		"rubble": Color(0.215, 0.224, 0.258),
		"floor_tint": Color(0.36, 0.38, 0.46), "block_tint": Color(0.50, 0.52, 0.60),
		"wall_face": Color(0.150, 0.158, 0.186), "wall_top": Color(0.238, 0.248, 0.288),
		"wall_hi": Color(0.345, 0.360, 0.412), "wall_lip": Color(0.092, 0.097, 0.118),
		"shadow": Color(0.0, 0.0, 0.0, 0.42), "edge": Color(0.20, 0.18, 0.14),
		"vignette": Color(0.0, 0.0, 0.0),
		"blocks": 52, "block_w": Vector2(44, 104), "block_h": Vector2(44, 96),
		"spread_x": 0.89, "spread_y": 0.63, "align": 0.0, "cluster": 0.0,
		"rubble_n": 190, "rubble_size": Vector2(2, 4.5),
				"props": [], "prop_n": 0,
				"atmos": {"kind": "motes", "n": 64, "color": Color(0.66, 0.72, 0.94), "size": 1.5},
	},
	# ---------------------------------------------------------------- dense ruined city
	"urban": {
		"id": "urban", "label": "URBAN RUIN", "blurb": "somebody lived here, once, in rows",
		"floor_a": Color(0.118, 0.126, 0.142), "floor_b": Color(0.136, 0.146, 0.166),
		"seam": Color(0.062, 0.068, 0.082), "crack": Color(0.052, 0.058, 0.070),
		"rubble": Color(0.34, 0.30, 0.16),
		"floor_tint": Color(0.34, 0.37, 0.42), "block_tint": Color(0.46, 0.50, 0.56),
		"wall_face": Color(0.128, 0.140, 0.160), "wall_top": Color(0.205, 0.220, 0.245),
		"wall_hi": Color(0.40, 0.45, 0.52), "wall_lip": Color(0.078, 0.085, 0.100),
		"shadow": Color(0.0, 0.0, 0.0, 0.44), "edge": Color(0.18, 0.20, 0.16),
		"vignette": Color(0.0, 0.012, 0.030),
		"blocks": 64, "block_w": Vector2(48, 132), "block_h": Vector2(44, 112),
		"spread_x": 0.90, "spread_y": 0.76, "align": 0.8, "cluster": 0.5,
		"rubble_n": 260, "rubble_size": Vector2(2, 5),
				"props": ["concrete_pile", "barricade"], "prop_n": 30,
				"atmos": {"kind": "ash", "n": 88, "color": Color(0.80, 0.76, 0.70), "size": 1.2, "wind": Vector2(30, 10)},
	},
	# ---------------------------------------------------------------- overgrown, choking
	"jungle": {
		"id": "jungle", "label": "THE GROWTH", "blurb": "the stone lost - it is all roots now",
		"floor_a": Color(0.086, 0.108, 0.084), "floor_b": Color(0.102, 0.128, 0.098),
		"seam": Color(0.040, 0.056, 0.044), "crack": Color(0.030, 0.044, 0.034),
		"rubble": Color(0.14, 0.30, 0.16),
		"floor_tint": Color(0.40, 0.52, 0.38), "block_tint": Color(0.46, 0.56, 0.40),
		"wall_face": Color(0.098, 0.120, 0.094), "wall_top": Color(0.150, 0.196, 0.140),
		"wall_hi": Color(0.46, 0.72, 0.40), "wall_lip": Color(0.056, 0.072, 0.056),
		"shadow": Color(0.0, 0.0, 0.0, 0.46), "edge": Color(0.14, 0.18, 0.10),
		"vignette": Color(0.0, 0.022, 0.010),
		"blocks": 76, "block_w": Vector2(30, 112), "block_h": Vector2(30, 104),
		"spread_x": 0.92, "spread_y": 0.88, "align": 0.0, "cluster": 0.7,
		"rubble_n": 320, "rubble_size": Vector2(1.5, 3.5),
				"props": ["fern_clump", "fallen_log"], "prop_n": 48,
				"atmos": {"kind": "firefly", "n": 52, "color": Color(0.72, 1.0, 0.46), "size": 1.2},
	},
	# ---------------------------------------------------------------- open sand, cliff walls
	"desert": {
		"id": "desert", "label": "THE DRY", "blurb": "sand over the old works, and cliffs to hide them",
		"floor_a": Color(0.255, 0.215, 0.150), "floor_b": Color(0.285, 0.240, 0.170),
		"seam": Color(0.175, 0.145, 0.100), "crack": Color(0.150, 0.120, 0.082),
		"rubble": Color(0.34, 0.30, 0.21),
		"floor_tint": Color(0.72, 0.55, 0.32), "block_tint": Color(0.72, 0.64, 0.46),
		"wall_face": Color(0.215, 0.180, 0.130), "wall_top": Color(0.320, 0.272, 0.198),
		"wall_hi": Color(0.62, 0.54, 0.40), "wall_lip": Color(0.140, 0.115, 0.080),
		"shadow": Color(0.05, 0.03, 0.0, 0.40), "edge": Color(0.30, 0.24, 0.16),
		"vignette": Color(0.055, 0.030, 0.010),
		"blocks": 30, "block_w": Vector2(110, 250), "block_h": Vector2(90, 190),
		"spread_x": 0.90, "spread_y": 0.80, "align": 0.0, "cluster": 1.0,
		"rubble_n": 90, "rubble_size": Vector2(1, 2.4),
				"props": ["rock_spire", "skull_ribs"], "prop_n": 24,
				"atmos": {"kind": "sand", "n": 100, "color": Color(0.88, 0.78, 0.56), "size": 1.1, "wind": Vector2(240, -26)},
	},
	# ---------------------------------------------------------------- clinical, wrong
	"asylum": {
		"id": "asylum", "label": "ASYLUM", "blurb": "tiled, scrubbed, and still not clean",
		"floor_a": Color(0.160, 0.176, 0.166), "floor_b": Color(0.185, 0.202, 0.190),
		"seam": Color(0.098, 0.110, 0.104), "crack": Color(0.086, 0.098, 0.092),
		"rubble": Color(0.30, 0.34, 0.31),
		"floor_tint": Color(0.50, 0.58, 0.53), "block_tint": Color(0.60, 0.66, 0.62),
		"wall_face": Color(0.170, 0.186, 0.176), "wall_top": Color(0.245, 0.262, 0.250),
		"wall_hi": Color(0.48, 0.52, 0.48), "wall_lip": Color(0.110, 0.122, 0.116),
		"shadow": Color(0.0, 0.0, 0.0, 0.38), "edge": Color(0.24, 0.26, 0.24),
		"vignette": Color(0.0, 0.014, 0.012),
		"blocks": 52, "block_w": Vector2(44, 110), "block_h": Vector2(44, 100),
		"spread_x": 0.90, "spread_y": 0.74, "align": 0.6, "cluster": 0.3,
		"rubble_n": 150, "rubble_size": Vector2(1, 3),
				"props": [], "prop_n": 0,
				"atmos": {"kind": "motes", "n": 44, "color": Color(0.78, 0.88, 0.80), "size": 1.1},
	},
	# ---------------------------------------------------------------- hot iron
	"foundry": {
		"id": "foundry", "label": "FOUNDRY", "blurb": "the fires went out a long time ago - the iron did not",
		"floor_a": Color(0.108, 0.090, 0.086), "floor_b": Color(0.130, 0.106, 0.098),
		"seam": Color(0.060, 0.046, 0.044), "crack": Color(0.048, 0.036, 0.034),
		"rubble": Color(0.40, 0.24, 0.12),
		"floor_tint": Color(0.44, 0.34, 0.30), "block_tint": Color(0.52, 0.42, 0.36),
		"wall_face": Color(0.130, 0.110, 0.104), "wall_top": Color(0.196, 0.164, 0.150),
		"wall_hi": Color(0.60, 0.40, 0.26), "wall_lip": Color(0.072, 0.058, 0.052),
		"shadow": Color(0.0, 0.0, 0.0, 0.45), "edge": Color(0.28, 0.16, 0.08),
		"vignette": Color(0.030, 0.006, 0.0),
		"blocks": 58, "block_w": Vector2(70, 160), "block_h": Vector2(70, 160),
		"spread_x": 0.90, "spread_y": 0.80, "align": 0.4, "cluster": 0.65,
		"rubble_n": 210, "rubble_size": Vector2(2, 4.5),
				"props": [], "prop_n": 0,
				"atmos": {"kind": "ember", "n": 96, "color": Color(1.0, 0.66, 0.30), "size": 1.3},
	},
}
