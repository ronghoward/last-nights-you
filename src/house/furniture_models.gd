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
			# A padded step on the front of the tower, to climb up to the top deck.
			b.cushion(Vector3(-0.75, 0.55, 0.72), Vector3(0.7, 1.1, 0.4), 0.06, tint.darkened(0.15))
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
		&"beam":
			for x: float in [-1.2, 1.2]:
				b.cushion(Vector3(x, 0.15, 0), Vector3(0.4, 0.3, 0.5), 0.06, other)
			b.cushion(Vector3(0, 0.36, 0), Vector3(s.x, 0.18, s.z), 0.07, tint)
		&"cubes":
			b.cushion(Vector3(-0.45, 0.325, 0), Vector3(0.9, 0.65, s.z), 0.08, other)
			b.cushion(Vector3(0.45, 0.65, 0), Vector3(0.9, 1.3, s.z), 0.08, tint)
			b.cushion(Vector3(0.45, 0.65, 0), Vector3(0.92, 0.1, s.z + 0.02), 0.03, other)
		&"tunnel":
			for z: float in [-1.0, 1.0]:
				b.cushion(Vector3(0, 0.55, z * (s.z / 2 - 0.07)), Vector3(s.x, 1.1, 0.14), 0.05, tint)
			b.cushion(Vector3(0, s.y - 0.08, 0), Vector3(s.x, 0.16, s.z), 0.06, other)
			for x: float in [-1.0, 1.0]:
				b.add(&"ring", Transform3D(Basis(Vector3.BACK, PI / 2) * Basis.from_scale(Vector3(1.2, 0.5, 1.2)), Vector3(x * (s.x / 2 - 0.04), 0.6, 0)), other)
		&"pipe":
			var segments := 14
			for i in segments:
				var angle := TAU * i / segments
				var at := Vector3(0, 0.62 + sin(angle) * 0.56, cos(angle) * 0.56)
				b.add(&"box", Transform3D(Basis(Vector3.RIGHT, -angle) * Basis.from_scale(Vector3(s.x, 0.1, 0.27)), at), tint if i % 2 == 0 else tint.darkened(0.12))
			for x: float in [-1.0, 1.0]:
				b.add(&"ring", Transform3D(Basis(Vector3.BACK, PI / 2) * Basis.from_scale(Vector3(1.3, 0.4, 1.3)), Vector3(x * (s.x / 2), 0.62, 0)), other)
		&"tube":
			# Giant spiral slide tube (CR12): a helix of chunky segments winding up a central
			# iron column, with a landing platform on top. tint/other carry the slide accent.
			var segments := 14
			var turns := 1.6
			var r := s.x / 2.0 - 0.4
			for i in segments:
				var angle := TAU * turns * i / segments
				var y := 0.35 + (s.y - 0.8) * i / segments
				var at := Vector3(cos(angle) * r, y, sin(angle) * r)
				var tilt := Basis(Vector3.UP, -angle) * Basis(Vector3.RIGHT, -0.45)
				b.add(&"cylinder", Transform3D(tilt * Basis.from_scale(Vector3(0.9, 0.95, 0.9)), at), tint if i % 2 == 0 else other)
			b.cylinder(Vector3(0, s.y / 2.0, 0), 0.15, s.y, IRON, P.METAL)
			b.cushion(Vector3(0, s.y - 0.07, 0), Vector3(1.2, 0.14, 1.2), 0.05, other)
			for i in 2:
				var angle := 0.7 + TAU * i / 2.0
				var at := Vector3(cos(angle) * r / 2.0, 1.0 + i * 1.3, sin(angle) * r / 2.0)
				b.add(&"cylinder", Transform3D(Basis(Vector3.UP, PI / 2.0 - angle) * Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(Vector3(0.11, r, 0.11)), at), IRON, P.METAL)
		&"scaffold":
			# Metal scaffolding tower (CR12): four iron posts, cross braces and plank platforms.
			var px := s.x / 2.0 - 0.12
			var pz := s.z / 2.0 - 0.12
			for x: float in [-px, px]:
				for z: float in [-pz, pz]:
					b.cylinder(Vector3(x, s.y / 2.0, z), 0.05, s.y, IRON, P.METAL)
			for y: float in [1.15, 2.45]:
				for z: float in [-pz, pz]:
					b.add(&"box", Transform3D(Basis.from_scale(Vector3(px * 2.0, 0.06, 0.06)), Vector3(0, y, z)), IRON, P.METAL)
				for x: float in [-px, px]:
					b.add(&"box", Transform3D(Basis.from_scale(Vector3(0.06, 0.06, pz * 2.0)), Vector3(x, y, 0)), IRON, P.METAL)
			b.add(&"box", Transform3D(Basis.from_scale(Vector3(s.x - 0.16, 0.09, s.z - 0.16)), Vector3(0, 1.35, 0)), tint, P.WOOD)
			b.add(&"box", Transform3D(Basis.from_scale(Vector3(s.x - 0.16, 0.09, s.z - 0.16)), Vector3(0, 2.65, 0)), tint, P.WOOD)
			b.add(&"box", Transform3D(Basis.from_scale(Vector3(s.x, 0.12, s.z)), Vector3(0, s.y - 0.06, 0)), other, P.METAL)
		&"rusty_stairs":
			# Rusted stair platform (CR12): a short flight of steel steps with corroded rails.
			var steps := 5
			for i in steps:
				var h := s.y * (i + 1.0) / steps
				b.add(&"box", Transform3D(Basis.from_scale(Vector3(s.x, 0.09, s.z / steps)), Vector3(0, h, -s.z / 2.0 + (i + 0.5) * s.z / steps)), tint, P.METAL)
			for x: float in [-1.0, 1.0]:
				b.add(&"box", Transform3D(Basis(Vector3.RIGHT, 0.98) * Basis.from_scale(Vector3(0.07, 2.9, 0.07)), Vector3(x * (s.x / 2.0 - 0.05), s.y / 2.0 + 0.55, 0)), IRON, P.METAL)
			b.add(&"box", Transform3D(Basis.from_scale(Vector3(s.x, 0.1, 0.5)), Vector3(0, s.y, s.z / 2.0 - 0.25)), other, P.METAL)
		&"debris":
			# Abandoned clutter (CR12): a grime-stained mound, broken tiles and a length of pipe.
			b.ball(Vector3(0.1, 0.16, -0.1), Vector3(s.x * 0.9, 0.4, s.z * 0.8), tint.darkened(0.25))
			b.add(&"box", Transform3D(Basis(Vector3.RIGHT, 0.4) * Basis(Vector3.UP, 0.7) * Basis.from_scale(Vector3(0.55, 0.09, 0.4)), Vector3(-0.25, 0.3, 0.2)), other, P.TILES)
			b.add(&"box", Transform3D(Basis(Vector3.RIGHT, -0.3) * Basis(Vector3.UP, -0.4) * Basis.from_scale(Vector3(0.45, 0.08, 0.35)), Vector3(0.3, 0.24, 0.25)), tint, P.TILES)
			b.add(&"cylinder", Transform3D(Basis(Vector3.FORWARD, PI / 2.0) * Basis(Vector3.UP, 0.5) * Basis.from_scale(Vector3(0.16, s.x * 0.8, 0.16)), Vector3(0.0, 0.14, -0.35)), IRON, P.METAL)
