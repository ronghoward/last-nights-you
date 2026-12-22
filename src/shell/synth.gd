class_name Synth
extends RefCounted
## Every sound in the game, made from sine waves and noise.

const RATE := 32000
## The rate the sounds were first tuned at. One-pole filter coefficients and
## sample-count ramps are converted from it, so every sound keeps its colour
## and only gains the top octave it was missing.
const TUNED_RATE := 16000.0
## White noise spreads its power over twice the band at the higher rate;
## this keeps filtered noise as loud as it was tuned.
const NOISE := 1.41421356


## A one-pole smoothing coefficient tuned at TUNED_RATE, for RATE.
static func _k(at_tuned: float) -> float:
	return 1.0 - pow(1.0 - at_tuned, TUNED_RATE / RATE)


static func all() -> Dictionary[StringName, AudioStreamWAV]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var made: Dictionary[StringName, AudioStreamWAV] = {}
	made[&"step"] = _wav(_wade(rng, 0.0))
	for i in range(1, 4):
		made[StringName("step_%d" % i)] = _wav(_wade(rng, float(i)))
	made[&"deck_step"] = _wav(_soft_step(rng))
	made[&"hum"] = _wav(_hum(rng), true)
	made[&"settle"] = _wav(_balls(rng, 0.9, 22, 0.4))
	made[&"wet_step"] = _wav(_wet_step(rng))
	made[&"rattle"] = _wav(_balls(rng, 0.75, 46, 0.55))
	made[&"jump"] = _wav(_push_off(rng))
	made[&"land"] = _wav(_thump(rng))
	made[&"click"] = _wav(_noise_hit(rng, 0.04, 120.0, 0.6, 0.5))
	made[&"jingle"] = _wav(_jingle(rng), true)
	made[&"rasp"] = _wav(_rasp(rng), true)
	made[&"chime"] = _wav(_notes([[0.0, 659.3], [0.16, 987.8], [0.32, 1318.5]], 2.0, 2.6, 0.32))
	made[&"title"] = _wav(_notes([
		[0.0, 440.0], [0.0, 220.0], [0.8, 523.3], [1.6, 659.3], [2.4, 622.3], [3.2, 493.9], [3.2, 174.6], [4.0, 523.3],
		[4.8, 440.0], [6.4, 349.2], [6.4, 146.8], [7.2, 440.0], [8.0, 523.3], [8.8, 493.9], [9.6, 415.3], [9.6, 164.8], [11.2, 329.6],
	], 13.6, 1.3, 0.22), true)
	made[&"stir"] = _wav(_clicks(rng))
	made[&"wake"] = _wav(_shriek(rng, 1.5, 0.6))
	made[&"caught"] = _wav(_shriek(rng, 1.1, 0.8))
	made[&"death"] = _wav(_collapse(rng))
	made[&"escape"] = _wav(_notes([[0.0, 440.0], [0.12, 554.4], [0.24, 659.3], [0.36, 880.0], [0.5, 1108.7]], 2.8, 1.6, 0.24))
	made[&"breath"] = _wav(_breath(rng), true)
	made[&"gasp"] = _wav(_gasp(rng))
	made[&"scream"] = _wav(_scream(rng))
	made[&"wet"] = _wav(_wet(rng), true)
	made[&"alarm"] = _wav(_alarm(), true)
	made[&"drone"] = _wav(_drone(), true)
	made[&"dread"] = _wav(_dread(rng), true)
	made[&"wind"] = _wav(_wind(rng), true)
	made[&"rung"] = _wav(_noise_hit(rng, 0.09, 45.0, 0.85, 0.45))
	made[&"vent_bang"] = _wav(_sheet_metal(rng, 0.7, [143.0, 311.0, 587.0, 911.0], 0.55))
	made[&"grate"] = _wav(_sheet_metal(rng, 0.45, [420.0, 1130.0, 1870.0], 0.35))
	made[&"claw_scrape"] = _wav(_claw_scrape(rng), true)
	made[&"monster_breath"] = _wav(_monster_breath(rng), true)
	made[&"joint_crack"] = _wav(_joint_crack(rng))
	made[&"roar"] = _wav(_roar(rng))
	made[&"wail"] = _wav(_wail(rng))
	made[&"boss"] = _wav(_boss(rng), true)
	made[&"sniff"] = _wav(_sniff(rng))
	made[&"slide_rush"] = _wav(_slide_rush(rng), true)
	made[&"splash"] = _wav(_splash(rng))
	made[&"slide_kick"] = _wav(_slide_kick(rng))
	return made


## Rushing down a wet plastic tube (CR14): a hollow roar of water and air,
## with the seams thudding past. Loops.
static func _slide_rush(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var seconds := 4.0
	var out := _buffer(seconds)
	var low := 0.0
	var band := 0.0
	var hiss := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var white := rng.randf_range(-1.0, 1.0)
		low += (white - low) * _k(0.04)
		band += (white - band) * _k(0.25)
		hiss = (white - band) * 0.25
		# The tube resonates: a slow wobble, and a thud at each seam.
		var swell := 0.75 + 0.25 * sin(TAU * t / 2.0) * sin(TAU * t / 0.5 + 0.7)
		var seam := exp(-30.0 * fposmod(t, 0.25)) * 0.5
		var edge := clampf(minf(t, seconds - t) / 0.3, 0.0, 1.0)
		out[i] = (low * 4.0 * swell + (band - low) * 0.9 + hiss * 0.6 + low * seam * 3.0) * edge * 0.55
	return out


## Shooting out into a pool: a slap, then the water falling back.
static func _splash(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := _buffer(1.6)
	var low := 0.0
	var band := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var white := rng.randf_range(-1.0, 1.0)
		low += (white - low) * _k(0.08)
		band += (white - band) * _k(0.4)
		var slap := exp(-22.0 * t) * low * 3.0
		var spray := exp(-3.0 * t) * (band - low) * 0.9 * (0.6 + 0.4 * sin(TAU * t * 7.0 + rng.randf() * 0.3))
		var drips := 0.0
		if rng.randf() < 0.0015 * exp(-1.5 * t):
			drips = rng.randf_range(0.3, 0.7)
		out[i] = slap + spray + drips * band
	return out


## A heel against a plastic tube: a dull boom that rings round the tube.
static func _slide_kick(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := _buffer(0.8)
	var low := 0.0
	for i in out.size():
		var t := float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) - low) * _k(0.05)
		var body := sin(TAU * 92.0 * t) * exp(-9.0 * t) * 0.7 + sin(TAU * 151.0 * t + 0.4) * exp(-12.0 * t) * 0.35
		out[i] = (body + low * exp(-30.0 * t) * 2.5) * minf(1.0, t * 400.0)
	return out


## A knock on thin sheet metal: a thud, then a few ringing, wobbling partials.
static func _sheet_metal(rng: RandomNumberGenerator, seconds: float, partials: Array, level: float) -> PackedFloat32Array:
	var out := _buffer(seconds)
	var low := 0.0
	for i in out.size():
		var t := float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) - low) * _k(0.2)
		var ring := 0.0
		for k in partials.size():
			var f: float = partials[k] * (1.0 + 0.004 * sin(TAU * 7.0 * t + k))
			ring += sin(TAU * f * t + k * 1.7) * exp(-t * (6.0 + k * 3.0)) / (1.0 + k * 0.6)
		out[i] = (low * NOISE * exp(-t * 60.0) * 1.4 + ring * 0.6) * level
	return out


## Cold air rising out of the pit: low rushing noise that swells and sags.
static func _wind(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := _buffer(6.0)
	var low := 0.0
	var lower := 0.0
	for i in out.size():
		var t := float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) - low) * _k(0.035)
		lower += (low - lower) * _k(0.02)
		var swell := 0.6 + 0.4 * sin(TAU * t / 6.0) * sin(TAU * t / 3.0 + 1.1)
		# Seamless loop: fade the ends into each other.
		var edge := clampf(minf(t, 6.0 - t) / 0.4, 0.0, 1.0)
		out[i] = lower * 5.5 * swell * edge
	return out


static func _wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = bytes
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = samples.size()
	return stream


static func _buffer(seconds: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(int(seconds * RATE))
	return samples


static func _noise_hit(rng: RandomNumberGenerator, seconds: float, decay: float, softness: float, level: float) -> PackedFloat32Array:
	var out := _buffer(seconds)
	var low := 0.0
	var smooth := _k(softness)
	for i in out.size():
		low += (rng.randf_range(-1.0, 1.0) * NOISE - low) * smooth
		out[i] = low * exp(-decay * i / RATE) * level * 2.0
	return out


## Music-box notes: [start, pitch]. Tails wrap round so loops are seamless.
static func _notes(notes: Array, seconds: float, decay: float, level: float) -> PackedFloat32Array:
	var out := _buffer(seconds)
	var size := out.size()
	var length := mini(size, int(4.0 / decay * RATE))
	for note: Array in notes:
		var start := int(float(note[0]) * RATE)
		var step := TAU * float(note[1]) / RATE
		for i in length:
			var fade := exp(-decay * i / RATE) * minf(1.0, i / (40.0 * RATE / TUNED_RATE)) * level
			out[(start + i) % size] += (sin(step * i) + 0.35 * sin(step * i * 3.01) * exp(-6.0 * i / RATE)) * fade
	return out


## A wet, slapping footfall: a low body thud with a squelch on top of it.
## The echo's stride when it is awake and close.
static func _wet_step(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var k_0_3 := _k(0.3)
	var k_0_62 := _k(0.62)
	var out := _buffer(0.42)
	var low := 0.0
	var squelch := 0.0
	for i in out.size():
		var t := float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) * NOISE - low) * k_0_3
		squelch += (low - squelch) * k_0_62
		var thud := sin(TAU * (95.0 - 40.0 * t) * t) * exp(-16.0 * t)
		var slap := (low - squelch * 0.5) * exp(-26.0 * t) * 1.3
		var stick := rng.randf_range(-1.0, 1.0) * exp(-60.0 * t) * 0.5
		out[i] = (thud * 0.8 + slap + stick) * minf(1.0, t * 300.0) * 0.85
	return out


## A foot pushing off padded floor: a soft scrape with a low spring under it.
static func _push_off(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var k_0_45 := _k(0.45)
	var out := _buffer(0.3)
	var low := 0.0
	var phase := 0.0
	for i in out.size():
		var t := float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) * NOISE - low) * k_0_45
		phase += TAU * (210.0 - 90.0 * t) / RATE
		var scrape := (low - low * 0.35) * exp(-22.0 * t) * 0.5
		var spring := sin(phase) * exp(-15.0 * t) * 0.35
		out[i] = (scrape + spring) * minf(1.0, t * 400.0) * 0.8
	return out


## A body landing on padded floor: a dull boom with a slappable top.
static func _thump(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var k_0_28 := _k(0.28)
	var out := _buffer(0.4)
	var low := 0.0
	for i in out.size():
		var t := float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) * NOISE - low) * k_0_28
		var boom := sin(TAU * (78.0 - 30.0 * t) * t) * exp(-13.0 * t) * 0.85
		var slap := low * exp(-30.0 * t) * 0.7
		var grit := rng.randf_range(-1.0, 1.0) * exp(-70.0 * t) * 0.4
		out[i] = (boom + slap + grit) * minf(1.0, t * 300.0) * 0.9
	return out


## Hollow plastic balls knocking together.
static func _balls(rng: RandomNumberGenerator, seconds: float, knocks: int, level: float) -> PackedFloat32Array:
	var out := _buffer(seconds)
	for knock in knocks:
		var start := int(pow(rng.randf(), 1.4) * (seconds - 0.06) * RATE)
		var pitch := rng.randf_range(620.0, 1900.0)
		var loud := rng.randf_range(0.2, 1.0) * level * 0.5
		for i in int(0.05 * RATE):
			out[start + i] += (sin(TAU * pitch * i / RATE) + 0.5 * sin(TAU * pitch * 1.72 * i / RATE)) * exp(-95.0 * i / RATE) * minf(1.0, i / (8.0 * RATE / TUNED_RATE)) * loud
	return out


static func _jingle(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := _buffer(2.4)
	for shake: float in [0.0, 0.11, 0.2, 0.34, 1.15, 1.27]:
		var start := int(shake * RATE)
		var pitch := rng.randf_range(2300.0, 3500.0)
		for i in int(0.5 * RATE):
			out[start + i] += (sin(TAU * pitch * i / RATE) + 0.6 * sin(TAU * pitch * 1.51 * i / RATE)) * exp(-13.0 * i / RATE) * 0.17
	return out


## Breath dragged through too many teeth.
static func _rasp(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var k_0_35 := _k(0.35)
	var k_0_08 := _k(0.08)
	var out := _buffer(4.0)
	var low := 0.0
	var slow := 0.0
	for i in out.size():
		var t := float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) * NOISE - low) * k_0_35
		slow += (low - slow) * k_0_08
		var draw := pow(maxf(0.0, sin(TAU * t / 4.0)), 1.5) + 0.6 * pow(maxf(0.0, -sin(TAU * t / 4.0)), 2.0)
		var flutter := 0.45 + 0.55 * pow(absf(sin(TAU * 13.0 * t)), 3.0)
		out[i] = (low - slow) * draw * flutter * 0.85
	return out


static func _clicks(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := _buffer(0.9)
	var at := 0.0
	while at < 0.8:
		var start := int(at * RATE)
		for i in int(0.03 * RATE):
			out[start + i] += sin(TAU * 320.0 * i / RATE) * exp(-130.0 * i / RATE) * 0.6 + rng.randf_range(-0.3, 0.3) * exp(-260.0 * i / RATE)
		at += rng.randf_range(0.035, 0.09)
	return out


static func _shriek(rng: RandomNumberGenerator, seconds: float, level: float) -> PackedFloat32Array:
	var k_0_6 := _k(0.6)
	var out := _buffer(seconds)
	var phase := 0.0
	var other := 0.0
	var air := 0.0
	for i in out.size():
		var t := float(i) / out.size()
		var pitch := 430.0 + 620.0 * sin(minf(1.0, t * 3.0) * PI / 2) - 380.0 * t * t
		phase += TAU * pitch * (1.0 + 0.05 * sin(TAU * 27.0 * t * seconds)) / RATE
		other += TAU * pitch * 1.06 * (1.0 + 0.07 * sin(TAU * 34.0 * t * seconds)) / RATE
		air += (rng.randf_range(-1.0, 1.0) * NOISE - air) * k_0_6
		var voice := sin(phase + 1.8 * sin(other)) * 0.55 + sin(other * 0.5) * 0.25 + air * 0.4
		out[i] = voice * minf(1.0, t * 14.0) * pow(1.0 - t, 1.3) * level
	return out


## What is left of a felled past self: a shriek falling into paper and dust.
static func _collapse(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := _buffer(1.3)
	var phase := 0.0
	for i in out.size():
		var t := float(i) / 1.3
		var pitch := 700.0 - 520.0 * minf(1.0, t * 1.8)
		phase += TAU * pitch / RATE
		var voice := sin(phase) * 0.4 + sin(phase * 2.02) * 0.15
		var grit := rng.randf_range(-1.0, 1.0) * 0.5
		var envelope := minf(1.0, t * 20.0) * exp(-t * 3.4) * (1.0 - smoothstep_f(0.75, 1.3, t))
		out[i] = (voice * (1.0 - smoothstep_f(0.3, 1.1, t)) + grit * smoothstep_f(0.1, 0.6, t)) * envelope
	return out


static func smoothstep_f(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _breath(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var k_0_22 := _k(0.22)
	var out := _buffer(3.0)
	var low := 0.0
	for i in out.size():
		var t := float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) * NOISE - low) * k_0_22
		out[i] = low * (pow(maxf(0.0, sin(TAU * t / 3.0)), 2.0) + 0.7 * pow(maxf(0.0, -sin(TAU * t / 3.0)), 3.0)) * 1.1
	return out


static func _alarm() -> PackedFloat32Array:
	var out := _buffer(1.0)
	for i in out.size():
		var t := float(i) / RATE
		var hit := exp(-9.0 * fmod(t, 0.125)) if t < 0.5 else 0.0
		out[i] = (sin(TAU * 1174.0 * t) + 0.6 * sin(TAU * 1568.0 * t)) * hit * 0.3
	return out


## Whole cycles per loop, so it never clicks.
static func _drone() -> PackedFloat32Array:
	var out := _buffer(8.0)
	for i in out.size():
		var t := float(i) / RATE
		out[i] = (sin(TAU * 55.0 * t) * 0.4 + sin(TAU * 55.25 * t) * 0.35 + sin(TAU * 82.5 * t) * 0.2 * (1.0 + sin(TAU * t / 4.0))
			+ sin(TAU * 220.5 * t) * 0.035 * (1.0 + sin(TAU * t / 8.0))) * 0.5
	return out


static func _dread(rng: RandomNumberGenerator) -> PackedFloat32Array:
	## One heartbeat cycle, deep and body-heavy: sub thump, chest slap, a
	## wet rattle at the edges. Pitched up by Sound as danger climbs, so the
	## same loop becomes a pounding or a flutter.
	var out := _buffer(1.0)
	for i in out.size():
		var t := float(i) / RATE
		var beat := exp(-11.0 * t) + 0.8 * (exp(-14.0 * (t - 0.26)) if t > 0.26 else 0.0)
		var sub := sin(TAU * (46.0 - 14.0 * t) * t) * beat
		var slap := (sin(TAU * 88.0 * t) + 0.5 * sin(TAU * 131.0 * t)) * exp(-24.0 * t) * 0.5
		var rattle := rng.randf_range(-1.0, 1.0) * exp(-40.0 * t) * 0.18
		out[i] = (sub * 0.95 + slap + rattle) * minf(1.0, t * 150.0) * 0.9
	return out


## Slow, wet dragging: the sound of something heavy moving through the dark.
## Loops under an awake echo, closer than the rasp, farther than the step.
static func _wet(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var k_0_3 := _k(0.3)
	var k_0_9 := _k(0.9)
	var out := _buffer(5.0)
	var low := 0.0
	var drag := 0.0
	for i in out.size():
		var t := float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) * NOISE - low) * k_0_3
		drag += (low - drag) * k_0_9
		# Two slow swells per loop, so it breathes rather than drones.
		var swell := pow(maxf(0.0, sin(TAU * t / 2.5)), 1.6) + 0.6 * pow(maxf(0.0, sin(TAU * (t / 2.5) + 2.1)), 2.0)
		var squelch := (low - drag * 0.7) * 2.2
		var slide := sin(TAU * (38.0 + 12.0 * sin(TAU * t / 5.0)) * t) * 0.3
		out[i] = (squelch * 0.5 + slide) * swell * 0.7
	return out


## A breath snatched in terror: sharp inhale, held, ragged exhale. One-shot.
static func _gasp(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var k_0_4 := _k(0.4)
	var k_0_5 := _k(0.5)
	var out := _buffer(1.6)
	var low := 0.0
	var mid := 0.0
	for i in out.size():
		var t := float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) * NOISE - low) * k_0_4
		mid += (low - mid) * k_0_5
		var phase := t / 1.6
		var draw := exp(-2.6 * phase) * minf(1.0, phase * 18.0)
		var flutter := 0.5 + 0.5 * pow(absf(sin(TAU * 17.0 * t)), 2.0)
		out[i] = (low - mid * 0.4) * draw * flutter * 1.4
	return out


## The echo's cry when it finds you: a wet, layered shriek with a throat
## underneath it. Louder and uglier than the wake shriek.
static func _scream(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var k_0_75 := _k(0.75)
	var out := _buffer(1.4)
	var phase := 0.0
	var throat := 0.0
	var air := 0.0
	for i in out.size():
		var t := float(i) / out.size()
		var pitch := 520.0 + 760.0 * minf(1.0, t * 2.6) - 300.0 * t * t
		phase += TAU * pitch * (1.0 + 0.09 * sin(TAU * 31.0 * t * 1.4)) / RATE
		throat += TAU * (pitch * 0.5 + 40.0 * sin(TAU * 9.0 * t)) / RATE
		air += (rng.randf_range(-1.0, 1.0) * NOISE - air) * k_0_75
		var voice := sin(phase + 2.4 * sin(throat)) * 0.6 + sin(throat * 0.5) * 0.35 + air * 0.55
		out[i] = voice * minf(1.0, t * 18.0) * pow(1.0 - t, 1.1) * 0.95
	return out


## A foot wading through balls: a shove of plastic against plastic, a burst of
## knocks that thins out, and the hiss of balls sliding over each other.
## `variant` changes the mix so no two steps in a row sound alike.
static func _wade(rng: RandomNumberGenerator, variant: float) -> PackedFloat32Array:
	var seconds := 0.36 + 0.04 * variant
	var out := _balls(rng, seconds, 14 + int(variant) * 3, 0.5)
	var low := 0.0
	var k := _k(0.5)
	var shove := 0.25 + 0.08 * variant
	for i in out.size():
		var t := float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) * NOISE - low) * k
		var hiss := (rng.randf_range(-1.0, 1.0) - low) * 0.12 * exp(-9.0 * t)
		var body := low * exp(-18.0 * t) * shove
		out[i] += (hiss + body) * minf(1.0, t * 200.0)
	return out


## A socked foot on padded vinyl: soft, dull, with a little squeak now and then.
static func _soft_step(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := _buffer(0.28)
	var low := 0.0
	var k := _k(0.2)
	var squeak := rng.randf_range(900.0, 1400.0)
	for i in out.size():
		var t := float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) * NOISE - low) * k
		var thud := sin(TAU * (120.0 - 60.0 * t) * t) * exp(-24.0 * t) * 0.6
		var pad := low * exp(-30.0 * t) * 0.9
		var squeal := sin(TAU * squeak * t * (1.0 + 0.2 * t)) * exp(-40.0 * absf(t - 0.05)) * 0.05
		out[i] = (thud + pad + squeal) * minf(1.0, t * 500.0)
	return out


## Hooked nails dragged over a hard floor: a bright gritty scrape with a slow
## drag under it, the knuckle-walk stride of something three metres tall.
static func _claw_scrape(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var k_0_5 := _k(0.5)
	var k_0_12 := _k(0.12)
	var out := _buffer(1.2)
	var low := 0.0
	var drag := 0.0
	var grit := 0.0
	for i in out.size():
		var t := float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) * NOISE - low) * k_0_5
		drag += (low - drag) * k_0_12
		grit += (rng.randf_range(-1.0, 1.0) * NOISE - grit) * _k(0.8)
		var swell := pow(maxf(0.0, sin(TAU * t / 1.2)), 1.3)
		# A ring where the nail catches and lets go.
		var catch := sin(TAU * rng.randf_range(2400.0, 3400.0) * t) * exp(-40.0 * t) * 0.15 * swell
		out[i] = (drag * 1.6 + (low - drag) * 0.8 + grit * 0.3) * swell * 0.8 + catch
	return out


## The Tall One breathing: deep, wet, slow - twice the depth of the player's
## breath, with a rattle in the chest on the way in.
static func _monster_breath(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var k_0_18 := _k(0.18)
	var k_0_06 := _k(0.06)
	var out := _buffer(4.8)
	var low := 0.0
	var chest := 0.0
	for i in out.size():
		var t := float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) * NOISE - low) * k_0_18
		chest += (low - chest) * k_0_06
		var cycle := t / 2.4
		var phase := fmod(cycle, 1.0)
		var in_breath := pow(maxf(0.0, sin(TAU * phase)), 1.4)
		var out_breath := 0.7 * pow(maxf(0.0, sin(TAU * phase + PI)), 2.0)
		var rattle := (rng.randf_range(-1.0, 1.0) * NOISE - chest) * 0.4 * in_breath
		out[i] = (low * (in_breath + out_breath) + rattle) * 1.5
	return out


## The roar in your face: a chest-deep growl torn by a fast flutter in the
## throat, a hoarse scream over it, and breath all the way through.
static func _roar(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := _buffer(2.3)
	var k_air := _k(0.55)
	var k_chest := _k(0.12)
	var growl := 0.0
	var tear := 0.0
	var air := 0.0
	var chest := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var whole := float(i) / out.size()
		var swell := minf(1.0, t * 9.0) * pow(1.0 - whole, 0.7)
		var pitch := 62.0 + 46.0 * minf(1.0, t * 4.0) - 34.0 * whole + 5.0 * sin(TAU * 5.3 * t)
		growl += TAU * pitch / RATE
		tear += TAU * (pitch * 6.1 + 60.0 * sin(growl * 0.5)) / RATE
		var hiss := rng.randf_range(-1.0, 1.0) * NOISE
		air += (hiss - air) * k_air
		chest += (hiss - chest) * k_chest
		var flutter := 0.55 + 0.45 * sin(TAU * (27.0 + 6.0 * whole) * t)
		var throat := sin(growl + 1.9 * sin(growl * 0.5)) * 0.6 + sin(growl * 2.0 + 1.2 * sin(growl)) * 0.35
		var scream := sin(tear + 2.2 * sin(growl * 2.0)) * 0.3 * minf(1.0, t * 3.0)
		out[i] = clampf((throat + scream * flutter + air * 0.75 * flutter + chest * 1.5) * swell * 1.35, -0.98, 0.98)
	return out


## The Screamer's scream (CR16): a long, high, human wail that climbs, cracks
## and wavers down, hoarse air through it and a low throat underneath.
static func _wail(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := _buffer(2.4)
	var k_air := _k(0.6)
	var phase := 0.0
	var throat := 0.0
	var air := 0.0
	var jitter := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var whole := float(i) / out.size()
		jitter += (rng.randf_range(-1.0, 1.0) - jitter) * 0.002
		var pitch := 610.0 + 520.0 * minf(1.0, t * 3.2) - 420.0 * whole * whole + 38.0 * sin(TAU * 6.3 * t) + 90.0 * jitter
		# The voice cracks up half an octave for a moment, a third of the way in.
		pitch *= 1.0 + 0.5 * smoothstep_f(0.3, 0.34, whole) * (1.0 - smoothstep_f(0.42, 0.5, whole))
		phase += TAU * pitch / RATE
		throat += TAU * pitch * 0.25 / RATE
		air += (rng.randf_range(-1.0, 1.0) * NOISE - air) * k_air
		# An open "aah": strong low harmonics and a bright edge.
		var voice := sin(phase) * 0.5 + sin(phase * 2.0) * 0.32 + sin(phase * 3.0) * 0.22 + sin(phase * 4.0 + 0.6) * 0.12 + sin(phase * 6.0) * 0.06
		var swell := minf(1.0, t * 10.0) * pow(1.0 - whole, 0.6)
		out[i] = clampf((voice * (0.8 + 0.2 * sin(throat)) + air * (0.5 + 0.4 * whole) + sin(throat) * 0.18) * swell, -0.98, 0.98)
	return out


## The chase music (CR17): 150 beats a minute in D minor, four bars that loop.
## A kick on every beat, a snare on two and four, hats on the off-beats, a
## distorted sixteenth-note bass, a brass stab on each bar and strings
## trembling a falling line over it all.
static func _boss(rng: RandomNumberGenerator) -> PackedFloat32Array:
	const BEAT := 0.4
	const ROOTS: Array[float] = [73.42, 73.42, 58.27, 65.41]
	const LINE: Array[float] = [587.33, 698.46, 659.26, 554.37, 587.33, 440.0, 466.16, 554.37]
	var out := _buffer(BEAT * 16.0)
	var bass := 0.0
	var lead := [0.0, 0.0, 0.0]
	var last_noise := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var beat := int(t / BEAT)
		var in_beat := t - beat * BEAT
		var bar := beat / 4
		var sixteenth := int(t / (BEAT / 4.0))
		var in_sixteenth := t - sixteenth * BEAT / 4.0
		var noise := rng.randf_range(-1.0, 1.0)
		# Kick: a falling thump on every beat.
		var kick := sin(TAU * (45.0 * in_beat + 3.0 * (1.0 - exp(-30.0 * in_beat)))) * exp(-9.0 * in_beat)
		# Snare on two and four.
		var snare := 0.0
		if beat % 2 == 1:
			snare = noise * exp(-14.0 * in_beat) * 0.45 + sin(TAU * 185.0 * in_beat) * exp(-20.0 * in_beat) * 0.3
		# Hats on the off-beats, bright: the noise's own edge.
		var off := in_beat - BEAT / 2.0
		var hat := (noise - last_noise) * exp(-60.0 * off) * 0.12 if off >= 0.0 else 0.0
		last_noise = noise
		# Bass: sixteenths on the bar's root, jumping the octave.
		var root: float = ROOTS[bar % 4]
		bass += (root * (2.0 if sixteenth % 4 == 2 else 1.0)) / RATE
		var saw := fmod(bass, 1.0) * 2.0 - 1.0
		var low := clampf(saw * exp(-7.0 * in_sixteenth) * 1.8, -0.7, 0.7)
		# Brass stab on each bar's downbeat.
		var in_bar := t - bar * BEAT * 4.0
		var stab := signf(sin(TAU * root * 2.0 * in_bar)) * exp(-3.5 * in_bar) * 0.12
		# Strings: three detuned voices, trembling.
		var note: float = LINE[int(t / (BEAT * 2.0)) % 8]
		var strings := 0.0
		for v in 3:
			lead[v] = fmod(lead[v] + note * (1.0 + 0.004 * (v - 1)) / RATE, 1.0)
			strings += (lead[v] * 2.0 - 1.0)
		strings *= 0.06 * (0.6 + 0.4 * sin(TAU * 12.0 * t))
		out[i] = clampf((kick * 0.9 + snare + hat + low * 0.5 + stab + strings) * 0.8, -0.98, 0.98)
	return out


## Two short wet pulls of air through no nose at all.
static func _sniff(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := _buffer(0.62)
	var low := 0.0
	var k := _k(0.45)
	for i in out.size():
		var t := float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) * NOISE - low) * k
		var pull := pow(maxf(0.0, sin(PI * clampf(t / 0.2, 0.0, 1.0))), 1.5) + 0.8 * pow(maxf(0.0, sin(PI * clampf((t - 0.28) / 0.3, 0.0, 1.0))), 1.5)
		out[i] = low * pull * (0.8 + 0.2 * sin(TAU * 43.0 * t)) * 1.5
	return out


## A dry snap: knuckles and tendons moving too fast, like a door hinge of bone.
static func _joint_crack(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := _buffer(0.35)
	for snap: float in [0.0, rng.randf_range(0.06, 0.12)]:
		var start := int(snap * RATE)
		var pitch := rng.randf_range(700.0, 1100.0)
		for i in int(0.06 * RATE):
			var t := float(i) / RATE
			out[start + i] += (sin(TAU * pitch * t * (1.0 - 1.5 * t)) + 0.5 * sin(TAU * pitch * 2.3 * t)) \
				* exp(-90.0 * t) * minf(1.0, i / (6.0 * RATE / TUNED_RATE)) * 0.7
			out[start + i] += rng.randf_range(-0.4, 0.4) * exp(-220.0 * t)
	return out


## A failing fluorescent ballast: mains hum at 120 Hz with ragged harmonics,
## and a gritty buzz riding on top. Whole cycles in the loop, so it never clicks.
static func _hum(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := _buffer(1.0)
	var grit := 0.0
	var k := _k(0.5)
	for i in out.size():
		var t := float(i) / RATE
		var mains := sin(TAU * 120.0 * t) * 0.5 + sin(TAU * 240.0 * t) * 0.3 + sin(TAU * 360.0 * t) * 0.16 + sin(TAU * 600.0 * t) * 0.06
		grit += (rng.randf_range(-1.0, 1.0) * NOISE - grit) * k
		var buzz := clampf(sin(TAU * 120.0 * t) * 6.0, -1.0, 1.0) * 0.07
		out[i] = (mains * 0.6 + buzz + grit * 0.05 * (0.6 + 0.4 * sin(TAU * 120.0 * t))) * 0.5
	return out
