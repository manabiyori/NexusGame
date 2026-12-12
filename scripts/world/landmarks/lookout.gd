extends Node3D
## Lookout: a stone platform on high ground with an ancient obelisk crowned by a crystal.

func setup(_gen: TerrainGen) -> void:
	var mat := LandmarkUtil.stone_material()
	var plat := CylinderMesh.new()
	plat.top_radius = 5.5
	plat.bottom_radius = 6.0
	plat.height = 1.4
	plat.radial_segments = 10
	var pshape := CylinderShape3D.new()
	pshape.radius = 5.8
	pshape.height = 1.4
	LandmarkUtil.add_mesh(self, plat, Transform3D(Basis(), Vector3(0, 0.2, 0)), pshape, mat)
	var obelisk := CylinderMesh.new()
	obelisk.top_radius = 0.35
	obelisk.bottom_radius = 1.2
	obelisk.height = 16.0
	obelisk.radial_segments = 4
	var oshape := CylinderShape3D.new()
	oshape.radius = 1.0
	oshape.height = 16.0
	LandmarkUtil.add_mesh(self, obelisk, Transform3D(Basis(Vector3.UP, PI / 4), Vector3(0, 8.8, 0)), oshape, mat)
	var crystal := SphereMesh.new()
	crystal.radius = 0.8
	crystal.height = 2.4
	crystal.radial_segments = 6
	crystal.rings = 3
	var cmat := ShaderMaterial.new()
	cmat.shader = load("res://shaders/glow.gdshader")
	cmat.set_shader_parameter("strength", 6.0)
	# glow.gdshader reads vertex COLOR.a as emission weight; primitive meshes default to white.
	LandmarkUtil.add_mesh(self, crystal, Transform3D(Basis(), Vector3(0, 17.8, 0)), null, cmat)
	LandmarkUtil.glow_light(self, Vector3(0, 17.8, 0), Color(0.5, 0.9, 1.0), 25.0, 2.0)
