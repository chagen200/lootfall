extends Node
const Boot := preload("res://scripts/Boot.gd")
const Teams := preload("res://scripts/Teams.gd")
const Pact := preload("res://scripts/Pact.gd")
const AOI_SCRIPT := preload("res://scripts/AOI.gd")
## THE PARTY - the co-op spine.
##
## One autoload, one ENet peer. The host relays every crawler's state, clients
## push their own state up at 20 Hz and read the relayed table back. State is a
## flat dictionary on purpose: it must survive the wire and a save file alike.
##
## solo   - no peer at all, everything local (the default, and how the tests run)
## host   - authoritative: owns the floor seed and the peer table
## client - sends its state, draws whatever the host says the party looks like

signal peer_joined(id: int)
signal peer_left(id: int)
signal welcomed(seed_value: int, floor_num: int)
signal snapshot(peers: Dictionary)
signal purse_changed(total: int)
signal bank_received(amount: int)
signal enemies_changed(table: Dictionary)
signal boss_down(fnum: int, xp: int, gold: int)
signal teams_changed()
signal pact_offer(from: int)             # a rival wants a truce with YOU
signal pact_formed(a: int, b: int)       # the vow is sworn
signal pact_broken(a: int, b: int, reason: String)
signal pacts_changed()
signal box_granted(fnum: int)   # the host split a Gatekeeper's box down to this crawler
## The host vetted a swing at this crawler and says it lands. Game applies it.
signal pvp_hit_received(dmg: int, from_team: int, from_id: int, fx: float, fy: float)
## A rival we dropped: the host says what spills out of their pack.
signal spoils_received(gold: int, xp: int, victim: String)
## A rival spoke: the crawl has a voice, not just a scoreboard.
signal chat_in(pid: int, text: String)
signal save_synced(verdict: String)      # server-bound save settled: fresh / sent / took

const PORT := 7777
const TICK := 0.05
const MAX_PEERS := CRAWL_CAP - 1     # a full crawl: 64 crawlers, host included
const CRAWL_CAP := 64
const FIRE_TEAM := 4                 # fireteam CAP; the live size is `fire_team`
const FIRE_TEAM_MIN := 1
const CAMPAIGN_SEATS := 4            # a campaign drop: four crawlers, host included
const PVP_MAX_HIT := 80              # nothing a host relay will pass on above this
const DROP_MODES := ["mixed", "teams", "solo", "campaign"]
const DROP_GRACE := 3.0              # seconds a fresh drop cannot be hit
const VIEW_RADIUS := 900.0          # how far a crawler can see another crawler
const ENEMY_VIEW := 760.0           # and how far the horde is worth telling them about
const ENEMY_TICK := 0.1

var mode := "solo"
var peers: Dictionary = {}          # peer_id -> state dict (host's table)
var floor_seed := 0
var floor_num := 1
var local_state: Dictionary = {}
var last_error := ""
var connected := false
var _acc := 0.0
var enemies: Dictionary = {}        # host truth: net_id -> flat dict
var enemy_nodes: Dictionary = {}    # host only: net_id -> the Enemy itself
var _eid := 0
var _eacc := 0.0
var drop_mode := "teams"            # "teams" | "solo" | "mixed" - see DROP_MODES
var fire_team := FIRE_TEAM_MIN       # crawlers per fireteam (host sets 1..FIRE_TEAM); a crawler drops ALONE by default
                                    # default is fireteams: friendly fire is off at the
                                    # model level, so a fresh lobby can never turn on
                                    # its own squad by accident
var teams: Dictionary = {}          # peer_id -> team id (host truth, mirrored by clients)
var _pvp_relayed := 0               # swings the host has passed on, for the scoreboard
var _aoi = AOI_SCRIPT.new()         # host: where the crawlers are, 256u cells
var _eaoi = AOI_SCRIPT.new()        # host: and where the horde is
var _vis: Array = []                # reused query buffer, so 20 Hz allocates nothing
var pacts: Array = []               # THE PACT: host truth, mirrored by clients (Pact.gd dicts)
var pending_pact: Dictionary = {}   # proposer_id -> target_id awaiting a yes
var _pact_next_id := 1

func _ready() -> void:
	if Boot.skipped("Net"): return
	process_priority = -10
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_left)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_server_gone)

func host(port: int = PORT) -> bool:
	if mode != "solo":
		return false
	var p := ENetMultiplayerPeer.new()
	# a campaign drop opens four chairs, not sixty-four: the mode is picked at
	# the door, so the server is born with its real capacity
	var e := p.create_server(port, seat_cap() - 1)
	if e != OK:
		last_error = "server %d: %s" % [port, error_string(e)]
		return false
	multiplayer.multiplayer_peer = p
	mode = "host"
	peers.clear()
	# the host is peer 1 in Godot's high-level API
	peers[1] = local_state
	_load_ledger()      # the host IS the save server: its ledger is the record
	return true

func join(ip: String, port: int = PORT) -> bool:
	if mode != "solo":
		return false
	var p := ENetMultiplayerPeer.new()
	var e := p.create_client(ip, port)
	if e != OK:
		last_error = "join %s:%d: %s" % [ip, port, error_string(e)]
		return false
	multiplayer.multiplayer_peer = p
	mode = "client"
	return true

func leave() -> void:
	# a save still waiting in the queue goes out before the line closes (best effort)
	if mode == "client" and connected and not _save_queued.is_empty():
		rpc_id(1, "give_save", _save_queued)
		_save_queued = {}
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	mode = "solo"
	connected = false
	peers.clear()

## The address a friend should dial: a tailnet 100.x if we have one (works away
## from home), else a LAN 192.168/10/172 address, never loopback.
func local_ip() -> String:
	var best := ""
	for a in IP.get_local_addresses():
		if a.begins_with("127.") or a.begins_with("169.254."):
			continue
		if a.begins_with("100."):
			return a
		if best == "" and (a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("172.")):
			best = a
	return best

func is_online() -> bool:
	return mode != "solo"

func is_host() -> bool:
	return mode == "host"

func is_client() -> bool:
	return mode == "client" and connected

## Total chairs this host opens: a campaign drop seats four, anything else the
## full crawl. ENet is born with this number, so pick the mode before HOSTING.
func seat_cap() -> int:
	return CAMPAIGN_SEATS if drop_mode == "campaign" else CRAWL_CAP

## Every enemy the host ever creates gets a stable id; clients address damage to it.
func next_enemy_id() -> int:
	_eid += 1
	return _eid

func register_enemy(node) -> void:
	if node.net_id != 0:
		enemy_nodes[node.net_id] = node

func unregister_enemy(net_id: int) -> void:
	enemy_nodes.erase(net_id)

func enemy_of(net_id: int):
	var e = enemy_nodes.get(net_id)
	return e if is_instance_valid(e) else null

## A client asks the host to apply damage. The host is the only authority on hp.
func report_hit(net_id: int, dmg: int, from: Vector2) -> void:
	if not is_client():
		return
	rpc_id(1, "hit_enemy", net_id, dmg, from.x, from.y)

func peer_count() -> int:
	return peers.size()

func my_id() -> int:
	return multiplayer.get_unique_id()

## The wire shape of one crawler. Game fills this in every frame; the tests
## round-trip it to prove nothing drawable is lost in serialisation.
func state_of(pos: Vector2, facing: Vector2, look: Dictionary, hp: int, max_hp: int,
		race_id: String, class_id: String, name: String, floor: int = 1, team: int = 0, gender: String = "male") -> Dictionary:
	return {
		"x": snappedf(pos.x, 0.5), "y": snappedf(pos.y, 0.5),
		"fx": snappedf(facing.x, 0.01), "fy": snappedf(facing.y, 0.01),
		"look": look.duplicate(),
		"hp": hp, "mhp": max_hp,
		"race": race_id, "cls": class_id, "name": name, "floor": floor, "team": team,
		"gender": gender,
	}

func _process(delta: float) -> void:
	_save_hold = max(0.0, _save_hold - delta)
	if _save_hold <= 0.0 and not _save_queued.is_empty() and mode == "client" and connected:
		_save_hold = SAVE_EVERY
		rpc_id(1, "give_save", _save_queued)
		_save_queued = {}
	if mode == "solo":
		return
	_eacc += delta
	if _eacc >= ENEMY_TICK:
		_eacc = 0.0
		if mode == "host":
			_publish_enemies()
	_acc += delta
	if _acc < TICK:
		return
	_acc = 0.0
	if mode == "client":
		if not connected:
			return
		rpc_id(1, "push_state", local_state)
	elif mode == "host":
		peers[1] = local_state
		if peers.size() > 1:
			_publish_snapshots()
		else:
			snapshot.emit(peers)

## Host -> each client, 20 Hz: only the crawlers that client can see. This is the
## whole point of the interest grid - a floor of sixty-four stops being sixty-four
## broadcasts of the entire floor every tick and becomes sixty-four small ones.
## A client is always told where it is itself, whatever the radius.
func _publish_snapshots() -> void:
	_aoi.clear()
	for sid in peers.keys():
		var s: Dictionary = peers[sid]
		_aoi.insert(int(sid), Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))))
	for pid in peers.keys():
		if int(pid) == 1:
			continue                       # the host draws from the full table itself
		var st: Dictionary = peers[pid]
		var me: Vector2 = Vector2(float(st.get("x", 0.0)), float(st.get("y", 0.0)))
		var out := {int(pid): st}
		for other in _aoi.query_into(me, VIEW_RADIUS, _vis):
			var oid := int(other)
			if oid != int(pid):
				out[oid] = peers[oid]
		push_snapshot.rpc_id(pid, out)
	snapshot.emit(peers)

# ---- RPC surface -----------------------------------------------------------

@rpc("any_peer", "call_remote", "unreliable")
func push_state(state: Dictionary) -> void:
	if mode != "host":
		return
	var id := multiplayer.get_remote_sender_id()
	var fresh := not peers.has(id)
	peers[id] = state
	if fresh:
		push_teams()          # roster grew: seat the newcomer before anyone can swing
	snapshot.emit(peers)

@rpc("authority", "call_remote", "unreliable")
func push_snapshot(all_peers: Dictionary) -> void:
	if mode == "client":
		peers = all_peers
		snapshot.emit(peers)

## Host -> clients, 10 Hz: where every enemy stands and how alive it is.
func _publish_enemies() -> void:
	var table := {}
	for eid in enemy_nodes.keys():
		var e = enemy_nodes[eid]
		if not is_instance_valid(e) or e.ghost:
			enemy_nodes.erase(eid)
			continue
		table[eid] = e.wire()
	enemies = table
	if peers.size() <= 1:
		return
	if peers.size() <= 8:
		rpc("push_enemies", enemies)      # a small party: one broadcast is cheaper
		return
	# A crowd: each client hears only about the horde near it, not the whole floor.
	_eaoi.clear()
	for eid0 in table.keys():
		var w: Dictionary = table[eid0]
		_eaoi.insert(int(eid0), Vector2(float(w.get("x", 0.0)), float(w.get("y", 0.0))))
	for pid in peers.keys():
		if int(pid) == 1:
			continue
		var st: Dictionary = peers[pid]
		var me: Vector2 = Vector2(float(st.get("x", 0.0)), float(st.get("y", 0.0)))
		var near := {}
		for eid1 in _eaoi.query_into(me, ENEMY_VIEW, _vis):
			near[int(eid1)] = table[eid1]
		push_enemies.rpc_id(int(pid), near)

@rpc("authority", "call_remote", "unreliable")
func push_enemies(table: Dictionary) -> void:
	if mode != "client":
		return
	enemies = table
	enemies_changed.emit(enemies)

## Host tells the party a Gatekeeper died. Everyone gets the kill: XP and a cut.
func announce_boss_down(fnum: int, xp: int, gold: int) -> void:
	if mode != "host":
		return
	rpc("recv_boss_down", fnum, xp, gold)

@rpc("authority", "call_remote", "reliable")
func recv_boss_down(fnum: int, xp: int, gold: int) -> void:
	if mode != "client":
		return
	boss_down.emit(fnum, xp, gold)

## The Gatekeeper's box is split with the pact: every crawler sworn to the killer
## on that floor gets one, so a truce pays out in goods as well as exits. Host-only;
## each client filters for its own peer id, and the host grants its own locally.
func share_boss_box(ids: Array, fnum: int) -> void:
	if mode != "host":
		return
	rpc("recv_boss_box", ids, fnum)

@rpc("authority", "call_remote", "reliable")
func recv_boss_box(ids: Array, fnum: int) -> void:
	if mode != "client":
		return
	if ids.has(my_id()):
		box_granted.emit(fnum)

@rpc("any_peer", "call_remote", "reliable")
func hit_enemy(net_id: int, dmg: int, fx: float, fy: float) -> void:
	if mode != "host":
		return
	var e = enemy_of(net_id)
	if e:
		e.take_damage(dmg, Vector2(fx, fy))
		print("PARTY HOST applied %d dmg to enemy %d -> hp %d" % [dmg, net_id, e.health])

# ---- PvPvE: crawler versus crawler ------------------------------------------
##
## Nobody damages anybody else's hero directly. A swing is a *request*: it goes to
## the host, the host checks the team table (a fireteam can never be split into a
## grudge, a solo drop is fair game) and only then hands the hit to the victim,
## whose own client applies and reports the wound. Team ids live in the host's
## table, so a client cannot declare itself friendly with the crawler it is
## hunting.

## A crawler swings at another crawler. On the host we settle it on the spot; a
## client can only *ask* - the host is the sole authority on who may hurt whom.
func pvp_hit(target_id: int, dmg: int, fx: float, fy: float) -> void:
	if target_id <= 0 or target_id == my_id():
		return
	if mode == "host":
		_settle_pvp(1, target_id, dmg, fx, fy)
	elif mode == "client" and connected:
		_ask_pvp_hit.rpc_id(1, target_id, dmg, fx, fy)

@rpc("any_peer", "call_remote", "reliable")
func _ask_pvp_hit(target_id: int, dmg: int, fx: float, fy: float) -> void:
	if mode != "host":
		return
	_settle_pvp(multiplayer.get_remote_sender_id(), target_id, dmg, fx, fy)

## Host-only: vet a swing and, if it is a hunt and not a grudge, hand the wound to
## the victim's own client (or take it ourselves when the victim is the host).
func _settle_pvp(sender: int, target_id: int, dmg: int, fx: float, fy: float) -> void:
	if not vet_pvp(sender, target_id, dmg):
		print("PVP REJECTED sender=%d target=%d damage=%d" % [sender, target_id, dmg])
		return
	_pvp_relayed += 1
	var from_team := team_of(sender)
	if target_id == my_id():
		pvp_hit_received.emit(dmg, from_team, sender, fx, fy)
	else:
		recv_pvp_hit.rpc_id(target_id, dmg, from_team, sender, fx, fy)

## Pure rule check for a relayed swing - testable without two processes.
func vet_pvp(sender: int, target_id: int, dmg: int) -> bool:
	if mode != "host":
		return false
	if Rules != null and not Rules.flag("pvp_on"):
		return false                       # the board declared a truce night
	if sender == target_id:
		return false                       # hitting yourself is not a hunt
	if dmg <= 0 or dmg > PVP_MAX_HIT:
		return false                       # a hero cannot swing for more than any blade
	if not peers.has(sender) and sender != 1:
		return false                       # not on this floor
	if not peers.has(target_id) and target_id != 1:
		return false
	if Pact.pacted(sender, target_id, pacts):
		return false                       # a sworn truce: the swing passes through
	return Teams.can_hurt(team_of(sender), team_of(target_id))

@rpc("authority", "call_remote", "reliable")
func recv_pvp_hit(dmg: int, from_team: int, from_id: int, fx: float, fy: float) -> void:
	pvp_hit_received.emit(dmg, from_team, from_id, fx, fy)

# ---- THE PACT: a temporary truce between two rivals -------------------------
##
## Two crawlers who would rather stab the Gatekeeper than each other can swear a
## PACT while they stand close. It is hold-fire only - no XP, no bank, no shared
## loot - and it snaps the instant the prize is gone, they drift apart, or either
## breaks it. The HOST is the sole authority on who is pacted to whom (same as the
## team table): a client can ASK for a truce, but only the host's pacts table makes
## one real, and only the host's table says a swing may pass through.
##
## THE EXIT GUARANTEE lives in Game.gd: while a pact is sworn the floor waives its
## toll and elite locks for the pact, and when the pact breaks every route opens, so
## all N members leave by N doors. Pact.gd holds the pure rule; this is the wire.

## Where a crawler stands, as the host sees it (the host's own body is local_state).
func peer_pos(id: int) -> Vector2:
	if id == my_id():
		var ls: Dictionary = local_state
		return Vector2(float(ls.get("x", 0.0)), float(ls.get("y", 0.0)))
	var st: Dictionary = peers.get(id, {})
	return Vector2(float(st.get("x", 0.0)), float(st.get("y", 0.0)))

## The truce needs two bodies close enough to mean it. The host double-checks the
## range the client claimed; unknown positions (offline, a demo ghost) are trusted.
func _pact_in_range(a: int, b: int) -> bool:
	var pa := peer_pos(a)
	var pb := peer_pos(b)
	if pa == Vector2.ZERO and pb == Vector2.ZERO:
		return true
	return pa.distance_to(pb) <= Pact.PACT_RANGE * 1.6

## --- queries (any peer, against the mirrored table) ---
func pact_partner(id: int) -> int:
	return Pact.partner(id, pacts)

func pact_harmless(a: int, b: int) -> bool:
	return Pact.harmless(a, b, pacts)

## --- the local verbs Game.gd calls; a client routes them to the host ---
func propose_pact(target: int) -> void:
	if target <= 0 or target == my_id():
		return
	if mode == "host":
		_host_pact_propose(my_id(), target)
	elif mode == "client" and connected:
		_pact_propose.rpc_id(1, target)

func accept_pact(proposer: int) -> void:
	if mode == "host":
		_host_pact_accept(my_id(), proposer)
	elif mode == "client" and connected:
		_pact_accept.rpc_id(1, proposer)

func break_my_pact(reason: String) -> void:
	var other := pact_partner(my_id())
	if other == 0:
		return
	if mode == "host":
		_host_pact_break(my_id(), other, reason)
	elif mode == "client" and connected:
		_pact_break.rpc_id(1, reason)

## --- the host settles every vow ---
@rpc("any_peer", "call_remote", "reliable")
func _pact_propose(target: int) -> void:
	if mode != "host":
		return
	_host_pact_propose(multiplayer.get_remote_sender_id(), target)

func _host_pact_propose(proposer: int, target: int) -> void:
	if target <= 0 or target == proposer:
		return
	if Pact.partner(proposer, pacts) != 0 or Pact.partner(target, pacts) != 0:
		return                                   # both already sworn to someone else
	if not _pact_in_range(proposer, target):
		return                                   # drifted apart; the vow needs them near
	pending_pact[proposer] = target
	recv_pact_offer.rpc_id(target, proposer)

@rpc("any_peer", "call_remote", "reliable")
func _pact_accept(proposer: int) -> void:
	if mode != "host":
		return
	_host_pact_accept(multiplayer.get_remote_sender_id(), proposer)

func _host_pact_accept(accepter: int, proposer: int) -> void:
	if pending_pact.get(proposer) != accepter:
		return                                   # no such offer on the table
	pending_pact.erase(proposer)
	if Pact.partner(proposer, pacts) != 0 or Pact.partner(accepter, pacts) != 0:
		return
	if not _pact_in_range(proposer, accepter):
		return
	var p := Pact.form(pacts, proposer, accepter, 0.0, floor_num, _pact_next_id)
	_pact_next_id += 1
	recv_pact_formed.rpc(proposer, accepter)     # tell every crawler on the floor
	pact_formed.emit(proposer, accepter)
	pacts_changed.emit()

@rpc("any_peer", "call_remote", "reliable")
func _pact_break(reason: String) -> void:
	if mode != "host":
		return
	var breaker := multiplayer.get_remote_sender_id()
	_host_pact_break(breaker, pact_partner(breaker), reason)

func _host_pact_break(breaker: int, other: int, reason: String) -> void:
	if other == 0:
		return
	var p := Pact.break_pair(pacts, breaker, other)
	if p.is_empty():
		return
	pending_pact.erase(breaker)
	recv_pact_broken.rpc(breaker, other, reason)
	pact_broken.emit(breaker, other, reason)
	pacts_changed.emit()

## The Gatekeeper fell: every truce on the floor expires at once and the guaranteed
## exits open. Host-only; clients hear it through recv_pact_broken.
func expire_pacts(reason: String) -> void:
	if mode != "host" or pacts.is_empty():
		return
	var all := Pact.break_all(pacts)
	for p in all:
		var m: Array = p.get("members", [])
		if m.size() == 2:
			recv_pact_broken.rpc(int(m[0]), int(m[1]), reason)
			pact_broken.emit(int(m[0]), int(m[1]), reason)
	pacts.clear()
	pending_pact.clear()
	pacts_changed.emit()

@rpc("authority", "call_remote", "reliable")
func recv_pact_offer(from: int) -> void:
	pact_offer.emit(from)

@rpc("authority", "call_remote", "reliable")
func recv_pact_formed(a: int, b: int) -> void:
	pact_formed.emit(a, b)
	pacts_changed.emit()

@rpc("authority", "call_remote", "reliable")
func recv_pact_broken(a: int, b: int, reason: String) -> void:
	pact_broken.emit(a, b, reason)
	pacts_changed.emit()

## The crawler that was just dropped was ours to know about: their own client reports
## the death (health is client-owned), the host checks the killer was really on the
## floor and really was a rival, and only then pays out.
@rpc("any_peer", "call_remote", "reliable")
func pvp_died(killer: int, victim: int, carried: int, xp: int, victim_name: String) -> void:
	if mode != "host":
		return
	if multiplayer.get_remote_sender_id() != victim:
		return                             # only the dead may report their own death
	if not vet_pvp(killer, victim, 1):
		return
	var gold := Teams.spoils(carried)
	var bonus := Teams.bounty_xp(xp)
	if gold <= 0 and bonus <= 0:
		return
	if killer == my_id():
		spoils_received.emit(gold, bonus, victim_name)
	else:
		recv_spoils.rpc_id(killer, gold, bonus, victim_name)

@rpc("authority", "call_remote", "reliable")
func recv_spoils(gold: int, xp: int, victim: String) -> void:
	spoils_received.emit(gold, xp, victim)

## Host -> everyone: here is the team table for this drop.
func push_teams() -> void:
	if mode != "host":
		return
	teams = rebuild_teams()
	if peers.size() > 1:
		rpc("recv_teams", teams)
	teams_changed.emit()

@rpc("authority", "call_remote", "reliable")
func recv_teams(table: Dictionary) -> void:
	teams = table
	teams_changed.emit()

## The drop roster for the floor as it stands. Deterministic: sorted ids, so every
## peer computes the same table and a fireteam keeps its block when someone joins.
func rebuild_teams() -> Dictionary:
	return Teams.assign_mode(member_ids(), drop_mode, clampi(fire_team, FIRE_TEAM_MIN, FIRE_TEAM))

## Host -> everyone: the floor's drop mode changed; re-seat every crawler.
func set_drop_mode(m: String) -> void:
	if mode != "host":
		return
	if not (m in DROP_MODES):
		return
	drop_mode = m
	push_teams()

func drop_label() -> String:
	match drop_mode:
		"campaign":
			return "CAMPAIGN CO-OP - four crawlers, one descent, nobody hunts anybody"
		"solo":
			return "SOLO DROP - every crawler is a rival"
		"teams":
			if fire_team > FIRE_TEAM_MIN:
				return "FIRE TEAMS OF %d" % clampi(fire_team, FIRE_TEAM_MIN, FIRE_TEAM)
			return "LONE CRAWLERS - raise TEAM to squad up"
		_:
			return "MIXED - squads of %d, lone crawlers fill the rest" % clampi(fire_team, FIRE_TEAM_MIN, FIRE_TEAM)

func cycle_drop_mode() -> String:
	var i := DROP_MODES.find(drop_mode)
	set_drop_mode(DROP_MODES[(i + 1) % DROP_MODES.size()])
	return drop_mode

# ---- NPC FILL: pad a short roster so a big floor never feels empty ----
#
# The 64-seat free-for-all only breathes when it is full. If only 40 crawlers show
# up, seat the other 24 as NPC rivals so the floor reads as the crowd it promises.
# The host toggles it and the host seats them: the fill is a host decision (the
# host owns the floor), and the NPCs fight, die and drop loot through the SAME
# Player path a human uses - no new combat subsystem.
var npc_fill := false                    # host toggle: pad the roster to the cap

## How many NPC crawlers to seat so the roster reaches the floor's cap. Pure and
## testable: 0 when the toggle is off or the roster is already full.
func fill_plan(real_count: int) -> int:
	if not npc_fill:
		return 0
	return maxi(0, seat_cap() - real_count)

## The host sets the fireteam size (1..FIRE_TEAM). Re-seats everyone when a floor is live.
func set_fire_team(n: int) -> void:
	fire_team = clampi(n, FIRE_TEAM_MIN, FIRE_TEAM)
	if mode == "host":
		push_teams()

## The host flips the fill. Kept host-side; clients just render what the host seats.
func set_npc_fill(on: bool) -> void:
	npc_fill = on

## The host's empty party seats: on by default, because a team you asked for
## should not be a team you wait for. The crewmates step aside one by one as
## real crawlers join (the host re-plans on every roster change).
var party_fill := true

## How many AI crewmates hold the host's empty fireteam seats. Pure: 0 when off,
## when the team is a solo, or when real crawlers already fill every seat.
## `real` counts real crawlers on the host's team, the host included.
func party_plan(real: int) -> int:
	if not party_fill or fire_team <= FIRE_TEAM_MIN:
		return 0
	return maxi(0, fire_team - real)

func team_of(id: int) -> int:
	if teams.has(id):
		return int(teams[id])
	return Teams.UNASSIGNED

func my_team() -> int:
	return team_of(my_id())

@rpc("authority", "call_remote", "reliable")
func welcome(seed_value: int, fnum: int) -> void:
	floor_seed = seed_value
	floor_num = fnum
	welcomed.emit(seed_value, fnum)

@rpc("authority", "call_remote", "reliable")
func announce(id: int, info: Dictionary) -> void:
	peers[id] = info
	peer_joined.emit(id)

# ---- lifecycle -------------------------------------------------------------

func _on_peer_connected(id: int) -> void:
	peer_joined.emit(id)
	if mode != "host":
		return
	# hand the newcomer the floor everyone is standing on
	rpc_id(id, "welcome", floor_seed, floor_num)
	# and the drop's team table, rebuilt now that the roster grew
	push_teams()
	for pid in peers.keys():
		if int(pid) != id:
			rpc_id(id, "announce", int(pid), peers[pid])

func _on_peer_left(id: int) -> void:
	peers.erase(id)
	peer_left.emit(id)
	if mode == "host":
		push_teams()

func _on_connected() -> void:
	mode = "client"
	connected = true
	last_error = ""
	ask_save.rpc_id(1, GameState.identity())     # the line is up: ask the host for my save

func _on_failed() -> void:
	last_error = "connection failed"
	mode = "solo"
	connected = false

func _on_server_gone() -> void:
	last_error = "host left"
	mode = "solo"
	connected = false
	peers.clear()


## SERVER-BOUND SAVES. Every install carries a permanent player id (GameState.identity).
## A crawler on a client hands its whole save to the host, at most every SAVE_EVERY seconds
## (the latest copy waits and wins), and the host keeps one row per player id in
## user://server_saves.json on ITS disk. On every join the client asks for its row back and
## the newer copy wins either way: a host row younger than the local file is applied here,
## anything else re-sends the local copy so the server holds it. Trust note: the row is
## keyed by the id a client claims, which is fine for friends on a peer host and is what a
## dedicated server with accounts must replace before strangers play.
const LEDGER_PATH := "user://server_saves.json"
const SAVE_EVERY := 3.0
const SAVE_MAX := 262144               # bytes; a save is a few KB, this is a sanity fence
var ledger: Dictionary = {}            # host truth: player_id -> {at, save}
var _save_queued: Dictionary = {}
var _save_hold := 0.0

func _load_ledger() -> void:
	ledger = {}
	if not FileAccess.file_exists(LEDGER_PATH):
		return
	var f := FileAccess.open(LEDGER_PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(d) == TYPE_DICTIONARY:
		ledger = d

func _write_ledger() -> void:
	var f := FileAccess.open(LEDGER_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(ledger))
		f.close()

## Client -> host. Throttled: a copy inside the window waits in the queue.
func push_save(d: Dictionary) -> void:
	if mode != "client" or not connected:
		return
	if _save_hold > 0.0:
		_save_queued = d
		return
	_save_hold = SAVE_EVERY
	rpc_id(1, "give_save", d)

@rpc("any_peer", "call_remote", "reliable")
func give_save(d: Dictionary) -> void:
	if mode == "host":
		store_save(multiplayer.get_remote_sender_id(), d, true)

## Host truth. A copy replaces the row only when it is not OLDER than the one there,
## so a late packet cannot roll a crawler back. Returns whether the row changed.
func store_save(_peer_id: int, d: Dictionary, write: bool = true) -> bool:
	if typeof(d) != TYPE_DICTIONARY or String(d.get("pid", "")) == "":
		return false
	if JSON.stringify(d).length() > SAVE_MAX:
		return false
	var pid := String(d.get("pid", ""))
	var at := float(d.get("saved_at", 0.0))
	var row: Dictionary = ledger.get(pid, {})
	if not row.is_empty() and at < float(row.get("at", 0.0)):
		return false
	var fresh := row.is_empty()
	ledger[pid] = {"at": at, "save": d}
	if write:
		_write_ledger()
		if fresh:
			print("PARTY SAVE host now holds a row for a new crawler")
	return true

func row_of(pid: String) -> Dictionary:
	return ledger.get(pid, {})

## Client -> host on connect: here is my id, send back what you hold for it.
@rpc("any_peer", "call_remote", "reliable")
func ask_save(pid: String) -> void:
	if mode == "host":
		recv_save.rpc_id(multiplayer.get_remote_sender_id(), row_of(pid).get("save", {}))

@rpc("authority", "call_remote", "reliable")
func recv_save(d: Dictionary) -> void:
	if mode != "client":
		return
	var verdict := GameState.reconcile_save(d if typeof(d) == TYPE_DICTIONARY else {})
	print("PARTY SAVE client ", verdict)
	save_synced.emit(verdict)

## Party helpers. The host owns the pot, the floor seed and the peer table;
## clients only mirror what they are told.
func member_ids() -> Array:
	var ids: Array = peers.keys()
	ids.sort()
	if ids.is_empty():
		ids = [1]
	return ids

## Where this peer sits in the banking order (host is first).
func my_share_index() -> int:
	var ids: Array = member_ids()
	var i: int = ids.find(my_id())
	return maxi(0, i)

## Host -> everyone: the pot number changed.
func push_purse(total: int) -> void:
	if peers.size() > 1:
		rpc("recv_purse", total)
	else:
		purse_changed.emit(total)

@rpc("authority", "call_remote", "reliable")
func recv_purse(total: int) -> void:
	purse_changed.emit(total)

## Host -> everyone: the pot was banked, here is the split table.
func push_bank(shares: Array) -> void:
	if peers.size() > 1:
		rpc("recv_bank", shares)
	else:
		bank_received.emit(int(shares[0]) if shares.size() > 0 else 0)

@rpc("authority", "call_remote", "reliable")
func recv_bank(shares: Array) -> void:
	var i: int = my_share_index()
	bank_received.emit(int(shares[i]) if i < shares.size() else 0)

## Host -> everyone: floor 10 fell, so prestige is open for the whole party.
func push_prestige() -> void:
	if peers.size() > 1:
		rpc("recv_prestige")

@rpc("authority", "call_remote", "reliable")
func recv_prestige() -> void:
	GameState.prestige_unlocked = true
	GameState.save_game()

## CHAT: one line at a time, fanned to the party. The sender prints its own line so a
## lagged link never eats what you just said; everyone else hears it through chat_in.
## Returns false when there is no party to talk to, so the lobby can say so out loud.
func say(text: String) -> bool:
	var t: String = text.strip_edges().replace("\n", " ").replace("\r", " ")
	if t == "":
		return false
	if t.length() > 120:
		t = t.substr(0, 120)
	if not is_online():
		return false
	rpc("recv_chat", my_id(), t)
	return true

@rpc("any_peer", "call_remote", "reliable")
func recv_chat(pid: int, text: String) -> void:
	if not multiplayer.has_multiplayer_peer():
		return
	if pid == my_id():
		return
	chat_in.emit(pid, String(text).substr(0, 120))

## What a peer id looks like in the log. No handles yet, so a crawler is a number.
func name_of(pid: int) -> String:
	if pid == my_id():
		return "you"
	if pid == 1:
		return "host"
	return "crawler %d" % pid
