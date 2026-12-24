class_name Vegetation
extends Node3D
## Places Scatter points as per-chunk MultiMeshes (distance-culled) plus tree/rock colliders.

const CHUNK := 64.0
const SMALL_CHUNK := 32.0 ## grass & flowers: short draw distance needs finer buckets
## kind -> [base draw distance (m), variants, scale range]
const KINDS := {
	&"tree": [420.0, 4, Vector2(0.8, 1.25)],
	&"rock": [220.0, 3, Vector2(0.6, 2.6)],
	&"grass": [55.0, 2, Vector2(0.8, 1.4)],
	&"flower": [60.0, 3, Vector2(0.8, 1.2)],
	&"glowplant": [160.0, 2, Vector2(0.8, 1.6)],
}
const FLOWER_COLORS := [Color(0.95, 0.85, 0.3), Color(0.85, 0.5, 0.95), Color(0.95, 0.95, 0.95)]

var gen: TerrainGen
var points := {} ## kind -> PackedVector3Array (used by discovery placement)
var _instances: Array[GeometryInstance3D] = []
var _base_ranges: Array[float] = []
var _pads: Array[float] = []
var _kinds: Array[StringName] = []

## clearings: world positions around which trees/rocks are removed (landmarks).
## scatter: 前もって Scatter.points した結果（kind -> 点。空ならここで計算する）。pacer: 区切って作る。
func build(p_gen: TerrainGen, clearings: Array = [], clear_radius := 26.0, scatter: Dictionary = {}, pacer: Pacer = null) -> void:
	gen = p_gen
	for kind in KINDS:
		var pts: PackedVector3Array = scatter[kind] if scatter.has(kind) else Scatter.points(gen, kind, GameConfig.NEXUS_SEED)
		if kind in [&"tree", &"rock"] and not clearings.is_empty():
			pts = _without_clearings(pts, clearings, clear_radius)
		points[kind] = pts
		await _place(kind, pts, pacer)
	await _build_colliders(pacer)

static func _without_clearings(pts: PackedVector3Array, clearings: Array, r: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in pts:
		var ok := true
		for c in clearings:
			if Vector2(p.x - c.x, p.z - c.z).length() < r:
				ok = false
				break
		if ok:
			out.append(p)
	return out

func _meshes(kind: StringName) -> Array[Mesh]:
	var out: Array[Mesh] = []
	for v in KINDS[kind][1]:
		match kind:
			&"tree": out.append(VegetationMeshes.tree(100 + v, 12.0 + v * 2.0, v % 2))
			&"rock": out.append(VegetationMeshes.rock(200 + v))
			&"grass": out.append(VegetationMeshes.grass(300 + v))
			&"flower": out.append(VegetationMeshes.flowers(400 + v, FLOWER_COLORS[v]))
			&"glowplant": out.append(VegetationMeshes.glowplant(500 + v))
	return out

func _place(kind: StringName, pts: PackedVector3Array, pacer: Pacer = null) -> void:
	var meshes := _meshes(kind)
	var nv := meshes.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([GameConfig.NEXUS_SEED, kind, "xf"])
	# bucket[chunk_key][variant] -> Array[Transform3D], tints
	var buckets := {}
	var sr: Vector2 = KINDS[kind][2]
	var bsize := SMALL_CHUNK if kind in [&"grass", &"flower"] else CHUNK
	var step := Quality.grass_step() if kind in [&"grass", &"flower"] else 1 # スマホは草と花を減らす
	var n := -1
	for p in pts:
		n += 1
		var key := Vector2i(int(floor((p.x + TerrainGen.HALF_SIZE) / bsize)), int(floor((p.z + TerrainGen.HALF_SIZE) / bsize)))
		var v := rng.randi() % nv
		var s := rng.randf_range(sr.x, sr.y)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s))
		if kind == &"rock":
			basis = basis.rotated(Vector3(1, 0, 0), rng.randf_range(-0.3, 0.3))
		var sink := 0.25 * s if kind == &"rock" else 0.05
		var tint := Color.from_hsv(rng.randf_range(0.2, 0.3), rng.randf_range(0.0, 0.25), rng.randf_range(0.8, 1.1))
		if n % step != 0:
			continue
		if not buckets.has(key):
			buckets[key] = []
			for i in nv:
				buckets[key].append([[], []])
		buckets[key][v][0].append(Transform3D(basis, p - Vector3(0, sink, 0)))
		buckets[key][v][1].append(Color(tint.r, tint.g, tint.b, 1.0))
		if pacer and n % 512 == 0 and pacer.due():
			await pacer.wait()
	for key in buckets:
		var center := Vector3(-TerrainGen.HALF_SIZE + (key.x + 0.5) * bsize, 0, -TerrainGen.HALF_SIZE + (key.y + 0.5) * bsize)
		for v in nv:
			var xfs: Array = buckets[key][v][0]
			if xfs.is_empty():
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = meshes[v]
			mm.instance_count = xfs.size()
			for i in xfs.size():
				var t: Transform3D = xfs[i]
				t.origin -= center
				mm.set_instance_transform(i, t)
				mm.set_instance_custom_data(i, buckets[key][v][1][i])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.position = center
			if not Quality.vegetation_shadow(kind):
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)
			_instances.append(mmi)
			_base_ranges.append(KINDS[kind][0])
			_pads.append(bsize * 0.71) # range is measured to the bucket center
			_kinds.append(kind)
		if pacer and pacer.due():
			await pacer.wait()
	apply_quality()

## Re-applies draw distances after a quality change.
func apply_quality() -> void:
	for i in _instances.size():
		_instances[i].visibility_range_end = _base_ranges[i] * Quality.vegetation_range_mult(_kinds[i]) + _pads[i]
		_instances[i].visibility_range_end_margin = 10.0

func _build_colliders(pacer: Pacer = null) -> void:
	var body := StaticBody3D.new()
	body.name = "VegetationBody"
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.45
	trunk.height = 6.0
	var i := 0
	for p in points[&"tree"]:
		var cs := CollisionShape3D.new()
		cs.shape = trunk
		cs.position = p + Vector3(0, 3.0, 0)
		body.add_child(cs)
		i += 1
		if pacer and i % 256 == 0 and pacer.due():
			await pacer.wait()
	var boulder := SphereShape3D.new()
	boulder.radius = 0.9
	for p in points[&"rock"]:
		var cs := CollisionShape3D.new()
		cs.shape = boulder
		cs.position = p
		body.add_child(cs)
	add_child(body)
