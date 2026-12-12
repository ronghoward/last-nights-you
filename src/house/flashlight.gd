class_name Flashlight
extends SpotLight3D
## A torch in your hand: a narrow warm beam that sags and stutters as the battery fails.

const RANGE := 18.0
const ANGLE := 28.0
const ENERGY := 4.2

var battery: Battery
var lit := false
## Gentler flicker with Reduce flashing.
var calm := false
var fill := OmniLight3D.new()
var _time := 0.0
var _dip := 0.0


func setup(new_battery: Battery) -> void:
	battery = new_battery


func _ready() -> void:
	light_color = Color(1.0, 0.92, 0.80)
	light_energy = ENERGY
	spot_range = RANGE
	spot_angle = ANGLE
	spot_angle_attenuation = 1.1
	shadow_enabled = true
	light_volumetric_fog_energy = 1.6
	fill.light_color = Color(1.0, 0.86, 0.66)
	fill.light_energy = 0.35
	fill.omni_range = 3.5
	add_child(fill)
	set_on(false)


func set_on(on: bool) -> void:
	lit = on
	visible = on
	fill.visible = on


## Where the beam reaches, for anything that watches for light.
func beam() -> Dictionary:
	return {"origin": global_position, "direction": -global_basis.z, "range": spot_range, "angle": deg_to_rad(spot_angle), "lit": lit}


func _process(delta: float) -> void:
	if not lit or battery == null:
		return
	_time += delta
	var level := 0.55 + 0.45 * clampf(battery.charge / Battery.LOW, 0.0, 1.0) if battery.is_low() else 1.0
	if battery.is_low():
		# The weaker it gets, the more often it stutters.
		var odds := lerpf(0.2, 2.5, 1.0 - battery.charge / Battery.LOW)
		if randf() < odds * delta:
			_dip = randf_range(0.15, 0.4)
		_dip = maxf(0.0, _dip - delta)
		if _dip > 0.0:
			level *= 0.65 if calm else randf_range(0.05, 0.4)
	light_energy = ENERGY * level
	fill.light_energy = 0.35 * level
