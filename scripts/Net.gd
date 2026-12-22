extends Node
const Boot := preload("res://scripts/Boot.gd")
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

const PORT := 7777
const TICK := 0.05
const MAX_PEERS := 4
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
	var e := p.create_server(port, MAX_PEERS)
	if e != OK:
		last_error = "server %d: %s" % [port, error_string(e)]
		return false
	multiplayer.multiplayer_peer = p
	mode = "host"
	peers.clear()
	# the host is peer 1 in Godot's high-level API
	peers[1] = local_state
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
		race_id: String, class_id: String, name: String, floor: int = 1) -> Dictionary:
	return {
		"x": snappedf(pos.x, 0.5), "y": snappedf(pos.y, 0.5),
		"fx": snappedf(facing.x, 0.01), "fy": snappedf(facing.y, 0.01),
		"look": look.duplicate(),
		"hp": hp, "mhp": max_hp,
		"race": race_id, "cls": class_id, "name": name, "floor": floor,
	}

func _process(delta: float) -> void:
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
			rpc("push_snapshot", peers)
		else:
			snapshot.emit(peers)

# ---- RPC surface -----------------------------------------------------------

@rpc("any_peer", "call_remote", "unreliable")
func push_state(state: Dictionary) -> void:
	if mode != "host":
		return
	var id := multiplayer.get_remote_sender_id()
	peers[id] = state
	snapshot.emit(peers)

@rpc("authority", "call_remote", "unreliable")
func push_snapshot(all_peers: Dictionary) -> void:
	if mode == "client":
		peers = all_peers
		snapshot.emit(peers)

## Host -> clients, 10 Hz: where every enemy stands and how alive it is.
func _publish_enemies() -> void:
	var table := {}
	for id in enemy_nodes.keys():
		var e = enemy_nodes[id]
		if not is_instance_valid(e) or e.ghost:
			enemy_nodes.erase(id)
			continue
		table[id] = e.wire()
	enemies = table
	if peers.size() > 1:
		rpc("push_enemies", enemies)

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

@rpc("any_peer", "call_remote", "reliable")
func hit_enemy(net_id: int, dmg: int, fx: float, fy: float) -> void:
	if mode != "host":
		return
	var e = enemy_of(net_id)
	if e:
		e.take_damage(dmg, Vector2(fx, fy))
		print("PARTY HOST applied %d dmg to enemy %d -> hp %d" % [dmg, net_id, e.health])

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
	for pid in peers.keys():
		if int(pid) != id:
			rpc_id(id, "announce", int(pid), peers[pid])

func _on_peer_left(id: int) -> void:
	peers.erase(id)
	peer_left.emit(id)

func _on_connected() -> void:
	mode = "client"
	connected = true
	last_error = ""

func _on_failed() -> void:
	last_error = "connection failed"
	mode = "solo"
	connected = false

func _on_server_gone() -> void:
	last_error = "host left"
	mode = "solo"
	connected = false
	peers.clear()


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
