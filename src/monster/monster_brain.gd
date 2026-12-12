class_name MonsterBrain
extends RefCounted
## The Tall One's mind (monster rules B, SP1-SP2, V3, V5, H5, CU, AM): what it
## is doing, where it is going and how fast. Its body and senses live in TallOne;
## this only decides, so it can be tested without a scene.

enum State { ROAM, LISTEN, INVESTIGATE, SEARCH, STALK, CHASE, CUT_OFF, AMBUSH, FROZEN }

const SPEED := {
	State.ROAM: 1.6, State.LISTEN: 0.0, State.INVESTIGATE: 2.4, State.SEARCH: 2.4, State.STALK: 1.2,
	State.CHASE: 4.4, State.CUT_OFF: 4.8, State.AMBUSH: 0.0, State.FROZEN: 0.0,
}
const GENTLE_SPEED := 0.8
const GENTLE_ALERT := 0.7
const FORGET := 0.15
const LOUD := 0.6
const FAINT := 0.15
const STALK_FROM := 0.4
const STALK_FAR := 9.0
const STALK_CLOSE := 5.0
const FACED := deg_to_rad(20.0)
const FACED_FOR := 0.5
const LOST_TO_CUT := 2.0
const GIVE_UP := 8.0
const CUT_TIME := 10.0
const CUT_BURST := 4.0
const SEARCH_TIME := 12.0
const AMBUSH_TIME := 20.0
const AMBUSH_AFTER := 60.0
const AMBUSH_SPRING := 3.0
const FREEZE := 0.6

var state := State.ROAM
var alert := 0.0
var target_id := -1
var last_known := Vector3.INF
var goal := Vector3.INF
var gentle := false

var _rng := RandomNumberGenerator.new()
var _time := 0.0
var _state_time := 0.0
var _unseen := 0.0
var _unsensed := 0.0
var _faced := 0.0
var _listen_in := 20.0
var _last_noise := {}
var _ambushed := false
var _arrived_at := 0.0


func _init(seed_value := 0) -> void:
	_rng.seed = seed_value
	_listen_in = _rng.randf_range(15.0, 25.0)


## The speed it moves at now (m/s).
func speed() -> float:
	var base: float = SPEED[state]
	if state == State.CUT_OFF and _state_time > CUT_BURST:
		base = SPEED[State.CHASE]
	return base * (GENTLE_SPEED if gentle else 1.0)


## One tick. `senses` holds:
##   heard: Array of {player_id, at, strength, kind}
##   seen: Array of {player_id, pos, strength, distance, facing: angle between their view and it}
##   beam_seen: {player_id, origin} or {}
##   beam_on_face: player id or -1
##   arrived: bool (reached `goal`)
##   pos: where it is
## and optional suggestions from TallOne: roam_goal, search_spot, intercept, ambush_spot (Vector3 or INF).
func update(delta: float, senses: Dictionary) -> State:
	_time += delta
	_state_time += delta
	var heard: Array = senses.get("heard", [])
	var seen: Array = senses.get("seen", [])
	var best_seen := _best(seen)
	var best_heard := _best(heard)
	var rate := GENTLE_ALERT if gentle else 1.0

	# Alert rises while it sees someone and fades when it senses nothing.
	if not best_seen.is_empty():
		alert += Senses.alert_rate(best_seen.distance, Senses.LIT_RANGE) * best_seen.strength * rate * delta
		_track(best_seen.player_id, best_seen.pos)
		_unseen = 0.0
		_unsensed = 0.0
	else:
		_unseen += delta
		if best_heard.is_empty():
			_unsensed += delta
			alert -= FORGET * delta
	if not best_heard.is_empty():
		_unsensed = 0.0
		var at: Vector3 = best_heard.at
		var repeated: bool = not _last_noise.is_empty() and _time - float(_last_noise.time) < 3.0 and at.distance_to(_last_noise.at) < 3.0
		if best_heard.strength > LOUD or repeated:
			alert += 0.35 * rate
		_last_noise = {"time": _time, "at": at}
		if best_seen.is_empty():
			_track(best_heard.player_id, at)
	alert = clampf(alert, 0.0, 1.0)

	# A beam in its face: it freezes, then shrieks and comes.
	var dazzled: int = senses.get("beam_on_face", -1)
	if dazzled >= 0 and state != State.FROZEN and state != State.CHASE:
		target_id = dazzled
		_enter(State.FROZEN)
		return state
	if state == State.FROZEN:
		if _state_time >= FREEZE:
			alert = 1.0
			_enter(State.CHASE)
		return state

	if alert >= 1.0 and state != State.CHASE and state != State.CUT_OFF:
		_enter(State.CHASE)

	match state:
		State.CHASE:
			goal = last_known
			if _unsensed >= GIVE_UP:
				alert = minf(alert, 0.6)
				_enter(State.SEARCH)
				goal = last_known
			elif _unseen >= LOST_TO_CUT and senses.get("intercept", Vector3.INF) != Vector3.INF:
				_enter(State.CUT_OFF)
				goal = senses.intercept
		State.CUT_OFF:
			if not best_seen.is_empty():
				_enter(State.CHASE)
			elif _state_time >= CUT_TIME or senses.get("arrived", false) or _unsensed >= GIVE_UP:
				_enter(State.SEARCH)
				goal = last_known
		State.STALK:
			goal = last_known
			if not best_seen.is_empty() and absf(float(best_seen.facing)) <= FACED:
				_faced += delta
			else:
				_faced = 0.0
			var close: bool = not best_seen.is_empty() and float(best_seen.distance) < STALK_CLOSE
			if _faced >= FACED_FOR or close:
				alert = 1.0
				_enter(State.CHASE)
			elif alert < STALK_FROM:
				_enter(State.SEARCH)
		State.AMBUSH:
			goal = senses.get("ambush_spot", goal)
			var near: bool = not best_seen.is_empty() and float(best_seen.distance) <= AMBUSH_SPRING
			if near:
				alert = 1.0
				_enter(State.CHASE)
			elif _state_time >= AMBUSH_TIME:
				_enter(State.ROAM)
		_:
			_calm(delta, senses, best_seen, best_heard)
	return state


## Roaming, listening, investigating, searching: the states before it is sure.
func _calm(delta: float, senses: Dictionary, best_seen: Dictionary, best_heard: Dictionary) -> void:
	# Half-noticed someone far away who is not looking: it stalks them.
	if not best_seen.is_empty() and alert >= STALK_FROM and float(best_seen.distance) > STALK_FAR and absf(float(best_seen.facing)) > deg_to_rad(30.0):
		_enter(State.STALK)
		goal = last_known
		return
	var beam: Dictionary = senses.get("beam_seen", {})
	if not best_heard.is_empty() and float(best_heard.strength) > FAINT:
		_enter(State.INVESTIGATE)
		goal = best_heard.at
		return
	if not beam.is_empty():
		_enter(State.INVESTIGATE)
		target_id = beam.player_id
		goal = beam.origin
		return
	match state:
		State.INVESTIGATE:
			if senses.get("arrived", false):
				_enter(State.SEARCH)
				goal = senses.get("search_spot", goal)
		State.SEARCH:
			if _unsensed >= SEARCH_TIME:
				_enter(State.ROAM)
				goal = senses.get("roam_goal", goal)
			elif senses.get("arrived", false):
				goal = senses.get("search_spot", goal)
		State.LISTEN:
			if _state_time >= _listen_for():
				_enter(State.ROAM)
				goal = senses.get("roam_goal", goal)
		_:
			var spot: Vector3 = senses.get("ambush_spot", Vector3.INF)
			if spot != Vector3.INF and not _ambushed and _time >= AMBUSH_AFTER:
				_ambushed = true
				_enter(State.AMBUSH)
				goal = spot
				return
			_listen_in -= delta
			if _listen_in <= 0.0:
				_listen_in = _rng.randf_range(15.0, 25.0)
				_enter(State.LISTEN)
			elif goal == Vector3.INF or senses.get("arrived", false):
				goal = senses.get("roam_goal", goal)


func _listen_for() -> float:
	return 2.0 + 2.0 * fposmod(float(_listen_in) * 0.37, 1.0)


func _enter(new_state: State) -> void:
	if new_state != state:
		state = new_state
		_state_time = 0.0
		_faced = 0.0


func _track(player_id: int, at: Vector3) -> void:
	target_id = player_id
	last_known = at


static func _best(found: Array) -> Dictionary:
	var best := {}
	for entry: Dictionary in found:
		if best.is_empty() or float(entry.strength) > float(best.strength):
			best = entry
	return best
