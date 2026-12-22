extends Node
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

const PORT := 7777
const TICK := 0.05
const MAX_PEERS := 4

var mode := "solo"
var peers: Dictionary = {}          # peer_id -> state dict (host's table)
var floor_seed := 0
var floor_num := 1
var local_state: Dictionary = {}
var last_error := ""
var connected := false
var _acc := 0.0

func _ready() -> void:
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

func is_online() -> bool:
	return mode != "solo"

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
