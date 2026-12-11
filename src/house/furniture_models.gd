class_name FurnitureModels
extends RefCounted
## Soft-play equipment. Models stand on y = 0 and face +Z.

const P := MeshBatch.Pattern
const IRON := Color(0.30, 0.31, 0.34)
const BRASS := Color(0.86, 0.66, 0.30)
const WOOD := Color(0.36, 0.24, 0.18)


static func add(b: MeshBatch, kind: StringName, tint: Color, other: Color) -> void:
	var s: Vector3 = HouseLayout.PIECES[kind]
	match kind:
		&"block":
			b.cushion(Vector3(0, s.y / 2, 0), s, 0.09, tint)
			b.cushion(Vector3(0, s.y / 2, 0), Vector3(0.1, s.y + 0.012, s.z + 0.012), 0.03, other)
		&"steps":
			for i in 3:
				var tall := s.y * (1.0 - 0.27 * i)
				b.cushion(Vector3(-0.7 + i * 0.7, tall / 2, 0), Vector3(0.7, tall, s.z), 0.07, tint if i % 2 == 0 else other)
		&"roller":
			b.add(&"cylinder", Transform3D(Basis(Vector3.BACK, PI / 2) * Basis.from_scale(Vector3(0.94, s.x - 0.3, 0.94)), Vector3(0, 0.66, 0)), tint)
			for side: float in [-1.0, 1.0]:
				b.cushion(Vector3(side * (s.x / 2 - 0.09), 0.57, 0), Vector3(0.18, 1.14, s.z), 0.07, other)
		&"dome":
			b.ball(Vector3(0, 0.42, 0), Vector3(1.6, 1.46, 1.1), tint)
			b.ball(Vector3(0, 0.42, 0), Vector3(0.34, 1.49, 1.125), other)
		&"column":
			for i in 4:
				b.cylinder(Vector3(0, 0.54 + i * 1.06, 0), 0.4, 1.04, tint if i % 2 == 0 else other)
				b.add(&"ring", Transform3D(Basis.from_scale(Vector3(0.84, 0.5, 0.84)), Vector3(0, 1.07 + i * 1.06, 0)), tint.darkened(0.5))
		&"slide":
			b.cushion(Vector3(-0.75, 1.1, 0), Vector3(0.7, 2.2, s.z), 0.06, other)
			var angle := -0.92
			var tilt := Transform3D(Basis(Vector3.BACK, angle), Vector3(0.35, 1.2, 0))
			var chute := Color(tint).lightened(0.08)
			b.add(&"box", tilt * Transform3D(Basis.from_scale(Vector3(2.3, 0.06, 0.78)), Vector3.ZERO), chute)
			for side: float in [-0.42, 0.42]:
				b.add(&"cylinder", tilt * Transform3D(Basis(Vector3.BACK, PI / 2) * Basis.from_scale(Vector3(0.13, 2.3, 0.13)), Vector3(0, 0.13, side)), chute)
				b.add(&"cylinder", Transform3D(Basis.from_scale(Vector3(0.06, 0.75, 0.06)), Vector3(-1.02, 2.4, side)), IRON, P.METAL)
				b.add(&"cylinder", Transform3D(Basis.from_scale(Vector3(0.06, 0.75, 0.06)), Vector3(-0.46, 2.4, side)), IRON, P.METAL)
				b.add(&"cylinder", Transform3D(Basis(Vector3.BACK, PI / 2) * Basis.from_scale(Vector3(0.06, 0.62, 0.06)), Vector3(-0.74, 2.72, side)), IRON, P.METAL)
		&"bags":
			for i in 3:
				var x := -0.65 + i * 0.65
				var drop := 0.12 * (i % 2)
				b.cylinder(Vector3(x, 1.6 - drop, 0), 0.25, 2.0, tint if i != 1 else other)
				b.ball(Vector3(x, 2.6 - drop, 0), Vector3(0.5, 0.3, 0.5), tint if i != 1 else other)
				b.ball(Vector3(x, 0.6 - drop, 0), Vector3(0.5, 0.3, 0.5), tint if i != 1 else other)
				b.cylinder(Vector3(x, 3.45, 0), 0.018, 1.5, IRON, P.METAL)
		&"island":
			b.cylinder(Vector3(0, 0.46, 0), 0.84, 0.92, tint)
			b.add(&"ring", Transform3D(Basis.from_scale(Vector3(1.74, 1.3, 1.74)), Vector3(0, 0.9, 0)), other)
			b.cylinder(Vector3(0, 0.93, 0), 0.72, 0.06, tint.lightened(0.1))
		&"climb":
			# Padded climbing frame: uprights, cross bars and coloured holds
			# standing on the pit floor (y = 0) against the wall it faces.
			b.add(&"box", Transform3D(Basis.from_scale(Vector3(s.x, s.y, 0.12)), Vector3(0, s.y / 2, -0.06)), tint.darkened(0.35), P.VINYL)
			for side: float in [-1.0, 1.0]:
				b.cushion(Vector3(side * (s.x / 2 - 0.07), s.y / 2, 0.02), Vector3(0.14, s.y, 0.16), 0.05, other)
			for bar in 4:
				b.add(&"cylinder", Transform3D(Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3(0.05, 0.9, 0.05)), Vector3(0, 0.5 + bar * 0.52, 0.06)), IRON, P.METAL)
			var hold_rng := RandomNumberGenerator.new()
			hold_rng.seed = int(absf(s.x * 1000.0)) + 7
			for hold in 14:
				var hy := 0.35 + hold_rng.randf() * (s.y - 0.7)
				var hx := hold_rng.randf_range(-s.x / 2 + 0.25, s.x / 2 - 0.25)
				var hc := Color.from_hsv(hold_rng.randf(), 0.65, 0.8)
				b.ball(Vector3(hx, hy, 0.1), Vector3(0.16, 0.11, 0.1), hc)
