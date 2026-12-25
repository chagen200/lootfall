extends RefCounted
## PvPvE TEAM MODEL - who is allowed to hurt whom.
##
## A crawl is a shared floor, not a party. Up to 64 crawlers drop into the same
## dungeon: some solo, some as fireteams of up to four. Everyone descends, everyone
## fights the same horde, everyone races the collapse clock and everyone may leave
## by the same exits - and every team is fair game for every other team.
##
## The one inviolable rule is that a team cannot hurt itself. Friendly fire is off at
## the *model* level, not toggled in a menu, so no stray AoE or panicked swing can
## ever turn a fireteam into a grudge. Solo crawlers are teams of one: they are never
## friendly with anyone, which is what makes a solo drop a gamble rather than a
## handicap.
##
## Team ids are positive ints. `UNASSIGNED` (0) is a crawler the host has not placed
## yet - it can hurt nobody and be hurt by nobody, which makes a mid-join safe.

const UNASSIGNED := 0
const TEAM_SIZE := 4          # fireteam CAP (a full 64-crawl is 16); the live size is Net.fire_team, 1 by default
const SQUAD_SEATS := 8        # squads in a mixed drop; everyone past them lands alone
const SOLO_SIZE := 1
const SPOILS_SHARE := 0.5     # the killer takes half of what the victim carried
const PVP_XP_SHARE := 0.25     # and a quarter of the XP they had banked this run
const DROP_GRACE := 3.0       # seconds of immunity after arriving on a floor

## Can these two teams trade damage?
static func can_hurt(a: int, b: int) -> bool:
	if a <= UNASSIGNED or b <= UNASSIGNED:
		return false
	return a != b


static func is_friendly(a: int, b: int) -> bool:
	return a > UNASSIGNED and a == b


## Place a drop roster into teams. `ids` are peer ids in join order and the result
## maps peer id -> team id. `size` 1 makes everyone solo; 4 fills fireteams in order,
## so a partial team (two friends queued together) still lands on one team instead of
## being split across two.
static func assign(ids: Array, size: int = TEAM_SIZE) -> Dictionary:
	var out := {}
	var s := maxi(1, size)
	var t := 0
	for i in ids.size():
		if i % s == 0:
			t += 1
		out[int(ids[i])] = t
	return out


## A mixed floor: fill `squads` fireteams from the head of the roster, then let the
## rest of the crawl drop alone. This is the mode a full 64-crawl actually wants -
## friends who queued together keep their squad, everyone else is a lone wolf, so a
## public floor is neither a party nor a free-for-all.
static func assign_mixed(ids: Array, size: int = TEAM_SIZE, squads: int = SQUAD_SEATS) -> Dictionary:
	var out := {}
	var s := maxi(1, size)
	var seated := maxi(0, squads) * s
	var t := 0
	var solo := maxi(0, squads) + 1
	for i in ids.size():
		if i < seated:
			if i % s == 0:
				t += 1
			out[int(ids[i])] = t
		else:
			out[int(ids[i])] = solo      # one crawler, one team: a rival to everybody
			solo += 1
	return out


## A campaign drop is a party, not a floor: every crawler lands on ONE team and
## the horde is the only thing down there with teeth. This is the classic
## four-chair co-op crawl - longer nights, shared spoils, nobody hunting anybody.
static func assign_party(ids: Array) -> Dictionary:
	var out := {}
	for id in ids:
		out[int(id)] = 1
	return out


## Place a roster under a named drop mode. The host owns this choice; clients only
## ever read the table it hands them.
static func assign_mode(ids: Array, mode: String, size: int = TEAM_SIZE) -> Dictionary:
	match mode:
		"solo":
			return assign(ids, SOLO_SIZE)
		"mixed":
			return assign_mixed(ids, size)
		"campaign":
			return assign_party(ids)
		_:
			return assign(ids, size)


static func team_of(roster: Dictionary, id: int) -> int:
	return int(roster.get(id, UNASSIGNED))


## How many distinct teams are on the floor (the number the scoreboard shows).
static func teams_in(roster: Dictionary) -> int:
	var seen := {}
	for id in roster.keys():
		var t := int(roster[id])
		if t > UNASSIGNED:
			seen[t] = true
	return seen.size()


## Largest team on the floor - the honest measure of whether this is a solo crawl or
## a squad crawl, and the number the "solo vs teams" balance pass has to be tuned to.
static func largest_team(roster: Dictionary) -> int:
	var counts := {}
	var best := 0
	for id in roster.keys():
		var t := int(roster[id])
		if t <= UNASSIGNED:
			continue
		counts[t] = int(counts.get(t, 0)) + 1
		best = maxi(best, int(counts[t]))
	return best


## A rival crawler dies and spills what they were hauling. The killer takes a share of
## the carried gold; the floor keeps the rest. Banked gold is never at risk - that is
## the whole point of banking, and it is what stops PvP from becoming a casino.
static func spoils(carried: int, share: float = SPOILS_SHARE) -> int:
	return int(floor(float(maxi(0, carried)) * clampf(share, 0.0, 1.0)))


## XP for dropping a rival: a fraction of what they had earned this run, so hunting
## crawlers is worth it against someone who has been farming and not worth it against
## a fresh drop.
static func bounty_xp(banked_xp: int, share: float = PVP_XP_SHARE) -> int:
	return int(floor(float(maxi(0, banked_xp)) * clampf(share, 0.0, 1.0)))
