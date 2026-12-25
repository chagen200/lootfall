extends Node2D
## Procedural "set dressing" for a LOOTFALL floor: stone tiles, cracks, rubble and
## chunky wall blocks with a top face, a highlight and a cast shadow. No art
## assets for the ground itself.
##
## THEMED (2026-12-23): the palette, the block layout profile (city grid, cliff
## massif, jungle thicket) and which 64px props grow out of the ground all come
## from Themes.gd. One renderer, six places. Every mark is hashed off the tile
## index, so the same floor always looks the same and a reshuffle costs one _draw().

const TILE := 64.0
const Themes := preload("res://scripts/Themes.gd")

## Art kit (Retro Diffusion): a 4-variant 32 px flagstone atlas and a 64 px tiling
## wall-block top. Both are drawn nearest-filtered under the pixel sprites; missing
## textures fall back to the flat theme fills so a headless gate and any art-less
## checkout still draw a floor.
const FLOOR_KIT_PATH := "res://assets/art/floor/floor_kit.png"
const BLOCK_TOP_PATH := "res://assets/art/floor/block_top.png"
const KIT_TILE := 32.0

var extent := 1100.0            # arena half-width; the game sets it per floor


## Theme counts are tuned for the old 1225 half-width. A bigger deck carries more
## dressing so an enlarged floor never reads as abandoned (area-weighted, capped).
func _density() -> float:
    return clampf(pow(extent / 1225.0, 1.2), 1.0, 3.0)
var depth := 1                  # floor number, 1-based: gates the chest tier
var theme_id := Themes.DEFAULT
var blocks: Array = []          # [Rect2, seed]
var props: Array = []           # [asset key, ground pos, scale]

var _seed_v := 1337
var _floor_tex: Texture2D
var _block_tex: Texture2D
var _floor_variants := 1
static var _prop_cache: Dictionary = {}


func _ready() -> void:
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    if ResourceLoader.exists(FLOOR_KIT_PATH):
        _floor_tex = load(FLOOR_KIT_PATH)
        if _floor_tex != null:
            _floor_variants = maxi(1, int(_floor_tex.get_width() / KIT_TILE))
    if ResourceLoader.exists(BLOCK_TOP_PATH):
        _block_tex = null if OS.has_environment("LF_NO_BLOCK") else load(BLOCK_TOP_PATH)
    if blocks.is_empty():
        roll(1337)


## The theme dictionary this floor is drawn from.
func th() -> Dictionary:
    return Themes.get_theme(theme_id)


## Switch the place and re-roll the layout that depends on it.
func apply_theme(id: String) -> void:
    theme_id = id
    roll(_seed_v)


## Rebuild the layout from a seed (floors with a shared seed look shared).
## The draw order of the RNG is deliberate: crypt's numbers reproduce the layout
## this renderer has always produced, so seeded floors outside the game are stable.
func roll(seed_v: int) -> void:
    _seed_v = seed_v
    var t := th()
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_v
    blocks.clear()
    props.clear()
    var count := int(float(int(t["blocks"])) * _density())
    var bw: Vector2 = t["block_w"]
    var bh: Vector2 = t["block_h"]
    var sx := float(t["spread_x"])
    var sy := float(t["spread_y"])
    var align := float(t["align"])
    var cluster := float(t["cluster"])
    # massif anchors: cliffs and city blocks grow around a few seeds, not evenly
    var anchors: Array = []
    if cluster > 0.0:
        var n_anchor: int = 2 + int(round(4.0 * cluster))
        for i in range(n_anchor):
            anchors.append(Vector2(
                rng.randf_range(-extent * sx * 0.8, extent * sx * 0.8),
                rng.randf_range(-extent * sy * 0.8, extent * sy * 0.8)))
    for i in range(count):
        var w := rng.randf_range(bw.x, bw.y)
        var h := rng.randf_range(bh.x, bh.y)
        var r := Rect2(Vector2(rng.randf_range(-extent * sx, extent * sx - w), rng.randf_range(-extent * sy, extent * sy - h)), Vector2(w, h))
        if align > 0.0 and rng.randf() < align:
            r.position = Vector2(round(r.position.x / TILE) * TILE, round(r.position.y / TILE) * TILE)
        if cluster > 0.0 and anchors.size() > 0 and rng.randf() < cluster:
            var a: Vector2 = anchors[rng.randi() % anchors.size()]
            r.position = a + Vector2(rng.randf_range(-170.0, 170.0), rng.randf_range(-130.0, 130.0))
        r.position.x = clampf(r.position.x, -extent * sx, extent * sx - r.size.x)
        r.position.y = clampf(r.position.y, -extent * sy, extent * sy - r.size.y)
        blocks.append([r, rng.randi()])
    var plist: Array = t["props"]
    var pn := int(float(int(t["prop_n"])) * _density())
    if not plist.is_empty():
        for i in range(pn):
            var nm := String(plist[rng.randi() % plist.size()])
            props.append([theme_id + "/" + nm,
                Vector2(rng.randf_range(-extent * sx, extent * sx), rng.randf_range(-extent * sy, extent * sy)),
                rng.randf_range(0.85, 1.15)])
    # one guaranteed wooden chest per floor: a promise of loot the hero can see
    # from the doorway, and the perfect place for a mimic to sit unnoticed
    # the chest tier rises with the floor: wood, then iron, then gold, with the
    # cursed violet crate as the rare deep-floor prize. Same silhouette every
    # time, so the tier is read off the material, not off a different shape.
    var tier := "chest_loot"
    var roll := rng.randf()
    if depth >= 6 and roll < 0.12:
        tier = "chest_cursed"
    elif depth >= 4 and roll < 0.45:
        tier = "chest_gold"
    elif depth >= 2 and roll < 0.55:
        tier = "chest_iron"
    props.append([tier,
        Vector2(rng.randf_range(-150.0, 150.0), rng.randf_range(-70.0, 90.0)), 1.0])
    queue_redraw()


func _hash2(x: int, y: int) -> float:
    var n: int = (x * 374761393 + y * 668265263) & 0x7fffffff
    n = (n ^ (n >> 13)) * 1274126177
    n = n ^ (n >> 16)
    return float(n & 0xffff) / 65535.0


func _draw() -> void:
    var t := th()
    _draw_tiles(t)
    _draw_grime(t)
    _draw_rubble(t)
    # props and blocks in one y-sorted pass, so a fern in front of a slab covers it
    var order: Array = []
    for entry in blocks:
        order.append([entry[0].position.y + entry[0].size.y, 0, entry])
    for entry in props:
        order.append([entry[1].y, 1, entry])
    order.sort_custom(func(a, b): return a[0] < b[0])
    for o in order:
        if int(o[1]) == 1:
            _draw_prop(o[2], t)
        else:
            _draw_block(o[2], t)
    _draw_vignette(t)
    # the outer edge of the arena, read as a wall band rather than a fence line
    var face: Color = t["wall_face"]
    var top: Color = t["wall_top"]
    draw_rect(Rect2(-extent, -extent, extent * 2.0, extent * 2.0), face, false, 26.0)
    draw_rect(Rect2(-extent, -extent, extent * 2.0, extent * 2.0), top, false, 8.0)
    draw_rect(Rect2(-extent, -extent, extent * 2.0, extent * 2.0), t["edge"], false, 1.5)


func _draw_tiles(t: Dictionary) -> void:
    var tint: Color = t["floor_tint"]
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
                    Color(tint.r * k, tint.g * k, tint.b * k, 1.0))
                if h > 0.975:
                    # occasional dark stain so the grid never reads as perfectly regular
                    draw_rect(r, Color(0.0, 0.0, 0.0, 0.12), true)
                continue
            var base: Color = (t["floor_a"] as Color).lerp(t["floor_b"], h)
            draw_rect(r, base, true)
            # seam: right + bottom edge, so tiles read as laid stone
            draw_line(Vector2(r.position.x + TILE, r.position.y), Vector2(r.position.x + TILE, r.position.y + TILE), t["seam"], 1.0)
            draw_line(Vector2(r.position.x, r.position.y + TILE), Vector2(r.position.x + TILE, r.position.y + TILE), t["seam"], 1.0)
            # a few cracked / chipped tiles
            if h > 0.90:
                var ox: float = r.position.x
                var oy: float = r.position.y
                draw_line(Vector2(ox + 8.0, oy + 6.0), Vector2(ox + TILE * 0.55, oy + TILE * 0.62), t["crack"], 1.6)
                draw_line(Vector2(ox + TILE * 0.55, oy + TILE * 0.62), Vector2(ox + TILE - 10.0, oy + TILE - 8.0), t["crack"], 1.6)
            elif h < 0.06:
                draw_rect(Rect2(r.position + Vector2(14.0, 18.0), Vector2(20.0, 12.0)), t["seam"], true)


## Ground litter: leaf fall, grit, slag chips. Count, size and colour are the
## theme's, so a desert floor is 55 grains and a jungle floor is 240 leaves.
## FLOOR GRIME - the layer that stops 2000 identical tiles reading as a texture stamp.
## Three passes, all hashed off the floor seed so a floor always looks like itself:
##   damp patches  wide, very low alpha ellipses - breaks the tile grid up at distance
##   grit          tiny 2-4px specks, dark and light - gives the eye something at 1:1
##   cracks        short jagged polylines - the only marks that read as *damage*
## Nothing here is a sprite, so it costs one _draw() on arrival and no VRAM.
func _draw_grime(t: Dictionary) -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = _seed_v * 7919 + 17
    var dark: Color = t["seam"]
    var stain_c: Color = t["crack"]
    var span := extent * 2.0
    # damp patches: big and soft, they do most of the work of killing the grid
    for i in range(34):
        var c := Vector2(rng.randf_range(-extent, extent), rng.randf_range(-extent, extent))
        var r: float = rng.randf_range(60.0, 150.0)
        var a: float = rng.randf_range(0.035, 0.075)
        var pts := PackedVector2Array()
        for k in range(10):
            var ang := TAU * float(k) / 10.0
            var rr: float = r * rng.randf_range(0.72, 1.0)
            pts.append(c + Vector2(cos(ang) * rr, sin(ang) * rr * 0.72))
        draw_colored_polygon(pts, Color(stain_c.r, stain_c.g, stain_c.b, a))
    # grit: 260 specks, half dark half pale, so the floor has tooth
    for i in range(260):
        var p := Vector2(rng.randf_range(-extent, extent), rng.randf_range(-extent, extent))
        var w: float = rng.randf_range(2.0, 4.5)
        var col: Color
        if rng.randf() < 0.45:
            col = Color(t["rubble"].r, t["rubble"].g, t["rubble"].b, rng.randf_range(0.10, 0.22))
        else:
            col = Color(dark.r, dark.g, dark.b, rng.randf_range(0.16, 0.34))
        draw_rect(Rect2(p, Vector2(w, w * rng.randf_range(0.6, 1.0))), col)
    # cracks: walk a line, kink it, no two the same
    for i in range(13):
        var p := Vector2(rng.randf_range(-extent, extent), rng.randf_range(-extent, extent))
        var dir := Vector2.from_angle(rng.randf_range(0.0, TAU))
        var col := Color(dark.r, dark.g, dark.b, rng.randf_range(0.30, 0.55))
        var steps: int = rng.randi_range(5, 11)
        for s in range(steps):
            var step := dir * rng.randf_range(9.0, 22.0)
            var nxt := p + step
            draw_line(p, nxt, col, rng.randf_range(1.0, 2.0))
            p = nxt
            dir = dir.rotated(rng.randf_range(-0.6, 0.6))
    pass


func _draw_rubble(t: Dictionary) -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 991
    var rs: Vector2 = t["rubble_size"]
    var col: Color = t["rubble"]
    for i in range(int(float(int(t["rubble_n"])) * _density())):
        var p := Vector2(rng.randf_range(-extent, extent), rng.randf_range(-extent, extent))
        var s: float = rng.randf_range(rs.x, rs.y)
        draw_circle(p, s, col)


func _prop_tex(key: String) -> Texture2D:
    if _prop_cache.has(key):
        return _prop_cache[key]
    var tex: Texture2D = null
    var path: String = "res://assets/sprites/props/" + key + ".png"
    if ResourceLoader.exists(path):
        tex = load(path)
    _prop_cache[key] = tex
    return tex


## A 64px prop sprite anchored on its ground point, with its own contact shadow.
func _draw_prop(entry: Array, t: Dictionary) -> void:
    var tex: Texture2D = _prop_tex(String(entry[0]))
    if tex == null:
        return                       # art not cut yet: the theme still renders
    var at: Vector2 = entry[1]
    var key := String(entry[0])
    if key.begins_with("chest_"):
        # a chest is a promise: it gets a soft pool of light so the eye finds it
        # from across the room (and so a disguised mimic invites the same greed).
        # The pool is tinted by tier so gold reads rich and cursed reads wrong.
        var pool := Color(1.0, 0.82, 0.40, 0.10)
        if key == "chest_gold":
            pool = Color(1.0, 0.86, 0.35, 0.14)
        elif key == "chest_iron":
            pool = Color(0.72, 0.82, 0.95, 0.09)
        elif key == "chest_cursed":
            pool = Color(0.80, 0.35, 1.0, 0.13)
        draw_circle(at + Vector2(0, -2), 26.0, Color(0.95, 0.74, 0.30, 0.10))
        draw_circle(at + Vector2(0, -2), 15.0, Color(pool.r, pool.g, pool.b, pool.a))
    var s: float = float(entry[2])
    # anchor on the VISIBLE art edge, not the 64px cell: the cells carry 2-20px of
    # empty padding under the sprite (20px on every chest), which left props and
    # chests hovering over their own shadow. SpriteSheets.prop_art measures it and
    # draw_prop_grounded lands the art bottom on `at` with a contact shadow.
    # shadow first, then the sprite on top of it
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
    var art: Rect2 = SpriteSheets.prop_art(tex, key)
    var k: float = (64.0 * s) / float(tex.get_height())
    Ground.contact(self, art.size.x * k * 0.52, 0.42, 0.52, at)
    # NOTE: draw_texture_rect() on imported 64px prop textures can paint a flat
    # white block in Godot 4.8. draw_prop_grounded scales the draw transform and
    # uses draw_texture() - and lands the art's visible bottom on `at`.
    SpriteSheets.draw_prop_grounded(self, at, s, tex, key, false)


func _draw_block(entry: Array, t: Dictionary) -> void:
    var r: Rect2 = entry[0]
    var lift: float = 10.0            # how tall the block reads
    var shadow_col: Color = t["shadow"]
    # soft cast shadow: a few grows of the same slab, faint outward, so the block
    # sits in the room instead of being dropped onto it with a hard grey square
    Ground.slab(self, r, shadow_col, Vector2(6.0, 8.0))
    Ground.ao_band(self, r, 0.13, 11.0)
    # side face
    var face := Rect2(r.position, r.size + Vector2(0.0, lift))
    draw_rect(face, t["wall_face"], true)
    var lip: Color = t["wall_lip"]
    lip.a = 0.85
    draw_rect(face, lip, false, 1.5)
    # top face: tiled stone when the block kit is present
    _draw_stone_face(r, t)
    # lit edges: top + left, so light reads as coming from above-left. Kept thin and
    # half-lit — a full-strength rim on every block turned the floor into neon crates.
    var hi: Color = t["wall_hi"]
    hi.a = 0.55
    draw_line(r.position, r.position + Vector2(r.size.x, 0.0), hi, 1.0)
    draw_line(r.position, r.position + Vector2(0.0, r.size.y), hi, 1.0)
    # a seam across the top so big blocks don't read as one grey slab
    var h: float = _hash2(int(r.position.x), int(r.position.y))
    if r.size.x > 70.0:
        var mx: float = r.position.x + r.size.x * (0.35 + 0.3 * h)
        draw_line(Vector2(mx, r.position.y + 3.0), Vector2(mx, r.position.y + r.size.y - 3.0), t["wall_lip"], 1.0)


## Flat-colour block tops read as grey UI boxes next to a textured floor, which is the
## single loudest "prototype" tell in a top-down room. When the theme has no block kit
## we lay actual courses of stone by hand: jittered per-stone tone, grout on both axes,
## the odd chipped corner. Same masonry language as the floor, zero extra art.
func _draw_stone_face(r: Rect2, t: Dictionary) -> void:
    var top: Color = t["wall_top"]
    var lip: Color = t["wall_lip"]
    if _block_tex != null:
        ## Block tops sat ~40% brighter than the floor, so every pillar read as a lit
        ## slab floating over the room. Pulled down so height comes from the side face
        ## and the cast shadow instead of a value jump.
        var bt: Color = t["block_tint"]
        bt = Color(bt.r * 0.84, bt.g * 0.84, bt.b * 0.86)
        draw_texture_rect(_block_tex, Rect2(r.position, r.size), true, bt)
        top = bt
    else:
        draw_rect(r, top, true)
    var course_h := 17.0
    var y := r.position.y
    var row := 0
    while y < r.position.y + r.size.y - 1.0:
        var hh: float = minf(course_h, r.position.y + r.size.y - y)
        # alternate courses are offset like real bond work
        var x: float = r.position.x + (9.0 if row % 2 == 1 else 0.0) - 9.0
        while x < r.position.x + r.size.x - 0.5:
            var w: float = 20.0 + 14.0 * _hash2(int(x * 3.0 + 7.0), int(y * 5.0 + 3.0))
            var sx: float = maxf(x, r.position.x)
            var sw: float = minf(w, r.position.x + r.size.x - sx)
            if sw > 1.0:
                var hv: float = _hash2(int(sx * 2.0 + 11.0), int(y * 2.0 + 17.0))
                var k: float = 0.86 + 0.28 * hv
                var solid := 1.0 if _block_tex == null else 0.34
                draw_rect(Rect2(sx, y, sw, hh), Color(top.r * k, top.g * k, top.b * k, solid), true)
                # grout: a dark joint on the left and the bottom of every stone
                draw_line(Vector2(sx, y), Vector2(sx, y + hh), Color(lip.r, lip.g, lip.b, 0.30), 1.0)
                # a chipped corner on the occasional stone
                if hv > 0.94 and sw > 12.0:
                    draw_rect(Rect2(sx + sw - 6.0, y + hh - 5.0, 5.0, 4.0), Color(0, 0, 0, 0.20), true)
            x += w
        draw_line(Vector2(r.position.x, y + hh - 0.5), Vector2(r.position.x + r.size.x, y + hh - 0.5),
            Color(lip.r, lip.g, lip.b, 0.34), 1.0)
        y += course_h
        row += 1


func _draw_vignette(t: Dictionary) -> void:
    ## Cheap radial-ish falloff: nested frames, brightest in the middle of the arena.
    var vig: Color = t["vignette"]
    var steps := 26
    for i in range(steps):
        var f: float = float(i) / float(steps)
        var inset: float = f * minf(340.0, extent * 0.30)
        var a: float = 0.024 * (1.0 - f)
        draw_rect(Rect2(-extent + inset, -extent + inset, (extent - inset) * 2.0, (extent - inset) * 2.0),
            Color(vig.r, vig.g, vig.b, a), false, 26.0)
