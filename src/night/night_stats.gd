class_name NightStats
extends RefCounted
## One night's numbers. Night fills them as it runs; RunState folds them in
## at the end. Insight comes from keys, the escape, and time spent near the
## Tall One without being seen (rules I1-I4).

const ESCAPE_INSIGHT := 4
const KEY_INSIGHT := 1
## Seconds of unseen closeness per Insight point, and the nightly cap.
const NEAR_STEP := 30.0
const NEAR_CAP := 150.0

var keys := 0
var unseen_near := 0.0
var deaths := 0
var catches := 0
var time := 0.0
var escaped := false


## Insight this night is worth.
func insight() -> int:
	var near := int(minf(NEAR_CAP, unseen_near) / NEAR_STEP)
	return (ESCAPE_INSIGHT if escaped else 0) + KEY_INSIGHT * maxi(0, keys) + near