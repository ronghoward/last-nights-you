class_name Clutter
extends RefCounted
## Things children lost in the pit years ago, half-sunk in the balls: a
## shoe, a sock, a paper cup, a juice box, a dummy, a bear with one eye.
## Models sit on y = 0 (the surface) and are tilted as if they settled there.

const KINDS: Array[StringName] = [&"shoe", &"sock", &"cup", &"juice", &"dummy", &"bear", &"cup", &"sock", &"shoe"]
const SHOE_COLORS: Array[Color] = [Color(0.85, 0.85, 0.82), Color(0.9, 0.3, 0.55), Color(0.2, 0.3, 0.6), Color(0.15, 0.15, 0.16)]
const SOCK_COLORS: Array[Color] = [Color(0.9, 0.9, 0.86), Color(0.85, 0.75, 0.3), Color(0.5, 0.7, 0.9), Color(0.75, 0.4, 0.45)]


## Scatters a few things over a room's free floor. `pieces`: the room's furniture.
static func scatter(batch: MeshBatch, rng: RandomNumberGenerator, pieces: Array, origin: Vector3, surface_y: float) -> void:
	var count := rng.randi_range(2, 5)
	var tries := 0
	while count > 0 and tries < 40:
		tries += 1
		var spot := Vector3(rng.randf_range(0.7, HouseLayout.ROOM - 0.7), surface_y, rng.randf_range(0.7, HouseLayout.ROOM - 0.7))
		var clear := true
		for piece: Dictionary in pieces:
			var size: Vector3 = piece.size
			var at: Vector3 = piece.pos - origin
			if Vector2(at.x - spot.x, at.z - spot.z).length() < maxf(size.x, size.z) * 0.6 + 0.4:
				clear = false
				break
		if not clear:
			continue
		count -= 1
		var tilt := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.5, 0.5)) * Basis(Vector3.BACK, rng.randf_range(-0.4, 0.4))
		batch.at = Transform3D(tilt, spot)
		add(batch, KINDS[rng.randi_range(0, KINDS.size() - 1)], rng)
		batch.at = Transform3D.IDENTITY


static func add(b: MeshBatch, kind: StringName, rng: RandomNumberGenerator) -> void:
	match kind:
		&"shoe":
			var upper: Color = SHOE_COLORS[rng.randi_range(0, SHOE_COLORS.size() - 1)]
			b.cushion(Vector3(0, -0.02, 0), Vector3(0.09, 0.028, 0.2), 0.012, Color(0.92, 0.9, 0.86))
			b.cushion(Vector3(0, 0.02, -0.01), Vector3(0.082, 0.06, 0.17), 0.03, upper)
			b.cushion(Vector3(0, 0.045, -0.06), Vector3(0.07, 0.05, 0.06), 0.022, upper.darkened(0.15))
			b.box(Vector3(0, 0.052, 0.02), Vector3(0.05, 0.006, 0.07), Color(0.95, 0.95, 0.92))
		&"sock":
			var wool: Color = SOCK_COLORS[rng.randi_range(0, SOCK_COLORS.size() - 1)]
			b.ball(Vector3(0, -0.01, 0), Vector3(0.07, 0.03, 0.2), wool, MeshBatch.Pattern.WOOD)
			b.ball(Vector3(0.02, -0.005, 0.09), Vector3(0.075, 0.032, 0.08), wool.darkened(0.2), MeshBatch.Pattern.WOOD)
		&"cup":
			b.cone(Vector3(0, -0.03, 0), 0.042, 0.11, Color(0.94, 0.93, 0.9))
			b.cylinder(Vector3(0, 0.0, 0), 0.04, 0.02, Color(0.8, 0.15, 0.12))
			b.cylinder(Vector3(0, 0.026, 0), 0.044, 0.006, Color(0.9, 0.9, 0.88))
		&"juice":
			b.box(Vector3(0, 0.0, 0), Vector3(0.06, 0.1, 0.04), Color(0.95, 0.6, 0.12))
			b.box(Vector3(0, 0.0, 0.0205), Vector3(0.045, 0.05, 0.002), Color(0.3, 0.6, 0.15))
			b.cylinder(Vector3(0.018, 0.07, 0), 0.0035, 0.06, Color(0.95, 0.95, 0.95))
		&"dummy":
			b.ball(Vector3(0, 0.0, 0), Vector3(0.05, 0.03, 0.035), Color(0.92, 0.85, 0.7))
			b.cushion(Vector3(0, -0.005, 0.025), Vector3(0.07, 0.04, 0.012), 0.01, Color(0.5, 0.75, 0.95))
			b.cylinder(Vector3(0, -0.005, 0.04), 0.012, 0.02, Color(0.5, 0.75, 0.95))
		&"bear":
			var fur := Color(0.55, 0.38, 0.24) if rng.randf() < 0.6 else Color(0.82, 0.78, 0.7)
			b.ball(Vector3(0, 0.0, 0), Vector3(0.16, 0.18, 0.13), fur, MeshBatch.Pattern.WOOD)
			b.ball(Vector3(0, 0.13, 0.01), Vector3(0.13, 0.12, 0.12), fur, MeshBatch.Pattern.WOOD)
			for side: float in [-1.0, 1.0]:
				b.ball(Vector3(side * 0.055, 0.19, 0.0), Vector3(0.045, 0.045, 0.03), fur.darkened(0.2), MeshBatch.Pattern.WOOD)
				b.ball(Vector3(side * 0.1, 0.03, 0.02), Vector3(0.05, 0.1, 0.05), fur, MeshBatch.Pattern.WOOD)
			b.ball(Vector3(0, 0.115, 0.065), Vector3(0.05, 0.04, 0.03), fur.lightened(0.3))
			b.ball(Vector3(0, 0.125, 0.08), Vector3(0.016, 0.012, 0.01), Color(0.05, 0.04, 0.04))
			# One button eye left; a loose thread where the other was.
			b.ball(Vector3(-0.03, 0.15, 0.058), Vector3(0.018, 0.018, 0.01), Color(0.03, 0.03, 0.03))
			b.cylinder(Vector3(0.03, 0.145, 0.06), 0.002, 0.03, Color(0.1, 0.08, 0.06))
