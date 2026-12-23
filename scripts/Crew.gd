extends Node
const Defs := preload("res://scripts/Defs.gd")
## CREW - the AI crawlers that fill an empty roster.
##
## The rule this file lives by: a crew bot is a PLAYER first. It walks the same
## Player node, swings the same weapon, casts the same spells, and dies the same
## death. The brain below only ever speaks through the owner's `ai` dictionary -
## the exact same dictionary its _physics_process reads from the keyboard - so
## there is no second combat system here. A second combat system is how a game
## starts lying about what your swing actually did.
##
## Two moods, one bot:
##   ALLY   - escorts the human, helps kill anything near them, loots by magnet.
##   OUTLAW - turns on the human. A grudge (the human killed this bot on an
##            earlier floor) or a small roll of dice per floor earns the turn.
##            An outlaw joins the "enemies" group so the player's swing resolves
##            against it through the exact same code path as a monster.

var owner_player = null
var entry := {}
var outlaw := false
var ffa := false                        # free-for-all fill bot: nobody is safe
var human = null
var _target = null
var _ffa_foe = null                      # the current FFA prey (monster or rival)
var _ffa_cd := 0.0                       # rival-swipe cooldown
var _acc := 0.0
var _outlaw_cd := 0.0
var _greeted := false
var _chat_t := 4.0
var _last_line := ""

func brain(p, roster_slice: Dictionary) -> void:
	owner_player = p
	entry = roster_slice
	p.is_bot = true

func _retarget() -> void:
	human = _find_human()
	_target = null
	if ffa:
		_ffa_foe = _find_ffa_foe()
		return
	if outlaw or human == null:
		return
	var best := INF
	for e in owner_player.get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.get("ghost") == true:
			continue
		var de: float = owner_player.global_position.distance_to(e.global_position)
		if de > 430.0:
			continue
		# help where it hurts: an enemy on top of the human outscores a closer one
		var dh: float = e.global_position.distance_to(human.global_position)
		var score := de - (130.0 if dh < 170.0 else 0.0)
		if score < best:
			best = score
			_target = e

func _physics_process(delta: float) -> void:
	if owner_player == null or not is_instance_valid(owner_player):
		return
	if not owner_player.is_inside_tree() or owner_player.health <= 0:
		return
	_outlaw_cd = maxf(0.0, _outlaw_cd - delta)
	_ffa_cd = maxf(0.0, _ffa_cd - delta)
	_acc += delta
	if _acc >= 0.3:
		_acc = 0.0
		_retarget()
	_act()
	_chat_t -= delta
	if _chat_t <= 0.0:
		_chat_t = randf_range(5.0, 9.0)
		_speak(false)

func _act() -> void:
	var ai: Dictionary = owner_player.ai
	ai.atk = false
	ai.dash = false
	ai.spell = false
	ai.race = false
	if owner_player.health <= 0:
		ai.dir = Vector2.ZERO
		return
	if ffa:
		_act_ffa(ai)
	elif outlaw:
		_act_outlaw(ai)
	elif _target != null and is_instance_valid(_target):
		_act_fight(ai, _target.global_position, 150.0)
	elif human != null and is_instance_valid(human):
		_act_escort(ai)
	else:
		ai.dir = Vector2.ZERO

# ---- FREE-FOR-ALL: the fill brain. Nobody is safe, so prey is whatever bleeds
# closest - a monster or a rival crawler. Monsters die to the owner's real swing;
# a rival crawler is swiped through their own damage path, the same way an outlaw
# ambush lands, so armor, iframes and death all behave exactly as they should.
func _act_ffa(ai: Dictionary) -> void:
	if _ffa_foe == null or not is_instance_valid(_ffa_foe) or _ffa_foe.get("ghost") == true:
		_retarget()
	if _ffa_foe == null or not is_instance_valid(_ffa_foe):
		_wander(ai)
		return
	var foe_pos: Vector2 = _ffa_foe.global_position
	var to: Vector2 = foe_pos - owner_player.global_position
	var dist: float = to.length()
	if dist > 1.0:
		ai.face = to.normalized()
	if not _ffa_foe.is_in_group("player"):
		_act_fight(ai, foe_pos, 150.0)          # a monster: the owner's real swing
		return
	# a rival crawler: close the gap, then swipe on a cooldown
	if dist > 80.0:
		ai.dir = to.normalized()
	elif dist < 46.0:
		ai.dir = -to.normalized()
	else:
		ai.dir = Vector2.ZERO
	if dist < 100.0 and _ffa_cd <= 0.0:
		_ffa_cd = randf_range(0.8, 1.4)
		if _ffa_foe.has_method("take_damage"):
			_ffa_foe.take_damage(randi_range(5, 11), owner_player.global_position)

## The nearest thing that bleeds: a monster or a rival crawler, whichever is
## closer. In a free-for-all every other crawler on the floor is prey.
func _find_ffa_foe():
	var best = null
	var best_d := 520.0
	for e in owner_player.get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.get("ghost") == true:
			continue
		var de: float = owner_player.global_position.distance_to(e.global_position)
		if de < best_d:
			best_d = de
			best = e
	for p in owner_player.get_tree().get_nodes_in_group("player"):
		if p == owner_player or not is_instance_valid(p) or p.health <= 0:
			continue
		var dp: float = owner_player.global_position.distance_to(p.global_position)
		if dp < best_d:
			best_d = dp
			best = p
	return best

## No prey in sight: drift toward loot so the floor still reads as alive.
func _wander(ai: Dictionary) -> void:
	var best = null
	var best_d := 600.0
	for l in owner_player.get_tree().get_nodes_in_group("loot"):
		if not is_instance_valid(l):
			continue
		var dl: float = owner_player.global_position.distance_to(l.global_position)
		if dl < best_d:
			best_d = dl
			best = l
	if best != null:
		var to: Vector2 = best.global_position - owner_player.global_position
		if to.length() > 24.0:
			ai.dir = to.normalized()
			ai.face = to.normalized()
			return
	ai.dir = Vector2.ZERO

func _act_outlaw(ai: Dictionary) -> void:
	if human == null or not is_instance_valid(human):
		ai.dir = Vector2.ZERO
		return
	var to: Vector2 = human.global_position - owner_player.global_position
	var dist: float = to.length()
	if dist > 1.0:
		ai.face = to.normalized()
	if dist > 95.0:
		ai.dir = to.normalized()
	elif dist < 55.0:
		ai.dir = -to.normalized()
	else:
		ai.dir = Vector2.ZERO
	if dist < 130.0 and _outlaw_cd <= 0.0:
		_outlaw_cd = randf_range(0.9, 1.5)
		# the ambush lands on the human's own damage path: armor, iframes and
		# death all behave exactly as they do against a monster
		human.take_damage(randi_range(6, 12), owner_player.global_position)
		if Juice != null:
			Juice.number(owner_player.get_parent(), owner_player.global_position + Vector2(0, -32), "AMBUSH!", Color(1.0, 0.42, 0.35), 13)

func _act_fight(ai: Dictionary, target_pos: Vector2, reach: float) -> void:
	var to: Vector2 = target_pos - owner_player.global_position
	var dist: float = to.length()
	if dist > 1.0:
		ai.face = to.normalized()
	if dist > reach * 0.72:
		ai.dir = to.normalized()
	elif dist < reach * 0.4:
		ai.dir = -to.normalized()
	else:
		ai.dir = Vector2.ZERO
	if dist <= reach:
		ai.atk = not owner_player._atk_latch
		ai.spell = owner_player.spell_cd <= 0.0
		ai.race = owner_player.race_cd <= 0.0
	if dist > 170.0 and owner_player._dash_cd <= 0.0 and randf() < 0.025:
		ai.dash = true

func _act_escort(ai: Dictionary) -> void:
	if human == null or not is_instance_valid(human):
		ai.dir = Vector2.ZERO
		return
	var phase := float(owner_player.get_instance_id() % 628) / 100.0
	var anchor: Vector2 = human.global_position + Vector2.RIGHT.rotated(phase) * 92.0
	var to: Vector2 = anchor - owner_player.global_position
	if to.length() > 26.0:
		ai.dir = to.normalized()
		ai.face = to.normalized()
	else:
		ai.dir = Vector2.ZERO
		var back: Vector2 = human.global_position - owner_player.global_position
		if back.length() > 1.0:
			ai.face = back.normalized()

func _find_human():
	for p in owner_player.get_tree().get_nodes_in_group("player"):
		if p != owner_player and not p.is_bot:
			return p
	return null

func _speak(_force: bool) -> void:
	if ffa:
		return                                # rivals don't chat; they just swing
	if human == null or not is_instance_valid(human):
		return
	var key := "idle"
	if not _greeted:
		_greeted = true
		key = "grudge" if (outlaw and _has_grudge()) else ("outlaw" if outlaw else "idle")
	elif outlaw:
		key = "grudge" if (_has_grudge() and randf() < 0.4) else "outlaw"
	elif int(entry.get("crawls", 0)) >= 3 and randf() < 0.5:
		key = "memory"
	var pool: Array = Defs.CREW_CHAT.get(key, Defs.CREW_CHAT["idle"])
	if pool.is_empty():
		return
	var line := String(pool[randi() % pool.size()])
	if line == _last_line and pool.size() > 1:
		line = String(pool[(randi() + 1) % pool.size()])
	_last_line = line
	var col := Color(1.0, 0.5, 0.42) if outlaw else Color(0.72, 0.84, 1.0)
	if Juice != null:
		Juice.number(owner_player.get_parent(), owner_player.global_position + Vector2(0, -36), line, col, 13)

func _has_grudge() -> bool:
	var g = entry.get("grudge", {})
	return g is Dictionary and not g.is_empty()
