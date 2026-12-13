class_name CoopRules
extends RefCounted
## Pure co-op rules (C1-C5). Unit 4 calls these from Night's respawn and loss
## paths; unit 3 only tests them. No nodes, no network, no globals.

## Seconds before a caught player respawns next to their partner.
const CAUGHT_RESPAWN := 10.0


## Where a caught player comes back: next to their partner if the partner is
## alive, otherwise the night's start point.
static func respawn_point(dead_id: int, players: Dictionary, start: Vector3, _nav: NavGraph = null) -> Vector3:
	for id: Variant in players:
		if int(id) != dead_id and players[id].get("alive", false):
			return players[id].get("pos", start)
	return start


## The night is lost only when every player is caught at once.
static func is_night_lost(players: Dictionary) -> bool:
	if players.is_empty():
		return false
	for id: Variant in players:
		if players[id].get("alive", true):
			return false
	return true