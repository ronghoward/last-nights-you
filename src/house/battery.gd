class_name Battery
extends RefCounted
## The flashlight's charge: drains while lit, creeps back while dark.

const DRAIN_TIME := 180.0
const RECHARGE_TIME := 360.0
const LOW := 0.2
const RELIGHT := 0.1

var charge := 1.0
## Ran flat and still too weak to light again.
var locked_out := false
## Changed by Habits: how much longer a full charge lasts.
var capacity := 1.0


## Returns true on the moment the light dies by itself.
func tick(delta: float, on: bool) -> bool:
	delta = maxf(0.0, delta)
	if on and not locked_out:
		charge = maxf(0.0, charge - delta / (DRAIN_TIME * capacity))
		if charge <= 0.0:
			locked_out = true
			return true
	elif not on or locked_out:
		charge = minf(1.0, charge + delta / RECHARGE_TIME)
		if locked_out and charge >= RELIGHT:
			locked_out = false
	return false


func can_light() -> bool:
	return not locked_out and charge > 0.0


func is_low() -> bool:
	return charge < LOW


func is_empty() -> bool:
	return charge <= 0.0
