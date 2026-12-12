extends Node3D
## Ruins of a forgotten civilization: a broken ring of standing stones around a glowing altar.

func setup(_gen: TerrainGen) -> void:
	var mat := LandmarkUtil.stone_material()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in 9:
		var a := TAU * i / 9.0
		var broken := i % 3 == 1
		var h := rng.randf_range(3.0, 4.5) if broken else rng.randf_range(8.0, 11.0)
		var box := BoxMesh.new()
		box.size = Vector3(1.9, h, 1.6)
		var tilt := rng.randf_range(-0.12, 0.12)
		var xf := Transform3D(Basis(Vector3.UP, -a).rotated(Vector3(1, 0, 0), tilt), Vector3(cos(a) * 14.0, h * 0.5 - 0.3, sin(a) * 14.0))
		var shape := BoxShape3D.new()
		shape.size = box.size
		LandmarkUtil.add_mesh(self, box, xf, shape, mat)
	# Lintel across two pillars.
	var lintel := BoxMesh.new()
	lintel.size = Vector3(1.8, 1.2, 10.5)
	var a0 := 0.0
	var a1 := TAU / 9.0
	var mid := (Vector3(cos(a0), 0, sin(a0)) + Vector3(cos(a1), 0, sin(a1))) * 7.0
	LandmarkUtil.add_mesh(self, lintel, Transform3D(Basis(Vector3.UP, -(a0 + a1) * 0.5), mid + Vector3(0, 8.6, 0)), null, mat)
	# Altar with luminous glyph.
	var altar := BoxMesh.new()
	altar.size = Vector3(3.2, 1.3, 2.0)
	var ashape := BoxShape3D.new()
	ashape.size = altar.size
	LandmarkUtil.add_mesh(self, altar, Transform3D(Basis(), Vector3(0, 0.4, 0)), ashape, mat)
	var glyph := VegetationMeshes.glowplant(4300)
	LandmarkUtil.add_mesh(self, glyph, Transform3D(Basis().scaled(Vector3(0.9, 0.5, 0.9)), Vector3(0, 0.95, 0)))
	LandmarkUtil.glow_light(self, Vector3(0, 2.0, 0), Color(0.4, 0.9, 1.0), 10.0, 1.2)
