extends RefCounted
## INTEREST MANAGEMENT - the first gate on the road to 64-crawler drops.
##
## Today `Net` sends every crawler to every client and every enemy to every client:
## O(N^2) on the wire, ~110 MB/s of host upload at 64 players on a crowded floor.
## Nothing else in the scaling plan (packing, delta, dedicated server) buys anything
## until the host can answer one question cheaply: *what can this client see?*
##
## This is that answer, and nothing more. A uniform grid of square cells, one id per
## cell (an entity has exactly one home cell, so a query can never return it twice),
## and a radius query that touches only the cells the circle can reach. Rejection is
## a squared-distance compare, so a query over a 120-body floor costs a few hundred
## float compares instead of a rebroadcast of 16 KB.
##
## Deliberately pure: no nodes, no signals, no `Net` reference. The host feeds it
## positions from whatever is authoritative and reads id lists back out; the tests
## drive it with no scene tree at all.
##
##   var aoi := AOI.new()            # 256u cells
##   aoi.insert(peer_id, pos)
##   for id in aoi.query(player_pos, VIEW_RADIUS): ...
##   aoi.erase(id)                  # a crawler left the floor

const CELL := 256.0
const MIN_CELL := 32.0
## A radius this large is a bug, not a request; keep the grid walk bounded so a bad
## argument costs a capped loop instead of a frozen host.
const MAX_CELLS := 4096

var cell_size := CELL
var _buckets: Dictionary = {}     # Vector2i -> Array[int]
var _where: Dictionary = {}       # int -> Vector2i
var _pos: Dictionary = {}         # int -> Vector2, the only copy of the truth


func _init(size: float = CELL) -> void:
	cell_size = maxf(MIN_CELL, size)


## Which cell a world point falls in. Floor, not round, and it must stay correct for
## negatives or the arena's left/top quadrants collide with the origin cell.
static func cell_of(p: Vector2, cell: float = CELL) -> Vector2i:
	return Vector2i(floori(p.x / cell), floori(p.y / cell))


func clear() -> void:
	_buckets.clear()
	_where.clear()
	_pos.clear()


func size() -> int:
	return _pos.size()


func has(id: int) -> bool:
	return _pos.has(id)


func position_of(id: int) -> Vector2:
	return _pos[id] as Vector2


## Put an id where it is now. Re-inserting an id that has not changed cell is a
## position update only - the hot path for a crowd of crawlers walking around.
func insert(id: int, pos: Vector2) -> void:
	var c := cell_of(pos, cell_size)
	var old = _where.get(id)
	if old != null and old == c:
		_pos[id] = pos
		return
	if old != null:
		_unlink(old as Vector2i, id)
	_where[id] = c
	_pos[id] = pos
	var arr: Array = _buckets.get(c, [])
	if arr.is_empty() and not _buckets.has(c):
		_buckets[c] = arr
	arr.append(id)


func erase(id: int) -> void:
	var c = _where.get(id)
	if c == null:
		return
	_unlink(c as Vector2i, id)
	_where.erase(id)
	_pos.erase(id)


func _unlink(c: Vector2i, id: int) -> void:
	var arr: Array = _buckets.get(c, [])
	var i := arr.find(id)
	if i >= 0:
		arr.remove_at(i)
	if arr.is_empty():
		_buckets.erase(c)


## Every cell a circle of `radius` around `pos` can touch. Walked row-major, so the
## result order is stable for a given grid - which is what keeps a query reproducible
## in a test and a replay.
func cells_covering(pos: Vector2, radius: float) -> Array:
	var r := maxf(0.0, radius)
	var lo := cell_of(pos - Vector2(r, r), cell_size)
	var hi := cell_of(pos + Vector2(r, r), cell_size)
	var out: Array = []
	var guard := 0
	for cy in range(lo.y, hi.y + 1):
		for cx in range(lo.x, hi.x + 1):
			guard += 1
			if guard > MAX_CELLS:
				return out
			out.append(Vector2i(cx, cy))
	return out


## Ids within `radius` of `pos` (inclusive at the boundary). `radius < 0` means
## "everything in the covering cells" - a coarse pass for callers that only want a
## cheap bucket list. Order is cell-major then insertion order, so it is stable but
## not distance-sorted; use `nearest()` when you need the closest one.
func query(pos: Vector2, radius: float) -> Array:
	var out: Array = []
	query_into(pos, radius, out)
	return out


## Same as `query`, but fills a caller-owned buffer so a 20 Hz loop allocates nothing.
func query_into(pos: Vector2, radius: float, out: Array) -> Array:
	out.clear()
	if radius < 0.0:
		for c in cells_covering(pos, 0.0):
			for id in (_buckets.get(c, []) as Array):
				out.append(id)
		return out
	var r2 := radius * radius
	for c in cells_covering(pos, radius):
		for id in (_buckets.get(c, []) as Array):
			if (position_of(id)).distance_squared_to(pos) <= r2:
				out.append(id)
	return out


## Closest id within `radius`, or -1. Ties break to the lower id so a test can assert.
func nearest(pos: Vector2, radius: float) -> int:
	var best := -1
	var best_d := radius * radius
	for c in cells_covering(pos, radius):
		for id in (_buckets.get(c, []) as Array):
			var d := position_of(id).distance_squared_to(pos)
			if d < best_d or (d == best_d and best >= 0 and id < best):
				best = id
				best_d = d
	return best
