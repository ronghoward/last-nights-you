extends GutTest
## Flashlight battery rules F2-F4.


func test_charge_stays_in_bounds_and_lockout_is_consistent() -> void:
	var gen := func(rng: RandomNumberGenerator, size: float) -> Array:
		var steps := []
		for i in int(5 + size * 400):
			steps.append([rng.randf_range(-1.0, 20.0), rng.randf() < 0.6])
		return steps
	Prop.check(self, "battery", gen, func(steps: Array) -> String:
		var battery := Battery.new()
		for step: Array in steps:
			battery.tick(step[0], step[1])
			if battery.charge < 0.0 or battery.charge > 1.0:
				return "charge %f" % battery.charge
			if battery.locked_out and battery.charge >= Battery.RELIGHT:
				return "locked out with charge"
		return "", 60)


func test_drains_then_relights_after_recharging() -> void:
	var battery := Battery.new()
	assert_false(battery.tick(Battery.DRAIN_TIME * 0.99, true))
	assert_true(battery.tick(Battery.DRAIN_TIME * 0.02, true), "dies by itself")
	assert_false(battery.can_light())
	battery.tick(Battery.RECHARGE_TIME * Battery.RELIGHT * 1.01, false)
	assert_true(battery.can_light())


func test_long_battery_lasts_longer() -> void:
	var battery := Battery.new()
	battery.capacity = 1.5
	assert_false(battery.tick(Battery.DRAIN_TIME * 1.2, true))
