extends Node3D
## Waterfall: a rock cliff built up from the ground on the river bank, a falling water ribbon
## in front of it down to the river, and mist at the base.

const HEIGHT := 19.0

var gen: TerrainGen

func setup(p_gen: TerrainGen) -> void:
	gen = p_gen
	var p := global_position
	var to_water := Vector3.FORWARD
	for a in 16:
		var d := Vector3(cos(a * TAU / 16.0), 0, sin(a * TAU / 16.0))
		if gen.is_water(p.x + d.x * 14.0, p.z + d.z * 14.0):
			to_water = d
			break
	look_at(global_position + to_water, Vector3.UP) # local -Z faces the water
	var rng := RandomNumberGenerator.new()
	rng.seed = 7070
	# Cliff: a mass of large overlapping boulders behind the fall, seated on the ground.
	var layout := [[0, 0, 7, 12.0], [-7, 0, 6, 10.0], [7, 0, 6, 10.0], [0, 9, 8, 10.0], [-5, 13, 9, 8.0], [5, 13, 9, 8.0], [0, 16, 9, 7.0]]
	var i := 0
	for r in layout:
		var local := Vector3(r[0], 0, r[2])
		var w := to_global(local)
		local.y = gen.height_at(w.x, w.z) - p.y + r[1]
		var sc: float = r[3]
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * 1.5, sc)), local)
		var sh := SphereShape3D.new()
		sh.radius = sc * 0.8
		LandmarkUtil.add_mesh(self, VegetationMeshes.rock(7000 + i), xf, sh)
		i += 1
	# Falling water ribbon from the cliff lip to the river surface.
	var bottom := TerrainGen.WATER_LEVEL - p.y
	var drop := HEIGHT - bottom
	var quad := QuadMesh.new()
	quad.size = Vector2(4.5, drop)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/waterfall.gdshader")
	LandmarkUtil.add_mesh(self, quad, Transform3D(Basis(), Vector3(0, bottom + drop * 0.5, 1.2)), null, mat)
	_mist(Vector3(0, bottom + 0.4, 0.0))

func _mist(pos: Vector3) -> void:
	var mist := GPUParticles3D.new()
	mist.amount = 40
	mist.lifetime = 3.0
	mist.position = pos
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(3, 0.3, 1.5)
	pm.direction = Vector3(0, 1, -0.5)
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 1.5
	pm.gravity = Vector3(0, 0.2, 0)
	pm.scale_min = 2.0
	pm.scale_max = 4.0
	mist.process_material = pm
	var pmesh := QuadMesh.new()
	var smat := StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smat.billboard_keep_scale = true
	smat.albedo_texture = Fx.soft_dot()
	smat.albedo_color = Color(1, 1, 1, 0.12)
	pmesh.material = smat
	mist.draw_pass_1 = pmesh
	add_child(mist)
