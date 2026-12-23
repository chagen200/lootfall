extends Node2D
## Procedural "set dressing" for a LOOTFALL floor: stone tiles, cracks, rubble and
## chunky wall blocks with a top face, a highlight and a cast shadow. No art assets.
## Every mark is hashed off the tile index, so the same floor always looks the same
## and a reshuffled floor only costs one _draw().

const TILE := 64.0
var extent := 1100.0            # arena half-width; the game sets it per floor (FloorManager.arena_extent)
const BLOCKS := 30

## Art kit (Retro Diffusion, assets/art/floor): a 4-variant 32 px flagstone atlas and a
## 64 px tiling wall-block top. Both are drawn nearest-filtered at 2x under the pixel
## sprites; missing textures fall back to the old flat fills so the headless gate and
## any art-less checkout still draw a floor.
const FLOOR_KIT_PATH := "res://assets/art/floor/floor_kit.png"
const BLOCK_TOP_PATH := "res://assets/art/floor/block_top.png"
const KIT_TILE := 32.0
const FLOOR_TINT := Color(0.36, 0.38, 0.46)
const BLOCK_TOP_TINT := Color(0.50, 0.52, 0.60)
var _floor_tex: Texture2D
var _block_tex: Texture2D
var _floor_variants := 1

const C_FLOOR_A := Color(0.128, 0.134, 0.158)
const C_FLOOR_B := Color(0.148, 0.155, 0.182)
const C_SEAM := Color(0.074, 0.078, 0.094)
const C_CRACK := Color(0.062, 0.065, 0.080)
const C_RUBBLE := Color(0.215, 0.224, 0.258)
const C_EDGE := Color(0.20, 0.18, 0.14)

const C_WALL_FACE := Color(0.150, 0.158, 0.186)
const C_WALL_TOP := Color(0.238, 0.248, 0.288)
const C_WALL_HI := Color(0.345, 0.360, 0.412)
const C_WALL_LIP := Color(0.092, 0.097, 0.118)
const C_SHADOW := Color(0.0, 0.0, 0.0, 0.42)

var blocks: Array = []          # [Rect2, seed] so the layout only rolls once


func _ready() -> void:
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    if ResourceLoader.exists(FLOOR_KIT_PATH):
        _floor_tex = load(FLOOR_KIT_PATH)
        if _floor_tex != null:
            _floor_variants = maxi(1, int(_floor_tex.get_width() / KIT_TILE))
    if ResourceLoader.exists(BLOCK_TOP_PATH):
        _block_tex = load(BLOCK_TOP_PATH)
    if blocks.is_empty():
        roll(1337)


## Rebuild the layout from a seed (floors with a shared seed look shared).
func roll(seed_v: int) -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_v
    blocks.clear()
    for i in range(BLOCKS):
        var w := rng.randf_range(44.0, 104.0)
        var h := rng.randf_range(44.0, 96.0)
        var r := Rect2(Vector2(rng.randf_range(-extent * 0.89, extent * 0.89 - w), rng.randf_range(-extent * 0.63, extent * 0.63 - h)), Vector2(w, h))
        blocks.append([r, rng.randi()])
    queue_redraw()


func _hash2(x: int, y: int) -> float:
    var n: int = (x * 374761393 + y * 668265263) & 0x7fffffff
    n = (n ^ (n >> 13)) * 1274126177
    n = n ^ (n >> 16)
    return float(n & 0xffff) / 65535.0


func _draw() -> void:
    _draw_tiles()
    _draw_rubble()
    _draw_blocks()
    _draw_vignette()
    # the outer edge of the arena, read as a wall band rather than a fence line
    draw_rect(Rect2(-extent, -extent, extent * 2.0, extent * 2.0), C_WALL_FACE, false, 26.0)
    draw_rect(Rect2(-extent, -extent, extent * 2.0, extent * 2.0), C_WALL_TOP, false, 8.0)
    draw_rect(Rect2(-extent, -extent, extent * 2.0, extent * 2.0), C_EDGE, false, 1.5)


func _draw_tiles() -> void:
    var n: int = int(extent / TILE) + 1
    for ty in range(-n, n + 1):
        for tx in range(-n, n + 1):
            var h: float = _hash2(tx, ty)
            var r := Rect2(Vector2(tx * TILE, ty * TILE), Vector2(TILE, TILE))
            if _floor_tex != null:
                # hashed variant pick, hashed brightness jitter: laid stone, not a stamp
                var v: int = int(h * float(_floor_variants) * 2.0) % _floor_variants
                var k: float = 0.90 + 0.20 * _hash2(tx + 91, ty - 17)
                draw_texture_rect_region(_floor_tex, r,
                    Rect2(v * KIT_TILE, 0.0, KIT_TILE, KIT_TILE),
                    Color(FLOOR_TINT.r * k, FLOOR_TINT.g * k, FLOOR_TINT.b * k, 1.0))
                if h > 0.975:
                    # occasional dark stain so the grid never reads as perfectly regular
                    draw_rect(r, Color(0.0, 0.0, 0.0, 0.12), true)
                continue
            var base: Color = C_FLOOR_A.lerp(C_FLOOR_B, h)
            draw_rect(r, base, true)
            # seam: right + bottom edge, so tiles read as laid stone
            draw_line(Vector2(r.position.x + TILE, r.position.y), Vector2(r.position.x + TILE, r.position.y + TILE), C_SEAM, 1.0)
            draw_line(Vector2(r.position.x, r.position.y + TILE), Vector2(r.position.x + TILE, r.position.y + TILE), C_SEAM, 1.0)
            # a few cracked / chipped tiles
            if h > 0.90:
                var ox: float = r.position.x
                var oy: float = r.position.y
                draw_line(Vector2(ox + 8.0, oy + 6.0), Vector2(ox + TILE * 0.55, oy + TILE * 0.62), C_CRACK, 1.6)
                draw_line(Vector2(ox + TILE * 0.55, oy + TILE * 0.62), Vector2(ox + TILE - 10.0, oy + TILE - 8.0), C_CRACK, 1.6)
            elif h < 0.06:
                draw_rect(Rect2(r.position + Vector2(14.0, 18.0), Vector2(20.0, 12.0)), C_SEAM, true)


func _draw_rubble() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 991
    for i in range(140):
        var p := Vector2(rng.randf_range(-extent, extent), rng.randf_range(-extent, extent))
        var s: float = rng.randf_range(2.0, 4.5)
        draw_circle(p, s, C_RUBBLE)


func _draw_blocks() -> void:
    ## Sorted by y so a nearer block covers the one behind it, like a top-down set.
    var order: Array = blocks.duplicate()
    order.sort_custom(func(a, b): return a[0].position.y + a[0].size.y < b[0].position.y + b[0].size.y)
    for entry in order:
        var r: Rect2 = entry[0]
        var lift: float = 10.0            # how tall the block reads
        var shadow := Rect2(r.position + Vector2(7.0, 9.0), r.size)
        draw_rect(shadow, C_SHADOW, true)
        # side face
        var face := Rect2(r.position, r.size + Vector2(0.0, lift))
        draw_rect(face, C_WALL_FACE, true)
        draw_rect(face, C_WALL_LIP, false, 2.0)
        # top face: tiled stone when the block kit is present
        if _block_tex != null:
            draw_texture_rect(_block_tex, Rect2(r.position, r.size), true, BLOCK_TOP_TINT)
        else:
            draw_rect(Rect2(r.position + Vector2(0.0, 0.0), r.size), C_WALL_TOP, true)
        # lit edges: top + left, so light reads as coming from above-left
        draw_line(r.position, r.position + Vector2(r.size.x, 0.0), C_WALL_HI, 2.0)
        draw_line(r.position, r.position + Vector2(0.0, r.size.y), C_WALL_HI, 1.5)
        # a seam across the top so big blocks don't read as one grey slab
        var h: float = _hash2(int(r.position.x), int(r.position.y))
        if r.size.x > 70.0:
            var mx: float = r.position.x + r.size.x * (0.35 + 0.3 * h)
            draw_line(Vector2(mx, r.position.y + 3.0), Vector2(mx, r.position.y + r.size.y - 3.0), C_WALL_LIP, 1.0)


func _draw_vignette() -> void:
    ## Cheap radial-ish falloff: nested frames, brightest in the middle of the arena.
    var steps := 26
    for i in range(steps):
        var f: float = float(i) / float(steps)
        var inset: float = f * minf(260.0, extent * 0.24)
        var a: float = 0.011 * (1.0 - f)
        draw_rect(Rect2(-extent + inset, -extent + inset, (extent - inset) * 2.0, (extent - inset) * 2.0),
            Color(0.0, 0.0, 0.0, a), false, 26.0)
