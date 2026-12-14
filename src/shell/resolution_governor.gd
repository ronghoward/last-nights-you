class_name ResolutionGovernor
extends RefCounted
## Auto resolution for Detailed graphics: keeps every effect and sets the
## internal 3D resolution (the upscaler fills the screen) so a night holds the
## Frame rate limit with the GPU about TARGET busy, not pinned at 100%.
##
## Metal reports no GPU time, so the governor measures it: every PROBE_EVERY
## seconds Main lifts the frame cap for a moment (`probing`), and the frame
## time it gets uncapped is what a frame really costs. Its share of the
## budget is the GPU load; the resolution is moved towards TARGET load, on the
## rough rule that cost follows the pixel count (scale squared). Between
## probes, a second that misses the limit outright steps down at once.

## The share of each frame's budget the GPU should be busy.
const TARGET := 0.75
## Probe loads inside this band leave the resolution alone.
const LOW := 0.60
const HIGH := 0.85
## Seconds between probes (the first comes sooner).
const PROBE_EVERY := 6.0
const FIRST_PROBE := 2.0
## Uncapped frames skipped before measuring, then seconds measured.
const PROBE_SKIP := 3
const PROBE_TIME := 0.5
## A capped second this far over budget is a miss.
const MISS := 1.15

var scale := 1.0
var min_scale := 0.5
var max_scale := 1.0
var step := 0.05
## Seconds per frame the night aims for (1 / Frame rate limit).
var budget := 1.0 / 60.0
## True while the cap should be lifted for a measurement.
var probing := false
## The last measured GPU load (share of the budget), for the FPS readout.
var load := 0.0

var _until_probe := FIRST_PROBE
var _skip := 0
var _time := 0.0
var _frames := 0


## Lines of the window: the 3D resolution moves between `low_lines` and
## `high_lines` (both clamped to the window) in steps of `step_lines`.
func configure(window_lines: float, low_lines: float, high_lines: float, step_lines: float, fps: int) -> void:
	var lines := maxf(window_lines, 1.0)
	max_scale = clampf(high_lines / lines, 0.25, 1.0)
	min_scale = clampf(low_lines / lines, 0.25, max_scale)
	step = maxf(step_lines / lines, 0.01)
	budget = 1.0 / float(fps) if fps > 0 else 0.0
	scale = clampf(scale, min_scale, max_scale)
	probing = false
	_until_probe = FIRST_PROBE
	_time = 0.0
	_frames = 0


## True when there is a limit to hold (Unlimited means full resolution).
func active() -> bool:
	return budget > 0.0 and min_scale < max_scale


## Feed one frame; returns true when `scale` changed. Main lifts the cap while
## `probing` is true and restores it after.
func update(delta: float) -> bool:
	if not active():
		probing = false
		if scale != max_scale:
			scale = max_scale
			return true
		return false
	if probing:
		return _probe_frame(delta)
	_until_probe -= delta
	if _until_probe <= 0.0:
		probing = true
		_skip = PROBE_SKIP
		_time = 0.0
		_frames = 0
		return false
	_time += delta
	_frames += 1
	if _time < 1.0:
		return false
	var average := _time / _frames
	_time = 0.0
	_frames = 0
	if average > budget * MISS:
		# Missing the limit outright: at least a step down now, the probe refines.
		load = average / budget
		return _change_to(minf(_aim(load), scale - step))
	return false


func _probe_frame(delta: float) -> bool:
	if _skip > 0:
		_skip -= 1
		return false
	_time += delta
	_frames += 1
	if _time < PROBE_TIME:
		return false
	load = (_time / _frames) / budget
	probing = false
	_until_probe = PROBE_EVERY
	_time = 0.0
	_frames = 0
	if load > HIGH or load < LOW:
		return _change_to(_aim(load))
	return false


## The scale that would bring `measured` load to TARGET, if cost follows pixels.
func _aim(measured: float) -> float:
	return scale * sqrt(TARGET / maxf(measured, 0.01))


func _change_to(value: float) -> bool:
	# Whole steps from the top, so small wobbles do not resize the buffers.
	var steps := roundf((max_scale - clampf(value, min_scale, max_scale)) / step)
	var next := clampf(max_scale - steps * step, min_scale, max_scale)
	if absf(next - scale) < 0.001:
		return false
	scale = next
	return true
