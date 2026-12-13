class_name WorldSync
extends RefCounted
## The shared world of a co-op night. The host owns it and broadcasts EVENTs; the
## guest folds those EVENTs into its own copy (A1, A3). Pure state, so the fold can
## be tested without a connection; `session` is only set on the host, and a null
## session makes `broadcast` a no-op.

enum Event {
	KEY_FOUND = 0,
	DOOR_OPEN = 1,
	CAUGHT = 2,
	RESPAWN = 3,
	VOICE = 4,
	BALL_SPRAY = 5,
	NIGHT_WON = 6,
	NIGHT_LOST = 7,
	PARTNER_LEFT = 8,
	SNAP_BACK = 9,
}

const PLAYER_HOST := 0
const PLAYER_GUEST := 1

var seed_value := 0
var night := 1
## Key indexes already dug; gone for both (A4, R5).
var keys_found := {}
var door_open := false
## Player ids that reached the Waking Door (A5).
var escaped := {}
## Player ids currently caught, waiting to respawn (R1).
var caught := {}
## Player ids alive and able to act.
var alive := {}
## Set by Night on the host; null on the guest and in tests.
var session: NetSession


func setup(new_seed: int, new_night: int, player_ids: Array) -> void:
	seed_value = new_seed
	night = new_night
	keys_found = {}
	door_open = false
	escaped = {}
	caught = {}
	alive = {}
	for pid: Variant in player_ids:
		alive[int(pid)] = true
		caught[int(pid)] = false
		escaped[int(pid)] = false


# --- Host-side state changes ---------------------------------------------------

func mark_key_found(key_index: int) -> void:
	keys_found[key_index] = true


func open_door() -> void:
	door_open = true


func mark_caught(player_id: int) -> void:
	caught[player_id] = true
	alive[player_id] = false


func mark_respawn(player_id: int) -> void:
	caught[player_id] = false
	alive[player_id] = true


func mark_escaped(player_id: int) -> void:
	escaped[player_id] = true


## Send one EVENT to the guest (host only). A null session makes this a no-op.
func broadcast(kind: int, data: int) -> void:
	if session != null:
		session.send(Protocol.Kind.EVENT, [kind, data])


# --- Guest-side fold ----------------------------------------------------------

## Fold one host EVENT into this copy. Only the shared-state kinds change anything;
## the rest (voice, ball spray, night won/lost, partner left, snap back) are flow
## or presentation events Night handles from the message itself.
func apply(kind: int, data: int) -> void:
	match kind:
		Event.KEY_FOUND:
			mark_key_found(data)
		Event.DOOR_OPEN:
			open_door()
		Event.CAUGHT:
			mark_caught(data)
		Event.RESPAWN:
			mark_respawn(data)
		_:
			pass


# --- Queries -----------------------------------------------------------------

func is_alive(player_id: int) -> bool:
	return alive.get(player_id, false)


func is_caught(player_id: int) -> bool:
	return caught.get(player_id, false)


func has_escaped(player_id: int) -> bool:
	return escaped.get(player_id, false)


func keys_left(total_keys: int) -> int:
	var left := total_keys
	for key: Variant in keys_found:
		left -= 1
	return maxi(0, left)


## The players dictionary CoopRules expects: {id: {"alive": bool, "pos": Vector3}}.
## `positions` maps player id to where that player stands.
func players_view(positions: Dictionary) -> Dictionary:
	var view := {}
	for pid: Variant in alive:
		view[pid] = {"alive": alive[pid], "pos": positions.get(pid, Vector3.ZERO)}
	return view