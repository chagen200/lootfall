extends RefCounted
## THE PACT - a temporary truce two rivals swear while they share a floor.
##
## A crawl is PvPvE: every team is fair game for every other. But two crawlers who
## recognise a bigger threat - the Gatekeeper, a collapsing floor, a third party
## hunting the drop - can swear a PACT. For as long as it holds, the two cannot hurt
## each other: swings pass through, spells fizzle, the bar above their heads reads
## PACTED instead of HOSTILE. It is a tool of convenience, not friendship. No XP, no
## bank, no shared loot - just a hold fire while the going is good.
##
## A pact is BROKEN the instant any of these happens:
##   - the Gatekeeper falls   (the prize is gone; the truce has served its purpose)
##   - the two drift apart    (out of PACT_RANGE for too long)
##   - either crawler breaks it voluntarily
##   - the floor ends         (you descend, or you die)
##
## THE EXIT GUARANTEE (Chase's rule: "enough exit for all in pact").
## When a pact is sworn, the floor owes every member a way out. The moment the pact
## breaks, the floor WAIVES the toll and elite locks on its routes FOR THE PACT, so
## all N members leave by N separate doors - no former partner can camp the only
## exit and turn a truce into an ambush on the way out. Every floor spawns at least
## two routes, so a two-crawler pact always has somewhere to stand that is not each
## other's throat.
##
## Pure data model, same shape as Teams.gd: static functions over a plain Array of
## pact dictionaries, so the whole rule set is testable without two processes.
##
## A pact dict looks like:
##   { "id": int, "members": [a, b], "formed": float, "floor": int }
## `members` is an array so a pact can later grow to four; v1 swears them pairwise.

const PACT_RANGE := 130.0                  ## how close two rivals must be to swear it
const PACT_COLOR := Color(0.55, 0.85, 1.0) ## the ice-blue of a hold-fire
const PACT_KEY := KEY_V                    ## the vow: propose / accept a truce

## The partner `a` is pacted with, or 0 if `a` owes no truce to anyone.
static func partner(a: int, pacts: Array) -> int:
	if a <= 0:
		return 0
	for p in pacts:
		var m: Array = p.get("members", [])
		if m.has(a):
			for id in m:
				if int(id) != a:
					return int(id)
	return 0

## True when `a` and `b` are bound by the same pact.
static func pacted(a: int, b: int, pacts: Array) -> bool:
	if a <= 0 or b <= 0 or a == b:
		return false
	for p in pacts:
		var m: Array = p.get("members", [])
		if m.has(a) and m.has(b):
			return true
	return false

## The hold-fire rule: pacted crawlers cannot hurt each other. This is the one
## thing a pact buys, and it is checked on the host (Net.vet_pvp) and predicted
## client-side (Player.gd) so a swing never even leaves the hand.
static func harmless(a: int, b: int, pacts: Array) -> bool:
	return pacted(a, b, pacts)

## Swear a new pact between `a` and `b`. Appends it to `pacts` and returns it.
static func form(pacts: Array, a: int, b: int, now: float, floor_num: int, next_id: int) -> Dictionary:
	var p := {"id": next_id, "members": [a, b], "formed": now, "floor": floor_num}
	pacts.append(p)
	return p

## Tear down the pact binding `a` and `b`, if any. Returns the broken pact ({} if none).
static func break_pair(pacts: Array, a: int, b: int) -> Dictionary:
	for i in range(pacts.size()):
		var m: Array = pacts[i].get("members", [])
		if m.has(a) and m.has(b):
			return pacts[i].removed_at(i)
	return {}

## Drop every pact that involves `a` (they drift apart, or the floor ends).
static func break_for(pacts: Array, a: int) -> Array:
	var broken := []
	for i in range(pacts.size() - 1, -1, -1):
		var m: Array = pacts[i].get("members", [])
		if m.has(a):
			broken.append(pacts[i].removed_at(i))
	return broken

## The Gatekeeper fell: every pact on this floor expires at once. Returns them so
## the caller can flash "PACT BROKEN" and open the guaranteed exits.
static func break_all(pacts: Array) -> Array:
	var broken := []
	for i in range(pacts.size() - 1, -1, -1):
		broken.append(pacts[i].removed_at(i))
	return broken

## How many crawlers a pact of this shape holds.
static func size(p: Dictionary) -> int:
	return (p.get("members", []) as Array).size()

## THE EXIT GUARANTEE, as a pure predicate. `open_routes` is how many ways off the
## floor are usable right now; `pact_size` is how many crawlers swore. The floor owes
## them at least one door each - and since every crawl spawns two or more routes, a
## pact can never be locked in. Returns true when the floor can honour the pact.
static func enough_exits(open_routes: int, pact_size: int) -> bool:
	return open_routes >= pact_size and pact_size > 0

## Every floor must spawn at least this many routes, or the guarantee is a lie.
const MIN_ROUTES := 2