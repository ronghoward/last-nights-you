class_name CoopRules
extends RefCounted
## Pure co-op rules (C1-C5). Unit 4 calls these from Night's respawn and loss
## paths; unit 3 only tests them. No nodes, no network, no globals.

## Seconds before a caught player wakes again.
const CAUGHT_RESPAWN := 10.0


## Where a co-op player wakes (CR9, I4-I6): at `spot` (where they were caught)
## if it is safe, else at their own last safe spot, else the night's start.
## Players are independent: the partner's position plays no part.
static func wake_point(spot: Vector3, last_safe: Vector3, start: Vector3, is_safe: Callable) -> Vector3:
	if spot != Vector3.INF and is_safe.call(spot):
		return spot
	if last_safe != Vector3.INF and is_safe.call(last_safe):
		return last_safe
	return start


## The night is lost only when every player is caught at once.
static func is_night_lost(players: Dictionary) -> bool:
	if players.is_empty():
		return false
	for id: Variant in players:
		if players[id].get("alive", true):
			return false
	return true