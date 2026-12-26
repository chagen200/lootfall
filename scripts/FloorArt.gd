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
## QA LIGHT PREVIEW (no effect unless the env is set): LF_FLOOR_TINT=r,g,b and
## LF_WALL_K=<0..2> retint the floor and the wall mass so a lighting look can be
## compared shot for shot without a theme edit.
var _floor_tint_ov := Color(0.0, 0.0, 0.0, 0.0)
var _wall_k := 1.0

static var _prop_cache: Dictionary = {}

## POCKETS AND ARENAS (Chase, 2026-12-25: "more closed-in areas, maze-like, and big
## open areas for big battles"). The deck is a coarse grid of lanes. A spanning tree
## guarantees every lane reaches every other lane; plazas are then opened for the big
## fights, extra lanes are knocked through so the walls read as pockets rather than a
## labyrinth, and the drop stays open. The walls are REAL: one static body carries every
## block. Bodies hit walls (layer 2) and pass through each other (layer 1).
const CELL := 320.0            # one lane: 5 tiles wide, roomy enough to fight in
const WALL_LAYER := 2         # physics layer of the walls; bodies mask ONLY this layer
const WALL_LOOK := 84.0       # how far ahead a body checks for a wall before steering
const KEEP_PAD := 130.0       # how far a wall must stay from a keep-out point
var keep_out: Array = []      # points that must stay open: the drop, the house, every stair
var _grid_n := 0
var _grid_x0 := 0.0
var _lanes: Dictionary = {}   # lane_key -> true when the edge between two cells is open
var _wall_body: StaticBody2D


func _ready() -> void:
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    if OS.has_environment("LF_FLOOR_TINT"):
        var p := String(OS.get_environment("LF_FLOOR_TINT")).split(",")
        if p.size() >= 3:
            _floor_tint_ov = Color(float(p[0]), float(p[1]), float(p[2]), 1.0)
    if OS.has_environment("LF_WALL_K"):
        _wall_k = clampf(float(OS.get_environment("LF_WALL_K")), 0.05, 2.0)
    add_to_group("floor_art")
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
    var sx := float(t["spread_x"])
    var sy := float(t["spread_y"])
    _roll_walls(rng, t)
    var plist: Array = t["props"]
    var pn := int(float(int(t["prop_n"])) * _density())
    if not plist.is_empty():
        for i in range(pn):
            var nm := String(plist[rng.randi() % plist.size()])
            props.append([theme_id + "/" + nm,
                clear_of_walls(Vector2(rng.randf_range(-extent * sx, extent * sx), rng.randf_range(-extent * sy, extent * sy))),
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


## Build the wall grid for this deck. Seeded, so the same seed is the same floor.
func _roll_walls(rng: RandomNumberGenerator, t: Dictionary) -> void:
    var bw: Vector2 = t["block_w"]
    var ww: float = clampf(float(bw.x), 40.0, 120.0)
    var cluster := float(t["cluster"])
    _grid_n = maxi(3, int(floor(extent * 2.0 / CELL)))
    _grid_x0 = -float(_grid_n) * CELL * 0.5
    _lanes.clear()
    var n := _grid_n
    # 1. spanning tree: every lane is reachable from the drop
    var visited := {}
    var stack: Array = [cell_of_pos(Vector2.ZERO)]
    visited[stack[0]] = true
    var dirs := [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]
    while not stack.is_empty():
        var cur: Vector2 = stack.back()
        var opts: Array = []
        for d in dirs:
            var nxt: Vector2 = cur + d
            if nxt.x < 0 or nxt.y < 0 or nxt.x >= n or nxt.y >= n or visited.has(nxt):
                continue
            opts.append(nxt)
        if opts.is_empty():
            stack.pop_back()
            continue
        var pick: Vector2 = opts[rng.randi() % opts.size()]
        visited[pick] = true
        set_lane(cur, pick, true)
        stack.append(pick)
    # 2. plazas: wide-open rooms for the big fights (more of them in clustered themes)
    var plazas: int = 2 + int(round(2.0 * cluster))
    var pr: int = 2 if n >= 13 else 1
    for i in range(plazas):
        var cx := rng.randi_range(pr, n - 1 - pr)
        var cy := rng.randi_range(pr, n - 1 - pr)
        for x in range(cx - pr, cx + pr):
            for y in range(cy - pr, cy + pr):
                set_lane(Vector2(x, y), Vector2(x + 1, y), true)
                set_lane(Vector2(x, y), Vector2(x, y + 1), true)
    # 3. pockets: knock extra lanes through so walls cluster into rooms, not corridors
    var extra := 0.14 + 0.18 * cluster
    for x in range(n - 1):
        for y in range(n):
            if rng.randf() < extra:
                set_lane(Vector2(x, y), Vector2(x + 1, y), true)
    for x in range(n):
        for y in range(n - 1):
            if rng.randf() < extra:
                set_lane(Vector2(x, y), Vector2(x, y + 1), true)
    # 4. the drop and the lanes around it always stand open
    var sc: Vector2 = cell_of_pos(Vector2.ZERO)
    for x in range(maxi(0, int(sc.x) - 1), mini(n, int(sc.x) + 2)):
        for y in range(maxi(0, int(sc.y) - 1), mini(n, int(sc.y) + 2)):
            set_lane(Vector2(x, y), Vector2(x + 1, y), true)
            set_lane(Vector2(x, y), Vector2(x, y + 1), true)
    # 5. ruin gaps: a few walls are broken, so no pocket is a dead-end trap
    for x in range(n - 1):
        for y in range(n):
            if rng.randf() < 0.05:
                set_lane(Vector2(x, y), Vector2(x + 1, y), true)
    for x in range(n):
        for y in range(n - 1):
            if rng.randf() < 0.05:
                set_lane(Vector2(x, y), Vector2(x, y + 1), true)
    # 6. closed edges become walls; collinear neighbours merge into one long block
    blocks.clear()
    for x in range(n - 1):
        var run := 0
        for y in range(n + 1):
            var closed: bool = y < n and not lane_open(Vector2(x, y), Vector2(x + 1, y))
            if closed:
                run += 1
            elif run > 0:
                blocks.append([Rect2(_grid_x0 + float(x + 1) * CELL - ww * 0.5,
                    _grid_x0 + float(y - run) * CELL, ww, float(run) * CELL), rng.randi()])
                run = 0
    for y in range(n - 1):
        var hrun := 0
        for x in range(n + 1):
            var hclosed: bool = x < n and not lane_open(Vector2(x, y), Vector2(x, y + 1))
            if hclosed:
                hrun += 1
            elif hrun > 0:
                blocks.append([Rect2(_grid_x0 + float(x - hrun) * CELL,
                    _grid_x0 + float(y + 1) * CELL - ww * 0.5, float(hrun) * CELL, ww), rng.randi()])
                hrun = 0
    # 7. keep-outs: the drop, the house and every stair are never walled in
    for i in range(blocks.size() - 1, -1, -1):
        var rg: Rect2 = (blocks[i][0] as Rect2).grow(KEEP_PAD)
        for kp in keep_out:
            if rg.has_point(kp):
                blocks.remove_at(i)
                break
    rebuild_wall_body()


func set_lane(a: Vector2, b: Vector2, open: bool) -> void:
    if a.x == b.x:
        var y0: int = mini(int(a.y), int(b.y))
        _lanes["%d,%d,B" % [int(a.x), y0]] = open
    else:
        var x0: int = mini(int(a.x), int(b.x))
        _lanes["%d,%d,R" % [x0, int(a.y)]] = open


func lane_open(a: Vector2, b: Vector2) -> bool:
    if a.x == b.x:
        return bool(_lanes.get("%d,%d,B" % [int(a.x), mini(int(a.y), int(b.y))], false))
    return bool(_lanes.get("%d,%d,R" % [mini(int(a.x), int(b.x)), int(a.y)], false))


func cell_of_pos(p: Vector2) -> Vector2:
    var cx := clampi(int(floor((p.x - _grid_x0) / CELL)), 0, _grid_n - 1)
    var cy := clampi(int(floor((p.y - _grid_x0) / CELL)), 0, _grid_n - 1)
    return Vector2(cx, cy)


func cell_centre(c: Vector2) -> Vector2:
    return Vector2(_grid_x0 + (c.x + 0.5) * CELL, _grid_x0 + (c.y + 0.5) * CELL)


## Everything a connectivity test needs: grid size, open lanes and the drop's cell.
func grid_report() -> Dictionary:
    return {"n": _grid_n, "lanes": _lanes.duplicate(), "from": cell_of_pos(Vector2.ZERO)}


## Breadth-first walk of the open lanes: does every cell of the grid reach `from`?
static func lanes_connected(n: int, lanes: Dictionary, from: Vector2) -> bool:
    var seen := {from: true}
    var queue: Array = [from]
    var dirs := [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]
    while not queue.is_empty():
        var cur: Vector2 = queue.pop_front()
        for d in dirs:
            var nxt: Vector2 = cur + d
            if nxt.x < 0 or nxt.y < 0 or nxt.x >= n or nxt.y >= n or seen.has(nxt):
                continue
            var a: Vector2 = cur
            var b: Vector2 = nxt
            var key: String = ""
            if a.x == b.x:
                key = "%d,%d,B" % [int(a.x), mini(int(a.y), int(b.y))]
            else:
                key = "%d,%d,R" % [mini(int(a.x), int(b.x)), int(a.y)]
            if not bool(lanes.get(key, false)):
                continue
            seen[nxt] = true
            queue.append(nxt)
    return seen.size() == n * n


func rebuild_wall_body() -> void:
    if is_instance_valid(_wall_body):
        _wall_body.queue_free()
    _wall_body = null
    if blocks.is_empty():
        return
    var body := StaticBody2D.new()
    body.name = "Walls"
    body.collision_layer = WALL_LAYER
    body.collision_mask = 0
    for entry in blocks:
        var r: Rect2 = entry[0]
        var cs := CollisionShape2D.new()
        var shape := RectangleShape2D.new()
        shape.size = r.size
        cs.shape = shape
        cs.position = r.get_center()
        body.add_child(cs)
    add_child(body)
    _wall_body = body


## Is this point inside a wall (grown by `pad`)? Bodies and spawn points ask this.
func point_in_wall(p: Vector2, pad := 0.0) -> bool:
    for entry in blocks:
        if (entry[0] as Rect2).grow(pad).has_point(p):
            return true
    return false


## A point that may sit in a wall is moved to the nearest open lane centre.
func clear_of_walls(p: Vector2) -> Vector2:
    if not point_in_wall(p, 22.0):
        return p
    var best := p
    var best_d := INF
    var c := cell_of_pos(p)
    for dy in range(-1, 2):
        for dx in range(-1, 2):
            var q: Vector2 = c + Vector2(dx, dy)
            if q.x < 0 or q.y < 0 or q.x >= _grid_n or q.y >= _grid_n:
                continue
            var centre: Vector2 = cell_centre(q)
            if point_in_wall(centre):
                continue
            var dist := centre.distance_to(p)
            if dist < best_d:
                best_d = dist
                best = centre
    return best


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


## Wall colour scaled by the QA knob; alpha untouched (a scaled alpha fades walls).
func _sh(c: Color) -> Color:
    return Color(c.r * _wall_k, c.g * _wall_k, c.b * _wall_k, c.a)


func _draw_tiles(t: Dictionary) -> void:
    var tint: Color = t["floor_tint"]
    if _floor_tint_ov.a > 0.0:
        tint = _floor_tint_ov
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
    draw_rect(face, _sh(t["wall_face"]), true)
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
    var top: Color = _sh(t["wall_top"])
    var lip: Color = t["wall_lip"]
    if _block_tex != null:
        ## Block tops sat ~40% brighter than the floor, so every pillar read as a lit
        ## slab floating over the room. Pulled down so height comes from the side face
        ## and the cast shadow instead of a value jump.
        var bt: Color = t["block_tint"]
        bt = _sh(Color(bt.r * 0.84, bt.g * 0.84, bt.b * 0.86))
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
