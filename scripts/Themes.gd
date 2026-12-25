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
##   braziers/brazier_tint/brazier_radius
##                     fixed warm lights stood on the wall blocks. The hero lantern
##                     alone lights the whole floor evenly, which is exactly what
##                     makes a top-down room read flat; 0 = a theme that is already lit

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
		## values lifted ~35%: behind the dusk pass (0.42 of black over everything) the
		## old palette landed under 0.08 on screen and the whole room read as a void.
		## The seams stay dark, so the lift buys texture contrast, not flatness.
		"floor_a": Color(0.170, 0.176, 0.203), "floor_b": Color(0.196, 0.204, 0.235),
		"seam": Color(0.092, 0.096, 0.113), "crack": Color(0.078, 0.081, 0.098),
		"rubble": Color(0.255, 0.264, 0.300),
		"floor_tint": Color(0.44, 0.46, 0.55), "block_tint": Color(0.56, 0.58, 0.66),
		"wall_face": Color(0.192, 0.200, 0.232), "wall_top": Color(0.305, 0.318, 0.362),
		"wall_hi": Color(0.420, 0.435, 0.492), "wall_lip": Color(0.112, 0.118, 0.140),
		"shadow": Color(0.0, 0.0, 0.0, 0.42), "edge": Color(0.20, 0.18, 0.14),
		"vignette": Color(0.0, 0.0, 0.0),
		"blocks": 52, "block_w": Vector2(44, 104), "block_h": Vector2(44, 96),
		"spread_x": 0.89, "spread_y": 0.63, "align": 0.0, "cluster": 0.0,
		"rubble_n": 190, "rubble_size": Vector2(2, 4.5),
				"props": ["headstone", "candles"], "prop_n": 28,
				"braziers": 5, "brazier_tint": Color(1.0, 0.70, 0.40), "brazier_radius": 232.0,
				"atmos": {"kind": "motes", "n": 64, "color": Color(0.66, 0.72, 0.94), "size": 1.5},
	},
	# ---------------------------------------------------------------- dense ruined city
	"urban": {
		"id": "urban", "label": "URBAN RUIN", "blurb": "somebody lived here, once, in rows",
		"floor_a": Color(0.148, 0.126, 0.104), "floor_b": Color(0.166, 0.142, 0.116),
		"seam": Color(0.078, 0.064, 0.052), "crack": Color(0.064, 0.052, 0.042),
		"rubble": Color(0.36, 0.26, 0.14),
		"floor_tint": Color(0.40, 0.34, 0.26), "block_tint": Color(0.52, 0.46, 0.38),
		"wall_face": Color(0.156, 0.134, 0.112), "wall_top": Color(0.238, 0.206, 0.172),
		"wall_hi": Color(0.44, 0.38, 0.31), "wall_lip": Color(0.094, 0.080, 0.066),
		"shadow": Color(0.0, 0.0, 0.0, 0.44), "edge": Color(0.22, 0.18, 0.12),
		"vignette": Color(0.030, 0.014, 0.0),
		"blocks": 64, "block_w": Vector2(48, 132), "block_h": Vector2(44, 112),
		"spread_x": 0.90, "spread_y": 0.76, "align": 0.8, "cluster": 0.5,
		"rubble_n": 260, "rubble_size": Vector2(2, 5),
				"props": ["concrete_pile", "barricade"], "prop_n": 30,
				"braziers": 3, "brazier_tint": Color(1.0, 0.60, 0.32), "brazier_radius": 210.0,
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
		"wall_hi": Color(0.30, 0.44, 0.28), "wall_lip": Color(0.056, 0.072, 0.056),
		"shadow": Color(0.0, 0.0, 0.0, 0.46), "edge": Color(0.14, 0.18, 0.10),
		"vignette": Color(0.0, 0.022, 0.010),
		"blocks": 76, "block_w": Vector2(30, 112), "block_h": Vector2(30, 104),
		"spread_x": 0.92, "spread_y": 0.88, "align": 0.0, "cluster": 0.7,
		"rubble_n": 320, "rubble_size": Vector2(1.5, 3.5),
				"props": ["fern_clump", "fallen_log"], "prop_n": 48,
				"braziers": 0, "brazier_tint": Color(1.0, 0.70, 0.40), "brazier_radius": 200.0,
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
				"braziers": 0, "brazier_tint": Color(1.0, 0.70, 0.40), "brazier_radius": 200.0,
				"atmos": {"kind": "sand", "n": 100, "color": Color(0.88, 0.78, 0.56), "size": 1.1, "wind": Vector2(240, -26)},
	},
	# ---------------------------------------------------------------- clinical, wrong
	"asylum": {
		"id": "asylum", "label": "ASYLUM", "blurb": "tiled, scrubbed, and still not clean",
		"floor_a": Color(0.118, 0.190, 0.138), "floor_b": Color(0.136, 0.216, 0.158),
		"seam": Color(0.062, 0.110, 0.078), "crack": Color(0.052, 0.096, 0.068),
		"rubble": Color(0.26, 0.36, 0.28),
		"floor_tint": Color(0.40, 0.62, 0.46), "block_tint": Color(0.50, 0.70, 0.56),
		"wall_face": Color(0.142, 0.209, 0.160), "wall_top": Color(0.190, 0.270, 0.215),
		"wall_hi": Color(0.42, 0.58, 0.46), "wall_lip": Color(0.072, 0.122, 0.090),
		"shadow": Color(0.0, 0.0, 0.0, 0.38), "edge": Color(0.18, 0.28, 0.20),
		"vignette": Color(0.0, 0.020, 0.010),
		"blocks": 52, "block_w": Vector2(44, 110), "block_h": Vector2(44, 100),
		"spread_x": 0.90, "spread_y": 0.74, "align": 0.6, "cluster": 0.3,
		"rubble_n": 150, "rubble_size": Vector2(1, 3),
				"props": ["wheelchair", "sink"], "prop_n": 26,
				"braziers": 3, "brazier_tint": Color(0.78, 0.95, 0.82), "brazier_radius": 205.0,
				"atmos": {"kind": "motes", "n": 44, "color": Color(0.78, 0.88, 0.80), "size": 1.1},
	},
	# ---------------------------------------------------------------- hot iron
	"foundry": {
		"id": "foundry", "label": "FOUNDRY", "blurb": "the fires went out a long time ago - the iron did not",
		"floor_a": Color(0.196, 0.108, 0.078), "floor_b": Color(0.232, 0.128, 0.092),
		"seam": Color(0.100, 0.056, 0.040), "crack": Color(0.080, 0.044, 0.032),
		"rubble": Color(0.46, 0.26, 0.11),
		"floor_tint": Color(0.62, 0.40, 0.26), "block_tint": Color(0.70, 0.48, 0.32),
		"wall_face": Color(0.248, 0.136, 0.090), "wall_top": Color(0.320, 0.190, 0.130),
		"wall_hi": Color(0.72, 0.46, 0.26), "wall_lip": Color(0.120, 0.070, 0.048),
		"shadow": Color(0.0, 0.0, 0.0, 0.45), "edge": Color(0.34, 0.18, 0.08),
		"vignette": Color(0.045, 0.008, 0.0),
		"blocks": 58, "block_w": Vector2(70, 160), "block_h": Vector2(70, 160),
		"spread_x": 0.90, "spread_y": 0.80, "align": 0.4, "cluster": 0.65,
		"rubble_n": 210, "rubble_size": Vector2(2, 4.5),
				"props": ["anvil", "ingots"], "prop_n": 30,
				"braziers": 4, "brazier_tint": Color(1.0, 0.52, 0.20), "brazier_radius": 240.0,
				"atmos": {"kind": "ember", "n": 96, "color": Color(1.0, 0.66, 0.30), "size": 1.3},
	},
}
