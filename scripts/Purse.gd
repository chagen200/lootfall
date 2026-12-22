extends RefCounted
## The party pot. Pure rules, no nodes - Game.gd owns the live number.
##
## WHY THIS EXISTS: co-op has to pay better than solo, or nobody groups. Three
## levers, all here so they can be asserted headless:
##   1. one pot          - every pickup, toll and shop purchase uses the same gold
##   2. party bonus      - each extra delver adds +15% to pot pickups
##   3. softer death     - a party death takes a tithe, not the whole purse
## Banking still has to be lossless: shares must sum back to the pot exactly.

const PARTY_BONUS := 0.15      # pot pickup bonus per extra member
const DEATH_TITHE := 0.10      # fraction of the pot taken on a party death
const MAX_MEMBERS := 4

## Gold credited to the pot when something worth `base` is picked up.
static func pickup(base: int, members: int) -> int:
	var n := clampi(members, 1, MAX_MEMBERS)
	if n <= 1:
		return maxi(0, base)
	return maxi(0, base) + int(round(float(maxi(0, base)) * PARTY_BONUS * float(n - 1)))

## Bank shares: sum(shares) == total, biggest share first, remainder to the front.
static func shares(total: int, members: int) -> Array:
	var n := clampi(members, 1, MAX_MEMBERS)
	var out: Array = []
	if total <= 0 or n <= 1:
		for i in n:
			out.append(0)
		if n == 1:
			out = [maxi(0, total)]
		return out
	var each := int(floor(float(total) / float(n)))
	var rest := total - each * n
	for i in n:
		out.append(each + (1 if i < rest else 0))
	return out

## What a death costs the pot. Solo keeps the old rule (everything), a party
## only loses a tithe so a wipe does not erase an hour of work.
static func death_cost(pot: int, members: int) -> int:
	var n := clampi(members, 1, MAX_MEMBERS)
	if pot <= 0:
		return 0
	if n <= 1:
		return pot
	return mini(pot, maxi(1, int(round(float(pot) * DEATH_TITHE))))

## Tolls and shop prices are bought out of one pot - anyone can pay.
static func can_pay(pot: int, cost: int) -> bool:
	return cost <= 0 or pot >= cost

static func label(members: int) -> String:
	var n := clampi(members, 1, MAX_MEMBERS)
	if n <= 1:
		return "solo"
	return "%d delvers" % n
