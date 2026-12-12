class_name Burst
extends RefCounted
## One-shot sparkle burst (monster defeat, pickups).

static func spawn(parent: Node, at: Vector3, c: Color, amount := 40) -> void:
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.amount = amount
	p.lifetime = 1.0
	p.explosiveness = 0.95
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = 1.5
	pm.initial_velocity_max = 4.5
	pm.gravity = Vector3(0, -2.0, 0)
	pm.scale_min = 0.05
	pm.scale_max = 0.14
	pm.damping_min = 1.0
	pm.damping_max = 2.0
	p.process_material = pm
	var m := QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.albedo_texture = Fx.soft_dot()
	mat.albedo_color = c
	mat.emission_enabled = true
	mat.emission = c
	mat.emission_energy_multiplier = 3.0
	m.material = mat
	p.draw_pass_1 = m
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.get_tree().create_timer(1.6).timeout.connect(p.queue_free)
