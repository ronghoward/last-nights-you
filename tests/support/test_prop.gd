extends GutTest


func test_shrinks_to_the_smallest_failure() -> void:
	var property := func(v: int) -> String: return "too big" if v >= 10 else ""
	assert_eq(Prop.smallest(9731, "too big", property, Prop.shrink_int)[0], 10)
