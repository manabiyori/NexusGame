class_name MonsterVisuals
extends RefCounted
## Builds each original species from simple shapes. Returns {root, parts: {name: Node3D}, tint: [materials]}.
## `tint` materials get an emission flash for windups and hits.

static func build(id: StringName, tier: int) -> Dictionary:
	match id:
		&"thornback":
			return _thornback(tier)
		&"sporelamp":
			return _sporelamp(tier)
	return _mossling(tier)

static func _mat(c: Color, rough := 0.85, emit := Color(0, 0, 0), emit_e := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.emission_enabled = true
	m.emission = emit
	m.emission_energy_multiplier = emit_e
	return m

static func _mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, scale := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

static func _sphere(r: float, segs := 16) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = segs / 2
	return s

static func _cyl(top: float, bottom: float, h: float, segs := 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = segs
	return c

## Tier darkens/saturates colors so stronger monsters read differently.
static func _tier_tint(c: Color, tier: int) -> Color:
	return c.lerp(Color(0.45, 0.12, 0.3), 0.12 * (tier - 1))

static func _eyes(parent: Node3D, y: float, z: float, sep: float, r: float, glow: Color) -> void:
	var eye := _mat(Color(0.02, 0.02, 0.02), 0.2, glow, 1.6)
	for sx in [-1.0, 1.0]:
		_mesh(parent, _sphere(r, 8), eye, Vector3(sx * sep, y, z))

static func _mossling(tier: int) -> Dictionary:
	var root := Node3D.new()
	var body_pivot := Node3D.new()
	root.add_child(body_pivot)
	var moss := _mat(_tier_tint(Color(0.3, 0.52, 0.2), tier), 0.95)
	var moss_dark := _mat(_tier_tint(Color(0.2, 0.36, 0.14), tier), 0.95)
	var body := _mesh(body_pivot, _sphere(0.45), moss, Vector3(0, 0.45, 0), Vector3(1, 0.88, 1))
	for i in 7:
		var a := TAU * i / 7.0
		_mesh(body_pivot, _sphere(0.14, 8), moss_dark, Vector3(cos(a) * 0.36, 0.55 + sin(a * 2.0) * 0.12, sin(a) * 0.36))
	var leaf := _mat(Color(0.45, 0.68, 0.25), 0.7)
	_mesh(body_pivot, _sphere(0.18, 8), leaf, Vector3(-0.2, 0.9, 0.05), Vector3(0.5, 1.4, 0.25), Vector3(0, 0, 25))
	_mesh(body_pivot, _sphere(0.18, 8), leaf, Vector3(0.2, 0.9, 0.05), Vector3(0.5, 1.4, 0.25), Vector3(0, 0, -25))
	_eyes(body_pivot, 0.55, -0.38, 0.14, 0.07, Color(0.9, 1.0, 0.6))
	return {"root": root, "parts": {"body": body_pivot}, "tint": [moss, moss_dark], "height": 1.0, "radius": 0.45}

static func _thornback(tier: int) -> Dictionary:
	var root := Node3D.new()
	var body_pivot := Node3D.new()
	root.add_child(body_pivot)
	var hide := _mat(_tier_tint(Color(0.3, 0.2, 0.14), tier), 0.9)
	var belly := _mat(_tier_tint(Color(0.42, 0.32, 0.22), tier), 0.9)
	var bone := _mat(Color(0.86, 0.8, 0.66), 0.5)
	_mesh(body_pivot, _sphere(0.5), hide, Vector3(0, 0.75, 0.1), Vector3(1.0, 0.95, 1.7))
	_mesh(body_pivot, _sphere(0.38), belly, Vector3(0, 0.6, 0.15), Vector3(0.95, 0.7, 1.5))
	var head := Node3D.new()
	head.position = Vector3(0, 0.75, -0.75)
	body_pivot.add_child(head)
	_mesh(head, _sphere(0.32), hide, Vector3(0, 0, -0.1), Vector3(0.9, 0.85, 1.25))
	_mesh(head, _cyl(0.12, 0.16, 0.22), belly, Vector3(0, -0.08, -0.45), Vector3.ONE, Vector3(90, 0, 0))
	for sx in [-1.0, 1.0]:
		_mesh(head, _cyl(0.0, 0.04, 0.3, 6), bone, Vector3(sx * 0.15, -0.08, -0.45), Vector3.ONE, Vector3(-60, 0, sx * 20))
	_eyes(head, 0.08, -0.32, 0.16, 0.045, Color(1.0, 0.45, 0.2))
	for i in 7:
		var z := -0.45 + i * 0.16
		var h := 0.35 + 0.15 * sin(PI * i / 6.0)
		_mesh(body_pivot, _cyl(0.0, 0.06, h, 6), bone, Vector3(0, 1.18 + h * 0.4, z), Vector3.ONE, Vector3(18, 0, 0))
	var legs := []
	for lp in [Vector3(-0.28, 0.3, -0.45), Vector3(0.28, 0.3, -0.45), Vector3(-0.28, 0.3, 0.6), Vector3(0.28, 0.3, 0.6)]:
		var leg := Node3D.new()
		leg.position = lp + Vector3(0, 0.25, 0)
		root.add_child(leg)
		_mesh(leg, _cyl(0.08, 0.06, 0.55), hide, Vector3(0, -0.27, 0))
		legs.append(leg)
	return {"root": root, "parts": {"body": body_pivot, "head": head, "legs": legs}, "tint": [hide, belly], "height": 1.5, "radius": 0.7}

static func _sporelamp(tier: int) -> Dictionary:
	var root := Node3D.new()
	var body_pivot := Node3D.new()
	root.add_child(body_pivot)
	var stalk := _mat(_tier_tint(Color(0.75, 0.72, 0.6), tier), 0.8)
	var cap := _mat(_tier_tint(Color(0.35, 0.22, 0.45), tier), 0.6, Color(0.2, 0.6, 0.9), 0.5)
	var spot := _mat(Color(0.6, 1.0, 0.9), 0.3, Color(0.4, 1.0, 0.85), 3.0)
	_mesh(body_pivot, _cyl(0.14, 0.22, 1.1), stalk, Vector3(0, 0.55, 0))
	var head := Node3D.new()
	head.position = Vector3(0, 1.15, 0)
	body_pivot.add_child(head)
	_mesh(head, _sphere(0.6, 18), cap, Vector3(0, 0.05, 0), Vector3(1, 0.55, 1))
	for i in 9:
		var a := TAU * i / 9.0
		_mesh(head, _sphere(0.07, 6), spot, Vector3(cos(a) * 0.42, 0.2, sin(a) * 0.42))
	_mesh(head, _sphere(0.11, 8), spot, Vector3(0, 0.34, 0))
	_eyes(body_pivot, 0.85, -0.18, 0.08, 0.05, Color(0.5, 1.0, 0.9))
	for i in 5:
		var a := TAU * i / 5.0
		_mesh(body_pivot, _cyl(0.02, 0.06, 0.5, 6), stalk, Vector3(cos(a) * 0.25, 0.1, sin(a) * 0.25), Vector3.ONE, Vector3(sin(a) * 50, 0, -cos(a) * 50))
	var light := OmniLight3D.new()
	light.light_color = Color(0.45, 1.0, 0.85)
	light.light_energy = 0.8
	light.omni_range = 4.0
	light.shadow_enabled = false
	light.position = Vector3(0, 1.3, 0)
	body_pivot.add_child(light)
	return {"root": root, "parts": {"body": body_pivot, "head": head, "light": light}, "tint": [cap, stalk], "height": 1.6, "radius": 0.5}
