extends Node
## QA: `--crawl=<floors>` drives a real body through real floors for N simulated
## seconds each, using the same Player/Enemy code a human plays. It answers the
## only question that matters for feel: does the floor kill you for reasons you
## could see and react to, and how long does it take to read the room?
##
## It is deliberately NOT a perfect player: it commits to swings, walks into
## orbits, and only backs off from a telegraph it already saw start. Everything it
## reports is measured, never assumed.

const GRID := 140.0
const FILL_WINDOW := 1.0     ## seconds; the "how much hp came off at once" window

var game = null
var p = null
var rows: Array = []

var _t := 0.0
var _floor := 1
var _hitch_at: Array[float] = []
var _hitch_buckets := {}
var _warm_idx := 0
var _hp := 0
var _base_max := 100.0
var _dmg_events: Array = []      ## [t, amount, skin, dist, mode]
var _hits := 0
var _taken := 0.0
var _max_seen := 0.0
var _taken0 := 1.0
const DAMP := 0.08
var _burst := 0.0
var _burst_t := -1.0
var _first_touch := -1.0
var _kills0 := 0
var _visited: Dictionary = {}
var _wp := Vector2.ZERO
var _wp_t := 0.0
var _pad_t: Dictionary = {}      ## exit index -> first-found second
var _pad_reach := -1.0
var _dead_t := -1.0
var _last_pos := Vector2.ZERO
var _idle := 0.0
var _secs := 240.0
var _flee_t := 0.0
var _flee_dir := Vector2.ZERO
var _deaths := 0
## real wall-clock ms between frames: the only honest read on smoothness
var _ft: Array[float] = []
var _dev_done := false
var _nospawn := false
var _last_clear := -1.0

## QA lever: `--dev-off=dressing,numbers,shake` flips feel settings for a run so a
## perf probe can attribute cost to one layer without touching shipped settings.
func _apply_dev_offs() -> void:
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--dev-off="):
			for k in String(a).substr(10).split(","):
				var key := k.strip_edges()
				if GameState.settings.has(key):
					GameState.settings[key] = false
					print("DEV_OFF ", key)


## QA: `--dev-tree` prints every node class+name under the running game once, and
## `--dev-hide=Name,Name` hides matching nodes so a perf probe can attribute cost.
func _dev_tree(node: Node, depth: int) -> void:
	if depth > 4:
		return
	var kids := node.get_children()
	print("TREE ", "  ".repeat(depth), node.name, " (", node.get_class(), ") kids=", kids.size())
	for k in kids:
		_dev_tree(k, depth + 1)


func _apply_dev_hides() -> void:
	for a in OS.get_cmdline_user_args():
		var s := String(a)
		if s == "--dev-nospawn":
			_nospawn = true
			print("DEV_NOSPAWN on")
		elif s == "--dev-tree":
			if game != null:
				_dev_tree(game, 0)
		elif s.begins_with("--dev-hide="):
			var names := s.substr(11).split(",")
			var hit := 0
			var stack: Array = [game]
			while not stack.is_empty():
				var n: Node = stack.pop_back()
				for k in n.get_children():
					stack.append(k)
				if not names.has(String(n.name)):
					continue
				if n is CanvasItem:
					(n as CanvasItem).visible = false
					hit += 1
				elif n is CanvasLayer:
					(n as CanvasLayer).visible = false
					hit += 1
			print("DEV_HIDE ", names, " -> ", hit, " nodes")


func run(floors: int, secs_per_floor: float) -> void:
	_apply_dev_offs()
	_secs = secs_per_floor
	var seen := 0
	var waits := 0.0
	while seen < floors and waits < 120.0:
		var status: String = await _one_floor()
		if status == "floor":
			## the body reached the way down on its own: that floor is banked already
			seen += 1
			waits = 0.0
			continue
		if status == "lost":
			## descent rebuilds the world; wait for the new body rather than hanging
			await get_tree().create_timer(0.5).timeout
			waits += 0.5
			continue
		seen += 1
		waits = 0.0
		if is_instance_valid(game) and seen < floors:
			game._advance_floor()
			await get_tree().process_frame
			await get_tree().physics_frame
	print("[crawl] floors_banked=%d of %d" % [seen, floors])
	print("CRAWL_SUMMARY " + JSON.stringify(_summary()))
	print("[crawl] done")
	get_tree().quit(0)

# ------------------------------------------------------------------ one floor
func _one_floor() -> String:
	game = get_parent()
	if not _dev_done:
		_dev_done = true
		_apply_dev_hides()
	p = game.player
	if not is_instance_valid(p):
		return "lost"
	_base_max = float(p.max_health)
	## Never fake the bar: a padded max_health gets recomputed away by the next
	## rank-up and reads back as a phantom one-shot. Damp damage instead, one
	## notch below a healer's reach, and keep tallying against the real pool.
	_taken0 = p.dmg_taken_mult
	p.dmg_taken_mult = _taken0 * DAMP
	game._dead = false
	get_tree().paused = false
	p.is_bot = true
	p.invuln = false
	p.global_position = Vector2.ZERO
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	game.kills = 0
	_kills0 = 0
	for e in game.exits:
		e["found"] = false
	game.clock.time_left = 9999.0     # the clock must not rescue anybody: no pad opens
	_t = 0.0
	_hp = p.health
	_dmg_events.clear()
	_hits = 0
	_taken = 0.0
	_burst = 0.0
	_burst_t = -1.0
	_first_touch = -1.0
	_visited.clear()
	_pad_t.clear()
	_pad_reach = -1.0
	_dead_t = -1.0
	_deaths = 0
	_last_pos = p.global_position
	_idle = 0.0
	_flee_t = 0.0
	_new_waypoint()
	_floor = int(game.fm.floor_num)

	var extent: float = float(game.fm.arena_extent(_floor))
	_ft.clear()
	var prev_us := Time.get_ticks_usec()
	var status := "timer"
	var hitch_at: Array[float] = []
	_warm_idx = int(round(2.0 / maxf(1.0 / maxf(Engine.physics_ticks_per_second, 1), 0.001)))
	while _t < _secs:
		await get_tree().physics_frame
		var now_us := Time.get_ticks_usec()
		var frame_ms := float(now_us - prev_us) / 1000.0
		_ft.append(frame_ms)
		if frame_ms > 40.0:
			hitch_at.append(snappedf(_t, 0.1))
			print("HITCH t=%.2f ms=%.0f enemies=%d proc=%.1f phys=%.1f nav=%.1f obj=%.1f draw=%.0f prims=%.0f mem=%.1fMB tex=%.1fMB" % [_t, frame_ms,
				get_tree().get_nodes_in_group("enemies").size(),
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.OBJECT_COUNT),
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
				Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
				Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0])
		prev_us = now_us
		if _nospawn and _t - _last_clear > 0.5:
			_last_clear = _t
			for e in get_tree().get_nodes_in_group("enemies"):
				e.queue_free()
		if not is_instance_valid(p) or not is_instance_valid(game):
			status = "lost"
			break
		if int(game.fm.floor_num) != _floor:
			status = "floor"
			break
		var dt := get_physics_process_delta_time()
		_t += dt
		_sense(dt)
		_drive(dt, extent)
		if _dead_t >= 0.0:
			## died with the pool: bank it and keep the floor running, so a bot
			## that loses early still gives us the rest of the room's data
			_deaths += 1
			_dead_t = -1.0
			p.health = p.max_health
			game._dead = false
			get_tree().paused = false
		if _pad_reach >= 0.0:
			status = "floor"
			break
	p.ai.atk = false
	p.ai.dash = false
	p.ai.spell = false
	p.ai.dir = Vector2.ZERO
	_retire()
	_hitch_at = hitch_at
	_hitch_buckets = {}
	for h in hitch_at:
		var b := int(float(h) / 15.0)
		_hitch_buckets[b] = int(_hitch_buckets.get(b, 0)) + 1
	var row := _row()
	rows.append(row)
	print("CRAWL_FLOOR " + JSON.stringify(row))
	return status

func _retire() -> void:
	p.dmg_taken_mult = _taken0
	p.health = p.max_health
	p.is_bot = false

# ------------------------------------------------------------------ read the room
func _sense(dt: float) -> void:
	## a rank-up recomputes dmg_taken_mult from base - re-arm the damp
	if absf(p.dmg_taken_mult - _taken0 * DAMP) > 0.001:
		p.dmg_taken_mult = _taken0 * DAMP
	## damage bookkeeping
	if p.health < _hp:
		var amount: float = float(_hp - p.health)
		var near = _nearest()
		var dmg_frac: float = amount / _base_max
		_taken += dmg_frac
		_hits += 1
		if _first_touch < 0.0:
			_first_touch = _t
		_dmg_events.append([snappedf(_t, 0.05), snappedf(dmg_frac, 0.001),
			String(near.kind) if near != null else "?",
			snappedf(p.global_position.distance_to(near.global_position), 1.0) if near != null else -1.0,
			String(near.mode) if near != null else "?"])
		## worst single window
		var w := 0.0
		for ev in _dmg_events:
			if _t - float(ev[0]) <= FILL_WINDOW:
				w += float(ev[1])
		if w > _burst:
			_burst = w
			_burst_t = _t
		if p.health <= 0:
			_dead_t = _t
	_max_seen = maxf(_max_seen, p.max_health)
	_hp = p.health

	## pads: the same proximity rule the world uses, measured here because a
	## headless run never draws the field that would normally mark them
	var gm: float = float(game.reveal_mult)
	for i in range(game.exits.size()):
		var e: Dictionary = game.exits[i]
		if bool(e.get("found", false)):
			continue
		if p.global_position.distance_to(Vector2(e["pos"])) <= float(e.get("reveal", 0.0)) * gm:
			e["found"] = true
			_pad_t[i] = snappedf(_t, 0.1)
	if _pad_reach < 0.0 and _pad_t.size() > 0:
		for i in _pad_t.keys():
			if p.global_position.distance_to(Vector2(game.exits[int(i)]["pos"])) < 64.0:
				_pad_reach = _t
				break

	## wandered-nowhere detector
	var moved: float = p.global_position.distance_to(_last_pos)
	if moved < 4.0 and p.ai.dir.length() > 0.1:
		_idle += dt
	else:
		_idle = maxf(0.0, _idle - dt)
	_last_pos = p.global_position
	var cell := Vector2i(floori(p.global_position.x / GRID), floori(p.global_position.y / GRID))
	_visited[cell] = true
	if _t - _wp_t > 9.0:
		_new_waypoint()

# ------------------------------------------------------------------ play it
func _drive(dt: float, extent: float) -> void:
	p.ai.atk = false
	p.ai.dash = false
	p.ai.spell = false
	_flee_t = maxf(0.0, _flee_t - dt)

	var near = _nearest()
	if near == null:
		_walk_to(_wp)
		return
	var to: Vector2 = near.global_position - p.global_position
	var dist: float = to.length()
	var stat: Dictionary = p.FAMILY_STATS.get(p.weapon_family, {})
	var reach: float = float(stat.get("range", 54.0))
	var telegraph: bool = String(near.mode) in ["windup", "lunge"] and float(near.mode_t) > 0.12

	if telegraph and dist < 150.0 and _flee_t <= 0.0:
		## commit to ONE sidestep when the tell starts, then re-engage: a player
		## who dodges every frame never gets a swing for free
		_flee_t = 0.22
		_flee_dir = to.normalized().rotated(PI * 0.5 * (1.0 if near.orbit_side > 0.0 else -1.0))
	if _flee_t > 0.0:
		p.ai.dir = _flee_dir
		p.ai.face = to.normalized()
		if dist > reach:
			p.ai.dash = p._dash_cd <= 0.0
		return

	if dist > reach * 0.9:
		p.ai.dir = to.normalized()
		p.ai.face = to.normalized()
		if dist > 210.0 and p._dash_cd <= 0.0:
			p.ai.dash = true
	else:
		## in range: plant, swing, and keep the face on the target
		p.ai.dir = to.normalized() * 0.25
		p.ai.face = to.normalized()
		p.ai.atk = not p._atk_latch
		if p.spell_cd <= 0.0 and dist < reach * 1.6:
			p.ai.spell = true

func _walk_to(at: Vector2) -> void:
	var to: Vector2 = at - p.global_position
	if to.length() < 60.0:
		_new_waypoint()
		to = _wp - p.global_position
	p.ai.dir = to.normalized()
	p.ai.face = to.normalized()
	if _idle > 0.8:
		_new_waypoint()

func _new_waypoint() -> void:
	var extent: float = float(game.fm.arena_extent(_floor)) * 0.92
	var best := Vector2.ZERO
	var best_score := -1.0
	for i in range(14):
		var ang := randf() * TAU
		var rad := sqrt(randf()) * extent
		var c := Vector2(cos(ang), sin(ang)) * rad
		var cell := Vector2i(floori(c.x / GRID), floori(c.y / GRID))
		var seen := 0
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				if _visited.has(Vector2i(cell.x + dx, cell.y + dy)):
					seen += 1
		var score: float = (9.0 - float(seen)) + rad / maxf(1.0, extent) * 2.0
		if score > best_score:
			best_score = score
			best = c
	_wp = best
	_wp_t = _t

func _nearest():
	var best = null
	var bd := 1.0e9
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.health <= 0 or bool(e.get("ghost")):
			continue
		var d: float = p.global_position.distance_to(e.global_position)
		if d < bd:
			bd = d
			best = e
	return best

# ------------------------------------------------------------------ frame timing
func _ft_avg() -> float:
	if _ft.is_empty():
		return 0.0
	var s := 0.0
	for v in _ft:
		s += v
	return snappedf(s / float(_ft.size()), 0.01)


## frames before the first 2s are pipeline/shader warm-up, not gameplay stutter:
## report them apart so a good steady-state is not hidden by floor load
func _ft_warm(idx: int) -> Dictionary:
	if _ft.size() <= idx:
		return {"avg": 0.0, "p99": 0.0, "max": 0.0}
	var c := _ft.slice(idx).duplicate()
	c.sort()
	var s := 0.0
	for v in c:
		s += v
	return {
		"avg": snappedf(s / float(c.size()), 0.01),
		"p99": snappedf(float(c[clampi(int(float(c.size()) * 0.99), 0, c.size() - 1)]), 0.01),
		"max": snappedf(float(c[c.size() - 1]), 0.01),
	}


func _ft_p99() -> float:
	if _ft.is_empty():
		return 0.0
	var c := _ft.duplicate()
	c.sort()
	var i := clampi(int(float(c.size()) * 0.99), 0, c.size() - 1)
	return snappedf(float(c[i]), 0.01)


func _ft_max() -> float:
	var m := 0.0
	for v in _ft:
		m = maxf(m, v)
	return snappedf(m, 0.01)


## a frame over two vsyncs is a visible stutter, not a slow frame
func _hitch_count() -> int:
	var n := 0
	for v in _ft:
		if v > 33.0:
			n += 1
	return n


# ------------------------------------------------------------------ the report
func _row() -> Dictionary:
	var pad_first := -1.0
	for k in _pad_t.values():
		if pad_first < 0.0 or float(k) < pad_first:
			pad_first = float(k)
	return {
		"floor": _floor,
		"secs": snappedf(_t, 0.1),
		"pads_found": _pad_t.size(),
		"pads_total": game.exits.size(),
		"first_pad_at": pad_first,
		"pad_reached_at": _pad_reach,
		"hits": _hits,
		"taken_bars": snappedf(_taken, 0.01),
		"deaths_if_unhealed": snappedf(_taken, 0.01),
		"worst_1s_bars": snappedf(_burst, 0.01),
		"worst_1s_at": snappedf(_burst_t, 0.1),
		"first_touch_at": _first_touch,
		"kills": game.kills,
		"deaths": _deaths,
		"died_at": _dead_t,
		"ft_avg_ms": _ft_avg(),
		"ft_warm": _ft_warm(_warm_idx),
		"ft_p99_ms": _ft_p99(),
		"ft_max_ms": _ft_max(),
		"hitches": _hitch_count(),
		"hitch_at": _hitch_at.slice(maxi(0, _hitch_at.size() - 8)),
		"hitch_buckets": _hitch_buckets,
		"pacing": "vsync=%d max_fps=%d" % [DisplayServer.window_get_vsync_mode(), Engine.max_fps],
		"events": _dmg_events.size(),
		"dmg": _dmg_events,
	}

func _summary() -> Dictionary:
	var out := {"floors": [], "notes": []}
	out["floors"] = rows
	var spikes: Array = []
	for r in rows:
		if float(r["worst_1s_bars"]) >= 0.45:
			spikes.append("%dF loses %.0f%% hp in one second" % [int(r["floor"]), float(r["worst_1s_bars"]) * 100.0])
	out["notes"] = spikes
	return out
