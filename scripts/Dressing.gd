extends Node2D
## The living layer of a LOOTFALL floor: wall torches with real flicker, floor
## props (bones, barrels, puddles, crystals, grates, racks, skulls) and drifting
## dust motes. No art assets - every mark is code-drawn and hashed off the floor
## seed, so the same floor always looks the same and a reshuffle costs one
## relayout(). Nothing is ever placed inside a keep-out (spawn ring, stairs,
## safehouse door), so the dressing never blocks a run.

const TAU_FULL := TAU

var extent := 1100.0            # arena half-width, set by the game per floor
var seed_v := 1337

var torches: Array = []         # {pos, phase, warm}
var props: Array = []           # {kind, pos, s, seed}
var motes: Array = []           # {base, phase, speed, r}

var _acc := 0.0                 # redraw throttle: flicker at ~30fps, not 144

const PROP_KINDS := ["bones", "barrel", "puddle", "crystal", "grate", "rack", "skull"]

## Sprite kit for the floor props (Retro Diffusion, assets/art/floor/props): one 64 px
## sprite per kind, drawn at PROPS_SCALE[kind] under the live dressing. A kind with no
## sprite (puddle) or a missing file keeps the code-drawn fallback below.
const PROP_TEX := {
    "bones": "res://assets/art/floor/props/bones.png",
    "barrel": "res://assets/art/floor/props/barrel.png",
    "crystal": "res://assets/art/floor/props/crystal.png",
    "grate": "res://assets/art/floor/props/grate.png",
    "rack": "res://assets/art/floor/props/rack.png",
    "skull": "res://assets/art/floor/props/skull.png",
}
const PROP_SCALE := {"bones": 0.46, "barrel": 0.50, "crystal": 0.52, "grate": 0.44, "rack": 0.54, "skull": 0.40}
var _prop_tex := {}


func _ready() -> void:
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    _ready_air()
    for kind in PROP_TEX:
        if ResourceLoader.exists(PROP_TEX[kind]):
            var tx: Texture2D = load(PROP_TEX[kind])
            if tx != null:
                _prop_tex[kind] = tx

## Pure layout math, static so the headless harness can assert it without a scene.
## keepouts: Vector2 positions props must stay clear of (spawn ring, exits, house).
static func layout(seed_in: int, ext: float, keepouts: Array) -> Dictionary:
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_in
    var out := {"torches": [] as Array, "props": [] as Array, "motes": [] as Array}
    # --- wall torches: evenly spaced around the perimeter band, jittered so the
    #     rhythm reads as installed, not stamped
    var n_t: int = clampi(int(ext / 150.0), 6, 16)
    for i in range(n_t):
        var ang: float = (float(i) / float(n_t)) * TAU_FULL + rng.randf_range(-0.12, 0.12)
        out["torches"].append({
            "pos": Vector2(cos(ang), sin(ang)) * (ext - 20.0),
            "phase": rng.randf() * TAU_FULL,
            "warm": rng.randf(),
        })
    # --- floor props: rejection-sampled clear of every keep-out
    var n_p: int = clampi(int(ext * ext / 26000.0), 18, 60)
    var guard := 0
    while (out["props"] as Array).size() < n_p and guard < n_p * 40:
        guard += 1
        var p := Vector2(rng.randf_range(-ext + 90.0, ext - 90.0), rng.randf_range(-ext + 90.0, ext - 90.0))
        var bad := false
        for k in keepouts:
            if p.distance_to(k) < 110.0:
                bad = true
                break
        if bad:
            continue
        out["props"].append({
            "kind": PROP_KINDS[rng.randi_range(0, PROP_KINDS.size() - 1)],
            "pos": p,
            "s": rng.randf_range(0.75, 1.35),
            "seed": rng.randi(),
        })
    # --- dust: the air itself should move
    for i in range(46):
        out["motes"].append({
            "base": Vector2(rng.randf_range(-ext, ext), rng.randf_range(-ext, ext)),
            "phase": rng.randf() * TAU_FULL,
            "speed": rng.randf_range(0.5, 1.6),
            "r": rng.randf_range(1.0, 2.6),
        })
    return out


func relayout(seed_in: int, ext: float, keepouts: Array) -> void:
    seed_v = seed_in
    extent = ext
    var l := layout(seed_in, ext, keepouts)
    torches = l["torches"]
    props = l["props"]
    motes = l["motes"]
    queue_redraw()
    if air != null:
        air.queue_redraw()


## Animated half of the layer. Props and puddles never change once laid out, so they
## are re-emitted only on relayout in the parent; only fire and dust pay per-frame
## cost. Splitting the two halves took the layer from ~2.3 ms to ~0.8 ms a frame.
class Air extends Node2D:
    var host = null
    var _acc := 0.0

    func _process(delta: float) -> void:
        if host == null or not GameState.setting("dressing"):
            return
        _acc += delta
        if _acc >= 0.033:
            _acc = 0.0
            queue_redraw()

    func _draw() -> void:
        if host == null or not GameState.setting("dressing"):
            return
        var t := float(Time.get_ticks_msec())
        _draw_crystals(t)
        _draw_torches(t)
        _draw_motes(t)

    func _draw_crystals(t: float) -> void:
        for p in host.props:
            if String(p["kind"]) != "crystal":
                continue
            var c: Vector2 = p["pos"]
            var s: float = p["s"]
            var h: float = float(p["seed"] % 1000) / 1000.0
            var pulse: float = 0.55 + 0.30 * sin(t / 640.0 + h * TAU)
            var cc := Color(0.45, 0.85, 0.95) if h > 0.5 else Color(0.75, 0.55, 0.95)
            draw_circle(c, 15.0 * s, Color(cc.r, cc.g, cc.b, 0.07 * pulse))
            var tip := c + Vector2(0, -13.0 * s)
            draw_colored_polygon(PackedVector2Array([
                c + Vector2(-6.0 * s, 6.0 * s), c + Vector2(6.0 * s, 6.0 * s), tip,
            ]), Color(cc.r, cc.g, cc.b, 0.85))
            draw_colored_polygon(PackedVector2Array([
                c + Vector2(-6.0 * s, 6.0 * s), tip, c + Vector2(-1.0 * s, -2.0 * s),
            ]), Color(cc.r * 0.7, cc.g * 0.7, cc.b * 0.7, 0.9))
            draw_circle(c + Vector2(0, -4.0 * s), 2.0 * s, Color(1, 1, 1, 0.5 * pulse))

    func _draw_torches(t: float) -> void:
        for tor in host.torches:
            var c: Vector2 = tor["pos"]
            var ph: float = tor["phase"]
            var warm: float = tor["warm"]
            # two sine bands at coprime-ish periods read as fire, not as a blink
            var fl: float = 1.0 + 0.22 * sin(t / 83.0 + ph) + 0.14 * sin(t / 41.0 + ph * 2.7)
            var inward := -c.normalized()
            var base := c + inward * 6.0
            draw_rect(Rect2(base - Vector2(2.5, 2.5), Vector2(5, 9)), Color(0.13, 0.12, 0.13, 1.0), true)
            # light pool on the floor - the reason torches exist
            var pool := Color(1.0, 0.72 + 0.10 * warm, 0.38, 0.055 * fl)
            draw_circle(c + inward * 26.0, 64.0, pool)
            draw_circle(c + inward * 20.0, 34.0, Color(1.0, 0.76, 0.42, 0.07 * fl))
            var sway := Vector2(2.2 * sin(t / 97.0 + ph * 1.7), 0.0)
            draw_circle(base + Vector2(0, -6.0) + sway * 0.4, 6.5 * fl, Color(0.95, 0.45, 0.12, 0.85))
            draw_circle(base + Vector2(0, -8.0) + sway * 0.7, 4.6 * fl, Color(1.0, 0.68, 0.20, 0.95))
            draw_circle(base + Vector2(0, -9.5) + sway, 2.6 * fl, Color(1.0, 0.90, 0.55, 1.0))
            var ek: float = fmod(t / 1400.0 + ph, 1.0)
            if ek < 0.5:
                draw_circle(base + Vector2(3.0 * sin(ek * 12.0), -12.0 - 16.0 * ek),
                    1.4 * (1.0 - ek * 2.0), Color(1.0, 0.62, 0.25, 0.8 * (1.0 - ek * 2.0)))

    func _draw_motes(t: float) -> void:
        for m in host.motes:
            var b: Vector2 = m["base"]
            var ph: float = m["phase"]
            var sp: float = m["speed"]
            var p := b + Vector2(16.0 * sin(t / 2600.0 * sp + ph), 11.0 * cos(t / 3100.0 * sp + ph * 1.3))
            var a: float = 0.05 + 0.07 * (0.5 + 0.5 * sin(t / 900.0 + ph * 3.0))
            draw_circle(p, m["r"], Color(0.85, 0.82, 0.72, a))


var air: Node2D = null


func _ready_air() -> void:
    if air != null:
        return
    air = Air.new()
    air.host = self
    air.name = "Air"
    add_child(air)


func _draw() -> void:
    if not GameState.setting("dressing"):
        return
    _draw_puddles(0.0)
    _draw_props(0.0)


## Flat decals first so everything standing reads on top of them.
func _draw_puddles(_t: float) -> void:
    for p in props:
        if String(p["kind"]) != "puddle":
            continue
        var c: Vector2 = p["pos"]
        var s: float = p["s"]
        ## A wet rim under the body of the pool: without it a dark decal on dark
        ## stone reads as a hole in the floor, which is the one thing a puddle must
        ## never be mistaken for. (Seen on floor 6, 2026-12-23.)
        draw_circle(c + Vector2(0, 3), 18.0 * s, Color(0.16, 0.15, 0.17, 0.30))
        draw_circle(c + Vector2(-9.0 * s, 5.0 * s), 10.5 * s, Color(0.16, 0.15, 0.17, 0.26))
        draw_circle(c + Vector2(10.0 * s, -2.0 * s), 9.5 * s, Color(0.16, 0.15, 0.17, 0.26))
        draw_circle(c + Vector2(0, 2), 16.0 * s, Color(0.05, 0.06, 0.09, 0.55))
        draw_circle(c + Vector2(-9.0 * s, 4.0 * s), 9.0 * s, Color(0.05, 0.06, 0.09, 0.5))
        draw_circle(c + Vector2(10.0 * s, -3.0 * s), 8.0 * s, Color(0.05, 0.06, 0.09, 0.5))
        # a cold sheen so it reads as liquid, not a stain
        draw_arc(c + Vector2(-3.0 * s, -2.0 * s), 10.0 * s, -2.4, -1.2, 10, Color(0.42, 0.50, 0.64, 0.26), 1.8)
        draw_arc(c + Vector2(1.0 * s, 0.0), 6.5 * s, -0.6, 0.5, 8, Color(0.42, 0.50, 0.64, 0.16), 1.4)


func _draw_props(t: float) -> void:
    for p in props:
        var kind := String(p["kind"])
        if kind == "crystal":
            continue  # pulses, so it lives with the animated half
        var c: Vector2 = p["pos"]
        var s: float = p["s"]
        var h: float = float(p["seed"] % 1000) / 1000.0
        if _prop_tex.has(kind):
            var tx: Texture2D = _prop_tex[kind]
            var sc: float = s * float(PROP_SCALE.get(kind, 0.5))
            var sz := Vector2(64.0, 64.0) * sc
            # a soft contact shadow so the prop sits ON the stone instead of floating
            draw_circle(c + Vector2(0.0, sz.y * 0.26), sz.x * 0.30, Color(0.0, 0.0, 0.0, 0.32))
            draw_texture_rect(tx, Rect2(c - sz * 0.5, sz), false)
            continue
        match kind:
            "bones":
                var a := h * TAU_FULL
                var dir := Vector2(cos(a), sin(a))
                var perp := Vector2(-dir.y, dir.x)
                var col := Color(0.62, 0.60, 0.52, 0.75)
                draw_line(c - dir * 9.0 * s, c + dir * 9.0 * s, col, 2.2 * s)
                draw_circle(c - dir * 9.0 * s + perp * 2.0, 2.4 * s, col)
                draw_circle(c - dir * 9.0 * s - perp * 2.0, 2.4 * s, col)
                draw_circle(c + dir * 9.0 * s + perp * 2.0, 2.4 * s, col)
                draw_circle(c + dir * 9.0 * s - perp * 2.0, 2.4 * s, col)
                if h > 0.5:
                    # a second bone crossed over the first
                    draw_line(c - perp * 7.0 * s, c + perp * 7.0 * s, col.darkened(0.15), 2.0 * s)
            "barrel":
                draw_circle(c + Vector2(3.0, 4.0), 11.0 * s, Color(0, 0, 0, 0.35))
                draw_circle(c, 11.0 * s, Color(0.30, 0.22, 0.15, 1.0))
                draw_circle(c, 8.5 * s, Color(0.40, 0.30, 0.20, 1.0))
                for st in range(4):
                    var sa: float = h * TAU_FULL + float(st) * (TAU_FULL / 4.0)
                    draw_line(c + Vector2(cos(sa), sin(sa)) * 3.0 * s,
                        c + Vector2(cos(sa), sin(sa)) * 10.5 * s, Color(0.24, 0.17, 0.11, 0.9), 1.2)
                draw_arc(c, 10.0 * s, 0.0, TAU_FULL, 16, Color(0.16, 0.16, 0.18, 0.9), 1.4)
            "crystal":
                var pulse: float = 0.55 + 0.30 * sin(t / 640.0 + h * TAU_FULL)
                var cc := Color(0.45, 0.85, 0.95) if h > 0.5 else Color(0.75, 0.55, 0.95)
                draw_circle(c, 15.0 * s, Color(cc.r, cc.g, cc.b, 0.07 * pulse))
                var tip := c + Vector2(0, -13.0 * s)
                draw_colored_polygon(PackedVector2Array([
                    c + Vector2(-6.0 * s, 6.0 * s), c + Vector2(6.0 * s, 6.0 * s), tip,
                ]), Color(cc.r, cc.g, cc.b, 0.85))
                draw_colored_polygon(PackedVector2Array([
                    c + Vector2(-6.0 * s, 6.0 * s), tip, c + Vector2(-1.0 * s, -2.0 * s),
                ]), Color(cc.r * 0.7, cc.g * 0.7, cc.b * 0.7, 0.9))
                draw_circle(c + Vector2(0, -4.0 * s), 2.0 * s, Color(1, 1, 1, 0.5 * pulse))
            "grate":
                draw_rect(Rect2(c - Vector2(10, 10) * s, Vector2(20, 20) * s), Color(0.09, 0.09, 0.11, 0.9), true)
                for g in range(4):
                    var gy: float = c.y + (-7.5 + float(g) * 5.0) * s
                    draw_line(Vector2(c.x - 8.0 * s, gy), Vector2(c.x + 8.0 * s, gy), Color(0.22, 0.23, 0.27, 0.9), 1.4)
            "rack":
                # a weapon rack: two posts, a crossbar, and something leaning on it
                var wood := Color(0.28, 0.21, 0.14, 1.0)
                draw_rect(Rect2(c + Vector2(-10, -2) * s, Vector2(3, 14) * s), wood, true)
                draw_rect(Rect2(c + Vector2(7, -2) * s, Vector2(3, 14) * s), wood, true)
                draw_rect(Rect2(c + Vector2(-10, -4) * s, Vector2(20, 3) * s), wood, true)
                draw_line(c + Vector2(-6, 10) * s, c + Vector2(2, -12) * s, Color(0.55, 0.57, 0.62, 0.9), 2.0)
                draw_line(c + Vector2(4, 10) * s, c + Vector2(-1, -10) * s, Color(0.42, 0.34, 0.24, 0.9), 2.4)
            "skull":
                draw_circle(c + Vector2(2.0, 3.0), 6.5 * s, Color(0, 0, 0, 0.30))
                draw_circle(c, 6.0 * s, Color(0.66, 0.64, 0.56, 0.9))
                draw_rect(Rect2(c + Vector2(-3.5, 4.0) * s, Vector2(7, 3.5) * s), Color(0.60, 0.58, 0.50, 0.9), true)
                draw_circle(c + Vector2(-2.2, -0.5) * s, 1.5 * s, Color(0.10, 0.09, 0.09, 1.0))
                draw_circle(c + Vector2(2.2, -0.5) * s, 1.5 * s, Color(0.10, 0.09, 0.09, 1.0))
