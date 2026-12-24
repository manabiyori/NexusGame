class_name VegetationMeshes
extends RefCounted
## Procedural low-poly meshes for trees, rocks, grass, flowers and glow plants.

static var _cache := {}

static func bark_material() -> StandardMaterial3D:
	if not _cache.has("bark"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = Quality.texture("res://assets/textures/Bark012/Color.png")
		m.normal_enabled = true
		m.normal_texture = Quality.texture("res://assets/textures/Bark012/NormalGL.png")
		m.roughness = 0.9
		m.uv1_scale = Vector3(2, 3, 1)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_cache["bark"] = m
	return _cache["bark"]

static func foliage_material(variant: int) -> ShaderMaterial:
	var key := "foliage%d" % variant
	if not _cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/foliage.gdshader")
		m.set_shader_parameter("albedo_tex", load("res://assets/nature/foliage_%s.png" % ("a" if variant == 0 else "b")))
		_cache[key] = m
	return _cache[key]

static func rock_material() -> StandardMaterial3D:
	if not _cache.has("rock"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = Quality.texture("res://assets/textures/Rock030/Color.jpg")
		m.normal_enabled = true
		m.normal_texture = Quality.texture("res://assets/textures/Rock030/NormalGL.jpg")
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(0.25, 0.25, 0.25)
		m.roughness = 0.92
		m.albedo_color = Color(1.15, 1.12, 1.05)
		_cache["rock"] = m
	return _cache["rock"]

static func shader_material(path: String) -> ShaderMaterial:
	if not _cache.has(path):
		var m := ShaderMaterial.new()
		m.shader = load(path)
		_cache[path] = m
	return _cache[path]

## Tree: tapered bark trunk + branches, canopy of leaf cards. height in meters.
static func tree(seed: int, height: float, foliage_variant: int, girth := 1.0, spread := 1.0) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var bark := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r0 := height * 0.035 * girth
	var lean := Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
	var trunk_top := Vector3(0, height, 0) + lean
	_tube(bark, Vector3.ZERO, trunk_top * 0.82, r0, r0 * 0.35, 8, 5)
	var tips: Array[Vector3] = [trunk_top * 0.95]
	var nb := rng.randi_range(4, 6)
	for i in nb:
		var h := rng.randf_range(0.5, 0.85)
		var start := trunk_top * 0.82 * (h / 0.82) if h <= 0.82 else trunk_top * 0.82
		var ang := TAU * i / nb + rng.randf_range(-0.4, 0.4)
		var dir := Vector3(cos(ang), rng.randf_range(0.5, 0.9), sin(ang)).normalized()
		var tip := start + dir * height * rng.randf_range(0.22, 0.32) * spread
		_tube(bark, start, tip, r0 * 0.4, r0 * 0.12, 5, 2)
		tips.append(tip)
	bark.generate_normals()
	bark.generate_tangents()
	var mesh := bark.commit()
	mesh.surface_set_material(0, bark_material())
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3.ZERO
	for t in tips:
		center += t
	center /= tips.size()
	for t in tips:
		for k in 2:
			var c := t + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 0.8), rng.randf_range(-1, 1)) * height * 0.07
			_card(leaves, c, center, height * rng.randf_range(0.26, 0.33), rng)
	leaves.commit(mesh)
	mesh.surface_set_material(1, foliage_material(foliage_variant))
	return mesh

static func _tube(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, sides: int, segs: int) -> void:
	var axis := (b - a).normalized()
	var side := axis.cross(Vector3.FORWARD if absf(axis.y) > 0.9 else Vector3.UP).normalized()
	var up := side.cross(axis).normalized()
	var rings: Array = []
	for s in segs + 1:
		var f := float(s) / segs
		var c := a.lerp(b, f)
		var r := lerpf(ra, rb, f)
		var ring: Array[Vector3] = []
		for i in sides + 1:
			var ang := TAU * i / sides
			ring.append(c + (side * cos(ang) + up * sin(ang)) * r)
		rings.append(ring)
	for s in segs:
		for i in sides:
			var v0: Vector3 = rings[s][i]
			var v1: Vector3 = rings[s][i + 1]
			var v2: Vector3 = rings[s + 1][i]
			var v3: Vector3 = rings[s + 1][i + 1]
			var u0 := float(i) / sides
			var u1 := float(i + 1) / sides
			var w0 := float(s) / segs
			var w1 := float(s + 1) / segs
			for p in [[v0, Vector2(u0, w0)], [v2, Vector2(u0, w1)], [v1, Vector2(u1, w0)], [v1, Vector2(u1, w0)], [v2, Vector2(u0, w1)], [v3, Vector2(u1, w1)]]:
				st.set_color(Color(0, 0, 0))
				st.set_uv(p[1])
				st.add_vertex(p[0])

## A leaf card (two crossed quads) with normals pointing away from the canopy center.
static func _card(st: SurfaceTool, c: Vector3, center: Vector3, size: float, rng: RandomNumberGenerator) -> void:
	for q in 2:
		var yaw := rng.randf() * TAU + q * PI * 0.5
		var tilt := rng.randf_range(-0.5, 0.5)
		var right := Vector3(cos(yaw), 0, sin(yaw)) * size * 0.5
		var upv := Vector3(0, cos(tilt), sin(tilt)).rotated(Vector3.UP, yaw) * size * 0.5
		var corners := [c - right - upv, c + right - upv, c + right + upv, c - right + upv]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for idx in [0, 1, 2, 0, 2, 3]:
			var p: Vector3 = corners[idx]
			st.set_color(Color(1, 1, 1))
			st.set_normal((p - center + Vector3.UP * 0.5).normalized())
			st.set_uv(uvs[idx])
			st.add_vertex(p)

## Noise-displaced squashed sphere.
static func rock(seed: int) -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radial_segments = 14
	sm.rings = 8
	var arr := sm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = 1.6
	for i in verts.size():
		var v := verts[i]
		var d := 1.0 + n.get_noise_3dv(v) * 0.35
		verts[i] = Vector3(v.x * d, v.y * d * 0.62, v.z * d)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for i in idx:
		st.add_vertex(verts[i])
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, rock_material())
	return mesh

## Grass clump of tapered blades.
static func grass(seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in 14:
		var base := Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35))
		var yaw := rng.randf() * TAU
		var w := rng.randf_range(0.035, 0.06)
		var h := rng.randf_range(0.35, 0.75)
		var bend := Vector3(rng.randf_range(-0.15, 0.15), 0, rng.randf_range(-0.15, 0.15))
		var side := Vector3(cos(yaw), 0, sin(yaw)) * w
		var mid := base + Vector3(0, h * 0.5, 0) + bend * 0.3
		var tip := base + Vector3(0, h, 0) + bend
		var tri := [[base - side, 0.0], [base + side, 0.0], [mid + side * 0.6, 0.5], [base - side, 0.0], [mid + side * 0.6, 0.5], [mid - side * 0.6, 0.5], [mid - side * 0.6, 0.5], [mid + side * 0.6, 0.5], [tip, 1.0]]
		for p in tri:
			st.set_uv(Vector2(0.5, p[1]))
			st.add_vertex(p[0])
	var mesh := st.commit()
	mesh.surface_set_material(0, shader_material("res://shaders/grass.gdshader"))
	return mesh

## Small flowers: stems with colored heads (vertex colors).
static func flowers(seed: int, color: Color) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in 5:
		var base := Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
		var h := rng.randf_range(0.25, 0.45)
		var top := base + Vector3(0, h, 0)
		var s := 0.07
		var green := Color(0.15, 0.35, 0.08)
		for p in [base + Vector3(-0.01, 0, 0), base + Vector3(0.01, 0, 0), top]:
			st.set_color(green)
			st.set_normal(Vector3.UP)
			st.add_vertex(p)
		for k in 5:
			var a0 := TAU * k / 5.0
			var a1 := TAU * (k + 1) / 5.0
			for p in [top, top + Vector3(cos(a0), 0.15, sin(a0)) * s, top + Vector3(cos(a1), 0.15, sin(a1)) * s]:
				st.set_color(color)
				st.set_normal(Vector3.UP)
				st.add_vertex(p)
	var mesh := st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.7
	mesh.surface_set_material(0, m)
	return mesh

## Glow plant: curled stems with luminous bulbs (fantasy flora).
static func glowplant(seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in 4:
		var ang := TAU * s / 4.0 + rng.randf_range(-0.3, 0.3)
		var top := Vector3(cos(ang) * 0.35, rng.randf_range(0.6, 1.1), sin(ang) * 0.35)
		_tube_colored(st, Vector3.ZERO, top, 0.03, 0.015, Color(0, 0, 0, 0))
		_ball(st, top, rng.randf_range(0.09, 0.14), Color(1, 1, 1, 1))
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, shader_material("res://shaders/glow.gdshader"))
	return mesh

static func _tube_colored(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, col: Color) -> void:
	var tmp := SurfaceTool.new()
	tmp.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tube(tmp, a, b, ra, rb, 5, 2)
	var arr := tmp.commit_to_arrays()
	for v in arr[Mesh.ARRAY_VERTEX]:
		st.set_color(col)
		st.add_vertex(v)

static func _ball(st: SurfaceTool, c: Vector3, r: float, col: Color) -> void:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 8
	sm.rings = 4
	var arr := sm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in arr[Mesh.ARRAY_INDEX]:
		st.set_color(col)
		st.add_vertex(verts[i] + c)
