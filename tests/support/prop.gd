class_name Prop
extends RefCounted
## Minimal property-based testing: generate, check, shrink, report the seed.
##
## A generator is func(rng: RandomNumberGenerator, size: float) -> Variant, where size runs 0..1.
## A shrinker is func(value) -> Array of simpler candidates.
## A property is func(value) -> String, empty when it holds.

const DEFAULT_SEED := 20261210
const MAX_SHRINKS := 200


static func check(test: GutTest, label: String, gen: Callable, property: Callable, runs := 100, shrink := Callable()) -> void:
	var base := DEFAULT_SEED
	if OS.has_environment("PROP_SEED"):
		base = int(OS.get_environment("PROP_SEED"))
	for i in runs:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([base, label, i])
		var value: Variant = gen.call(rng, float(i) / maxf(1.0, runs - 1))
		var problem: String = property.call(value)
		if problem != "":
			var minimal := smallest(value, problem, property, shrink)
			test.fail_test("%s: %s\n  minimal input: %s\n  replay with PROP_SEED=%d (case %d)" % [
				label, minimal[1], str(minimal[0]).left(400), base, i])
			return
	test.pass_test("%s held for %d cases" % [label, runs])


static func smallest(value: Variant, problem: String, property: Callable, shrink: Callable) -> Array:
	if not shrink.is_valid():
		return [value, problem]
	var tries := 0
	var improved := true
	while improved and tries < MAX_SHRINKS:
		improved = false
		for candidate: Variant in shrink.call(value):
			tries += 1
			var result: String = property.call(candidate)
			if result != "":
				value = candidate
				problem = result
				improved = true
				break
	return [value, problem]


static func shrink_int(value: int) -> Array:
	var options := []
	for candidate: int in [0, value / 2, value - signi(value)]:
		if absi(candidate) < absi(value) and not options.has(candidate):
			options.append(candidate)
	return options
