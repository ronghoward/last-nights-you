class_name Senses
extends RefCounted
## What the Tall One can hear and see (monster rules H1-H5, V1-V5, VM4).
## Pure functions: line of sight is checked by the caller and passed in.

## It hears 50% farther than the old past selves did.
const HEAR := 1.5
const LISTEN_BONUS := 1.5
const HIDING := 0.4
const VENT_LEAD := 1.2
const FLOOR_FACTOR: Array[float] = [1.0, 0.33, 0.1]
const VIEW_HALF := deg_to_rad(55.0)
const NEAR := 1.8
const DARK_RANGE := 14.0
const LIT_RANGE := 18.0
const BEAM_RANGE := 30.0
const BEAM_STRENGTH := 0.7


## How strongly a noise is heard, 0 when not at all. `route` is the route
## distance from the listener to the noise (INF when there is none).
static func hearing(listener: Vector3, at: Vector3, loudness: float, route: float, hiding: bool, listening: bool, in_vent := false) -> float:
	var apart := absi(HouseLayout.level_at(listener.y) - HouseLayout.level_at(at.y))
	var reach := loudness * FLOOR_FACTOR[mini(apart, 2)] * HEAR
	if listening:
		reach *= LISTEN_BONUS
	if hiding:
		reach *= HIDING
	# Sound leaks through walls a little: never farther than twice the straight line.
	var distance := minf(route, listener.distance_to(at) * 2.0)
	if reach <= 0.0 or distance > reach:
		return 0.0
	var strength := 1.0 - distance / reach
	return clampf(strength * (VENT_LEAD if in_vent else 1.0), 0.0, 1.0)


## How strongly it sees a target, 0 when not at all. `yaw` faces +Z at 0.
static func sight(eye: Vector3, yaw: float, target: Vector3, clear_line: bool, crouching: bool, moving: bool, lit: bool, hidden: bool) -> float:
	if hidden or not clear_line:
		return 0.0
	var to := target - eye
	var distance := to.length()
	if distance <= NEAR:
		return 1.0
	var reach := LIT_RANGE if lit else DARK_RANGE
	if crouching:
		reach *= 0.6
	if moving:
		reach *= 1.3
	if distance > reach or not in_view(yaw, to):
		return 0.0
	return clampf(1.0 - distance / reach, 0.0, 1.0)


static func in_view(yaw: float, to: Vector3) -> bool:
	var flat := Vector2(to.x, to.z)
	if flat.length() < 0.001:
		return true
	var facing := Vector2(sin(yaw), cos(yaw))
	return facing.angle_to(flat.normalized()) <= VIEW_HALF and facing.angle_to(flat.normalized()) >= -VIEW_HALF


## How fast alert rises while it sees someone (V3): 1.6/s close, 0.3/s at range.
static func alert_rate(distance: float, reach: float) -> float:
	return lerpf(1.6, 0.3, clampf((distance - 3.0) / maxf(reach - 3.0, 0.1), 0.0, 1.0))


## Points along a lit beam it might glimpse (V4): every 1.5 m up to the beam's range.
static func beam_points(beam: Dictionary) -> PackedVector3Array:
	var points := PackedVector3Array()
	if not beam.get("lit", false):
		return points
	var origin: Vector3 = beam.origin
	var direction: Vector3 = beam.direction
	var length: float = beam.range
	var along := 0.0
	while along <= length:
		points.append(origin + direction * along)
		along += 1.5
	return points


## Whether a beam is on its face (V5): its head inside the cone, within range.
static func beam_on_face(beam: Dictionary, head: Vector3) -> bool:
	if not beam.get("lit", false):
		return false
	var to: Vector3 = head - beam.origin
	var distance := to.length()
	if distance > beam.range or distance < 0.01:
		return false
	return (beam.direction as Vector3).angle_to(to) <= beam.angle
