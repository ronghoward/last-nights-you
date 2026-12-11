class_name Perception
extends RefCounted
## What a past self can notice. Pure functions of one moment.

const SIGHT := 7.5
const SIGHT_ECHO_LANTERN := 2.0
const SIGHT_PLAYER_LANTERN := 3.0
const CROUCH_SCALE := 0.6
const HALF_ANGLE := deg_to_rad(45.0)
const CLOSE_RATE := 1.1
const FAR_RATE := 0.25
const HEARD_CLOSE_RATE := 0.7
const HEARD_FAR_RATE := 0.2
const TOUCH := 1.1
const TOUCH_RATE := 8.0
const MUFFLED := 0.6
const SHADOW_MIN := 0.8
const SHADOW_REACH := 6.0
const ALARM_SCALE := 1.25


## A single moment, as seen by one past self.
class Moment:
	var echo_pos := Vector3.ZERO
	var echo_yaw := 0.0
	var echo_lantern := false
	var player_pos := Vector3.ZERO
	var player_crouching := false
	var player_lantern := false
	var player_hidden := false
	var noise := 0.0
	var clear_line := false
	var alarm := false


static func sight_range(m: Moment) -> float:
	var reach := SIGHT + (SIGHT_ECHO_LANTERN if m.echo_lantern else 0.0) + (SIGHT_PLAYER_LANTERN if m.player_lantern else 0.0)
	return reach * (CROUCH_SCALE if m.player_crouching else 1.0) * (ALARM_SCALE if m.alarm else 1.0)


static func sees(m: Moment) -> bool:
	if m.player_hidden or not m.clear_line:
		return false
	var to := _flat(m.player_pos - m.echo_pos)
	return to.length() <= sight_range(m) and (to.length() < 0.05 or absf(angle_difference(m.echo_yaw, atan2(to.x, to.z))) <= HALF_ANGLE)


## Suspicion gained per second.
static func suspicion_rate(m: Moment) -> float:
	if m.player_hidden:
		return 0.0
	var distance := _flat(m.player_pos - m.echo_pos).length()
	if distance < TOUCH and m.clear_line:
		return TOUCH_RATE
	var rate := 0.0
	if sees(m):
		rate = lerpf(CLOSE_RATE, FAR_RATE, distance / sight_range(m))
	var heard := m.noise * (1.0 if m.clear_line else MUFFLED) * (ALARM_SCALE if m.alarm else 1.0)
	if distance < heard:
		rate = maxf(rate, lerpf(HEARD_CLOSE_RATE, HEARD_FAR_RATE, distance / heard))
	return rate


static func is_shadowing(echo_pos: Vector3, echo_yaw: float, player_pos: Vector3, reach := SHADOW_REACH) -> bool:
	var to := _flat(player_pos - echo_pos)
	if to.length() < SHADOW_MIN or to.length() > reach:
		return false
	return Vector3(sin(echo_yaw), 0.0, cos(echo_yaw)).dot(to.normalized()) < -0.3


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
