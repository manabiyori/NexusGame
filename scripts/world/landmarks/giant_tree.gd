extends Node3D
## Giant tree: a 55m ancient tree with glowing roots, visible from far away.

func setup(_gen: TerrainGen) -> void:
	var mesh := VegetationMeshes.tree(9001, 50.0, 0, 2.2, 1.5)
	var mi := LandmarkUtil.add_mesh(self, mesh, Transform3D.IDENTITY)
	mi.visibility_range_end = 0.0
	var trunk := CylinderShape3D.new()
	trunk.radius = 3.6
	trunk.height = 40.0
	LandmarkUtil.add_mesh(self, null, Transform3D(Basis(), Vector3(0, 20, 0)), trunk)
	var glow := VegetationMeshes.glowplant(9100)
	for i in 10:
		var a := TAU * i / 10.0
		var r := 5.5 + (i % 3)
		var s := 2.0 + (i % 4) * 0.6
		LandmarkUtil.add_mesh(self, glow, Transform3D(Basis(Vector3.UP, a).scaled(Vector3(s, s, s)), Vector3(cos(a) * r, 0, sin(a) * r)))
	LandmarkUtil.glow_light(self, Vector3(0, 3, 0), Color(0.3, 1.0, 0.85), 14.0, 1.5)
