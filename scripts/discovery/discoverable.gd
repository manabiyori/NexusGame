class_name Discoverable
extends Node3D
## A discoverable thing placed in the world. Shows a small "curiosity" object and sparkles until found.

const RADIUS := 3.0
const LANDMARK_RADIUS := 12.0
const LANDMARKS := [&"giant_tree", &"waterfall", &"ruins", &"lookout"]

var def: DiscoveryDef
var world_pos := Vector3.ZERO
var radius := RADIUS
var _sparkle: GPUParticles3D

func setup(p_def: DiscoveryDef, pos: Vector3) -> void:
	def = p_def
	world_pos = pos
	radius = LANDMARK_RADIUS if def.placement in LANDMARKS else RADIUS
	add_to_group("discoverable")

func _ready() -> void:
	global_position = world_pos
	if not def.placement in LANDMARKS:
		_build_curiosity()
	_sparkle = _make_sparkle()
	add_child(_sparkle)

func mark_found() -> void:
	if _sparkle:
		_sparkle.emitting = false

## Category-specific small object that marks the spot.
func _build_curiosity() -> void:
	var mi := MeshInstance3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(def.id)
	match def.category:
		&"plant":
			mi.mesh = VegetationMeshes.glowplant(rng.randi())
			mi.scale = Vector3.ONE * 1.6
		&"terrain":
			mi.mesh = VegetationMeshes.rock(rng.randi())
			mi.scale = Vector3(1.1, 0.9, 1.1)
			mi.position.y = 0.2
		&"ruin":
			var box := BoxMesh.new()
			box.size = Vector3(0.9, 1.4, 0.3)
			mi.mesh = box
			mi.material_override = LandmarkUtil.stone_material()
			mi.position.y = 0.55
			mi.rotation = Vector3(rng.randf_range(-0.25, 0.25), rng.randf() * TAU, rng.randf_range(-0.2, 0.2))
	mi.visibility_range_end = 140.0
	add_child(mi)

func _make_sparkle() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 8
	p.lifetime = 2.2
	p.position.y = 1.0 if radius == RADIUS else 3.0
	p.visibility_range_end = 70.0 if radius == RADIUS else 160.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.6 if radius == RADIUS else 4.0
	pm.direction = Vector3.UP
	pm.spread = 25.0
	pm.initial_velocity_min = 0.2
	pm.initial_velocity_max = 0.6
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.05
	pm.scale_max = 0.12
	p.process_material = pm
	var m := QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.albedo_texture = Fx.soft_dot()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.95, 0.6, 0.9)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.9, 0.5)
	mat.emission_energy_multiplier = 3.0
	m.material = mat
	p.draw_pass_1 = m
	return p
