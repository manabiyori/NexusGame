class_name BuildPieces
extends RefCounted
## Meshes and collision for each buildable piece. Origins (see BuildGrid): floor/stairs at the
## floor top of the cell centre, walls at the foot of the edge midpoint (spanning local X),
## roofs at the foot of the cell centre, objects at the ground. rot turns the piece 90° steps.

const C := BuildGrid.CELL

static var _mats := {}

static func mat(id: StringName) -> StandardMaterial3D:
	if _mats.has(id):
		return _mats[id]
	var m := StandardMaterial3D.new()
	match id:
		&"plank", &"plank_dark":
			var n := FastNoiseLite.new()
			n.frequency = 0.02
			n.fractal_octaves = 3
			var tex := NoiseTexture2D.new()
			tex.width = 256
			tex.height = 256
			tex.noise = n
			tex.seamless = true
			var g := Gradient.new()
			var base := Color(0.5, 0.39, 0.28) if id == &"plank" else Color(0.3, 0.22, 0.16)
			g.set_color(0, base.darkened(0.25))
			g.set_color(1, base.lightened(0.12))
			tex.color_ramp = g
			m.albedo_texture = tex
			m.uv1_scale = Vector3(1.0, 6.0, 1.0)
			m.uv1_triplanar = true
			m.uv1_triplanar_sharpness = 4.0
			m.roughness = 0.85
		&"stone":
			var n2 := FastNoiseLite.new()
			n2.frequency = 0.06
			var tex2 := NoiseTexture2D.new()
			tex2.width = 256
			tex2.height = 256
			tex2.noise = n2
			tex2.seamless = true
			var g2 := Gradient.new()
			g2.set_color(0, Color(0.38, 0.38, 0.37))
			g2.set_color(1, Color(0.66, 0.65, 0.62))
			tex2.color_ramp = g2
			m.albedo_texture = tex2
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(0.6, 0.6, 0.6)
			m.roughness = 0.95
		&"thatch":
			m.albedo_color = Color(0.62, 0.5, 0.3)
			m.roughness = 1.0
		&"cloth":
			m.albedo_color = Color(0.68, 0.3, 0.24)
			m.roughness = 0.95
		&"linen":
			m.albedo_color = Color(0.88, 0.85, 0.76)
			m.roughness = 0.95
		&"fire":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color(1.0, 0.6, 0.2)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.5, 0.15)
			m.emission_energy_multiplier = 4.0
		&"metal":
			m.albedo_color = Color(0.3, 0.3, 0.32)
			m.metallic = 0.8
			m.roughness = 0.4
	_mats[id] = m
	return m

## Builds the piece. With `with_collision` false (for the placement ghost) no bodies are made.
static func make(t: StringName, with_collision := true) -> Node3D:
	var root := Node3D.new()
	var body: StaticBody3D = null
	if with_collision:
		body = StaticBody3D.new()
		body.name = "Body"
		root.add_child(body)
	match t:
		&"floor":
			_box(root, body, Vector3(C, 0.2, C), &"plank", Vector3(0, -0.1, 0))
			for x in [-1.35, 1.35]:
				for z in [-1.35, 1.35]:
					_cyl(root, 0.13, 3.0, &"plank_dark", Vector3(x, -1.6, z))
			for z in [-1.45, 1.45]:
				_box(root, null, Vector3(C, 0.22, 0.14), &"plank_dark", Vector3(0, -0.2, z))
		&"wall", &"stone_wall":
			var m: StringName = &"stone" if t == &"stone_wall" else &"plank"
			var th := 0.36 if t == &"stone_wall" else 0.2
			_box(root, body, Vector3(C, C, th), m, Vector3(0, C * 0.5, 0))
			if t == &"wall":
				_frame(root)
		&"door_wall":
			_box(root, body, Vector3(1.0, C, 0.2), &"plank", Vector3(-1.0, C * 0.5, 0))
			_box(root, body, Vector3(1.0, C, 0.2), &"plank", Vector3(1.0, C * 0.5, 0))
			_box(root, body, Vector3(1.0, 0.8, 0.2), &"plank", Vector3(0, C - 0.4, 0))
			_frame(root)
			_box(root, null, Vector3(0.12, 2.2, 0.26), &"plank_dark", Vector3(-0.5, 1.1, 0))
			_box(root, null, Vector3(0.12, 2.2, 0.26), &"plank_dark", Vector3(0.5, 1.1, 0))
		&"window_wall":
			_box(root, body, Vector3(C, 1.0, 0.2), &"plank", Vector3(0, 0.5, 0))
			_box(root, body, Vector3(C, 0.8, 0.2), &"plank", Vector3(0, C - 0.4, 0))
			_box(root, body, Vector3(1.0, 1.2, 0.2), &"plank", Vector3(-1.0, 1.6, 0))
			_box(root, body, Vector3(1.0, 1.2, 0.2), &"plank", Vector3(1.0, 1.6, 0))
			_frame(root)
			_box(root, null, Vector3(1.1, 0.1, 0.34), &"plank_dark", Vector3(0, 1.0, 0))
		&"roof":
			var ang := atan2(C * 0.5, C)
			var len := sqrt(C * C + C * C * 0.25) + 0.3
			var r := _box(root, body, Vector3(C + 0.3, 0.16, len), &"thatch", Vector3(0, C * 0.25, 0))
			r.rotation.x = -ang
			if body:
				(body.get_child(body.get_child_count() - 1) as CollisionShape3D).rotation.x = -ang
			for sx in [-1.0, 1.0]:
				var tri := PrismMesh.new()
				tri.left_to_right = 0.0 if sx > 0.0 else 1.0 # apex on the high (+Z) side
				tri.size = Vector3(C, C * 0.5, 0.15)
				var g := MeshInstance3D.new()
				g.mesh = tri
				g.material_override = mat(&"plank")
				g.position = Vector3(sx * C * 0.5, C * 0.25, 0)
				g.rotation_degrees = Vector3(0, 90 * sx, 0)
				root.add_child(g)
		&"stairs": # rises from y=0 at -Z to one storey up at +Z
			var steps := 6
			var h := C / steps
			for i in steps:
				_box(root, null, Vector3(C - 0.4, h * (i + 1), C / steps), &"plank", Vector3(0, h * (i + 1) * 0.5, -C * 0.5 + (i + 0.5) * C / steps))
			for sx in [-1.0, 1.0]:
				var s := _box(root, null, Vector3(0.14, 0.3, sqrt(2.0) * C), &"plank_dark", Vector3(sx * (C * 0.5 - 0.2), C * 0.5 + 0.1, 0))
				s.rotation.x = -PI / 4
			if body:
				var ramp := CollisionShape3D.new()
				var sh := BoxShape3D.new()
				sh.size = Vector3(C - 0.4, 0.2, sqrt(2.0) * C)
				ramp.shape = sh
				ramp.position = Vector3(0, C * 0.5, 0)
				ramp.rotation.x = -PI / 4
				body.add_child(ramp)
		&"fence":
			for x in [-1.4, 0.0, 1.4]:
				_box(root, body if x == 0.0 else null, Vector3(0.14, 1.2, 0.14), &"plank_dark", Vector3(x, 0.6, 0))
			_box(root, body, Vector3(C, 0.1, 0.08), &"plank", Vector3(0, 0.95, 0))
			_box(root, null, Vector3(C, 0.1, 0.08), &"plank", Vector3(0, 0.5, 0))
		&"chest":
			_box(root, body, Vector3(1.1, 0.6, 0.65), &"plank", Vector3(0, 0.3, 0))
			_box(root, null, Vector3(1.14, 0.18, 0.69), &"plank_dark", Vector3(0, 0.69, 0))
			for x in [-0.45, 0.45]:
				_box(root, null, Vector3(0.06, 0.8, 0.7), &"metal", Vector3(x, 0.4, 0))
			_box(root, null, Vector3(0.14, 0.14, 0.05), &"metal", Vector3(0, 0.55, -0.35))
		&"bed":
			_box(root, body, Vector3(1.2, 0.35, 2.2), &"plank_dark", Vector3(0, 0.18, 0))
			_box(root, null, Vector3(1.05, 0.18, 2.0), &"linen", Vector3(0, 0.44, 0))
			_box(root, null, Vector3(1.08, 0.12, 1.3), &"cloth", Vector3(0, 0.55, 0.3))
			_box(root, null, Vector3(0.7, 0.14, 0.38), &"linen", Vector3(0, 0.58, -0.75))
			_box(root, null, Vector3(1.2, 0.8, 0.1), &"plank_dark", Vector3(0, 0.4, -1.1))
		&"campfire":
			for i in 8:
				var a := TAU * i / 8.0
				var st := SphereMesh.new()
				st.radius = 0.2
				st.height = 0.3
				_mesh(root, st, &"stone", Vector3(cos(a) * 0.6, 0.1, sin(a) * 0.6))
			for i in 3:
				var lg := _cyl(root, 0.08, 1.0, &"plank_dark", Vector3(0, 0.2, 0))
				lg.rotation = Vector3(PI / 2 - 0.35, TAU * i / 3.0, 0)
			_flame(root, Vector3(0, 0.35, 0), 1.0, 2.2, 12.0)
			if body:
				_shape(body, Vector3(1.4, 0.4, 1.4), Vector3(0, 0.2, 0))
		&"torch":
			_cyl(root, 0.06, 1.7, &"plank_dark", Vector3(0, 0.85, 0))
			_cyl(root, 0.11, 0.25, &"metal", Vector3(0, 1.75, 0))
			_flame(root, Vector3(0, 1.9, 0), 0.4, 1.4, 9.0)
			if body:
				_shape(body, Vector3(0.2, 1.7, 0.2), Vector3(0, 0.85, 0))
	return root

static func _frame(root: Node3D) -> void:
	for x in [-C * 0.5 + 0.08, C * 0.5 - 0.08]:
		_box(root, null, Vector3(0.18, C, 0.28), &"plank_dark", Vector3(x, C * 0.5, 0))
	_box(root, null, Vector3(C, 0.18, 0.28), &"plank_dark", Vector3(0, C - 0.09, 0))
	_box(root, null, Vector3(C, 0.16, 0.28), &"plank_dark", Vector3(0, 0.08, 0))

static func _mesh(root: Node3D, mesh: Mesh, m: StringName, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(m)
	mi.position = pos
	root.add_child(mi)
	return mi

static func _box(root: Node3D, body: StaticBody3D, size: Vector3, m: StringName, pos: Vector3) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	var mi := _mesh(root, b, m, pos)
	if body:
		_shape(body, size, pos)
	return mi

static func _shape(body: StaticBody3D, size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = pos
	body.add_child(cs)

static func _cyl(root: Node3D, r: float, h: float, m: StringName, pos: Vector3) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 10
	return _mesh(root, c, m, pos)

static func _flame(root: Node3D, at: Vector3, size: float, energy: float, light_range: float) -> void:
	var p := GPUParticles3D.new()
	p.amount = 24
	p.lifetime = 0.7
	p.position = at
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 12.0
	pm.initial_velocity_min = 0.6 * size
	pm.initial_velocity_max = 1.3 * size
	pm.gravity = Vector3(0, 0.5, 0)
	pm.scale_min = 0.18 * size
	pm.scale_max = 0.36 * size
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.15 * size
	var curve := CurveTexture.new()
	var cv := Curve.new()
	cv.add_point(Vector2(0, 0.6))
	cv.add_point(Vector2(0.3, 1.0))
	cv.add_point(Vector2(1, 0.0))
	curve.curve = cv
	pm.scale_curve = curve
	var grad := GradientTexture1D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.62, 0.18, 0.9))
	g.add_point(0.4, Color(1.0, 0.35, 0.08, 0.7))
	g.set_color(g.get_point_count() - 1, Color(0.5, 0.08, 0.02, 0.0))
	grad.gradient = g
	pm.color_ramp = grad
	p.process_material = pm
	var q := QuadMesh.new()
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	fm.billboard_keep_scale = true
	fm.vertex_color_use_as_albedo = true
	fm.albedo_texture = Fx.soft_dot()
	q.material = fm
	p.draw_pass_1 = q
	root.add_child(p)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.65, 0.35)
	light.light_energy = energy
	light.omni_range = light_range
	light.position = at + Vector3(0, 0.3, 0)
	light.set_meta("flicker", true)
	light.set_meta("base_e", energy)
	root.add_child(light)
