class_name EchoBrain
extends RefCounted
## Decides whether a past self is dreaming, disturbed or awake.

enum State { ASLEEP, STIRRING, CHASING, SEARCHING, RETURNING, PONDERING }

const STIR := 0.4
const CALM := 0.15
const FADE := 0.3
const GIVE_UP := 2.0
## Eyes open, not yet moving: the player's chance to react.
const STARTLE := 1.2
## A chaser slows as sleep pulls it back.
const TIRE_AT := 5.0
const TIRED_AT := 9.0
const TIRED_PACE := 0.65
const SEARCH_TIME := 3.0
## How long it stands outside a hiding place, weighing the fingers round the edge.
const PONDER_TIME := 6.5

var state := State.ASLEEP
var suspicion := 0.0
## Seconds since a chaser last saw the player.
var unseen := 0.0
## Seconds since waking.
var awake_for := 0.0
## Seconds spent pondering outside the hiding place.
var pondered := 0.0
var _searched := 0.0


## `arrived`: reached the place a search, return, or pondering was heading for.
## `heard`: fresh noise from inside a hiding place it knows about.
func tick(delta: float, rate: float, sees_player: bool, arrived: bool, heard := false) -> State:
	if state == State.PONDERING:
		awake_for += delta
		unseen += delta
		pondered += delta
		if heard:
			wake()
		elif pondered >= PONDER_TIME - 0.0001:
			state = State.CHASING
			awake_for = 0.0
			unseen = 0.0
			pondered = 0.0
		return state
	if state == State.CHASING and heard:
		ponder()
		return state

	if state == State.CHASING:
		awake_for += delta
		unseen = 0.0 if sees_player else unseen + delta
		if unseen > GIVE_UP:
			state = State.SEARCHING
			suspicion = 0.8
			_searched = 0.0
		return state

	suspicion = clampf(suspicion + (rate if rate > 0.0 else -FADE) * delta, 0.0, 1.0)
	if suspicion >= 1.0 or (state == State.SEARCHING and sees_player):
		wake()
		return state
	match state:
		State.ASLEEP:
			if suspicion >= STIR:
				state = State.STIRRING
		State.STIRRING:
			if suspicion <= CALM:
				state = State.ASLEEP
		State.SEARCHING:
			if arrived:
				_searched += delta
				if _searched >= SEARCH_TIME:
					state = State.RETURNING
		State.RETURNING:
			if arrived:
				state = State.ASLEEP
	return state


func wake() -> void:
	state = State.CHASING
	suspicion = 1.0
	unseen = 0.0
	awake_for = 0.0


## Stops mid-chase to weigh a hiding place it knows about.
func ponder() -> void:
	state = State.PONDERING
	pondered = 0.0


func is_startled() -> bool:
	return state == State.CHASING and awake_for < STARTLE


## Share of full chase speed.
func chase_pace() -> float:
	if is_startled():
		return 0.0
	return lerpf(1.0, TIRED_PACE, clampf(inverse_lerp(TIRE_AT, TIRED_AT, awake_for), 0.0, 1.0))
