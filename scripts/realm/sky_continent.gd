class_name SkyContinent
extends Node3D
## 天原 as seen (4-5): the great land in the middle of 浮遊大陸. One ground mesh (rings around the
## middle, so the outline stays smooth) with its collision, a pale cliff and a long jagged underside
## that reads from every island, the forest, grass and flowers of each part (in pieces that show
## only near the hero), the rocks of the hill, the broken old city, falls over the rim and roots
## under it. Built at the realm origin from SkyLand; RealmRun adds what the player uses.

const SEGS := 144
const RINGS := 44
const CHUNK := 40.0 ## grass and flowers in squares this big, each drawn only near the hero
const GRASS_NEAR := 75.0
const TREE_NEAR := 190.0
const FOREST := Color(0.27, 0.48, 0.3)
const MEADOW := Color(0.6, 0.8, 0.44)
const HILLS := Color(0.55, 0.7, 0.46)
const ROCKY := Color(0.66, 0.66, 0.64)
const PAVE := Color(0.78, 0.76, 0.68)

var ruins: Node3D ## the old city's pieces (RealmRun adds the gate and the floating stone)
var _rng := RandomNumberGenerator.new()
var _verts: PackedVector3Array ## ring k, segment s → k * SEGS + s (ring 0 is the middle only)

func build() -> void:
	name = "Continent"
	_rng.seed = 45071
	var body := StaticBody3D.new()
	body.name = "Body"
	add_child(body)
	var faces := _ground()
	faces.append_array(_cliff())
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision = true
	cs.shape = shape
	body.add_child(cs)
	_trees(body)
	_bushes()
	_grass()
	_rocks(body)
	ruins = Node3D.new()
	ruins.name = "Ruins"
	add_child(ruins)
	_ruins(body)
	_hanging()
	_falls()

static func _v(l: Vector2) -> Vector3:
	return SkyLand.ground_l(l)

## The top: rings around the middle. Returns the collision faces.
func _ground() -> PackedVector3Array:
	_verts = PackedVector3Array()
	var cols := PackedColorArray()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	var add := func(l: Vector2) -> void:
		var p := _v(l)
		_verts.append(p)
		var e := 1.0
		var dx := SkyLand.ground_l(l + Vector2(e, 0)).y - SkyLand.ground_l(l - Vector2(e, 0)).y
		var dz := SkyLand.ground_l(l + Vector2(0, e)).y - SkyLand.ground_l(l - Vector2(0, e)).y
		var n := Vector3(-dx / (2.0 * e), 1.0, -dz / (2.0 * e)).normalized()
		norms.append(n)
		cols.append(_colour(l, p, n))
	add.call(Vector2.ZERO)
	for k in range(1, RINGS + 1):
		var t := float(k) / RINGS
		t = 1.0 - pow(1.0 - t, 1.25) # a little closer together near the rim
		for s in SEGS:
			var a := TAU * s / SEGS
			add.call(Vector2(cos(a), sin(a)) * SkyLand.radius(a) * t)
	var at := func(k: int, s: int) -> int:
		return 0 if k == 0 else 1 + (k - 1) * SEGS + (s % SEGS)
	for s in SEGS:
		idx.append_array([0, at.call(1, s), at.call(1, s + 1)])
	for k in range(1, RINGS):
		for s in SEGS:
			var a0: int = at.call(k, s)
			var a1: int = at.call(k, s + 1)
			var b0: int = at.call(k + 1, s)
			var b1: int = at.call(k + 1, s + 1)
			idx.append_array([a0, b0, a1, a1, b0, b1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = mesh
	mi.material_override = SkyRealm._mat("ground")
	add_child(mi)
	var faces := PackedVector3Array()
	faces.resize(idx.size())
	for i in idx.size():
		faces[i] = _verts[idx[i]]
	return faces

## Ground colour: by part, paler on steep or high rock, paved in the old city, a yellow-green rim.
func _colour(l: Vector2, p: Vector3, n: Vector3) -> Color:
	var w := {}
	var tot := 0.0
	for a in SkyLand.AREAS:
		var k: float = maxf(0.0, 1.6 - l.distance_to(a["at"]) / a["r"])
		k = k * k
		w[a["id"]] = k
		tot += k
	var c := MEADOW
	if tot > 0.0:
		c = (FOREST * w[&"forest"] + MEADOW * w[&"meadow"] + HILLS * w[&"hills"] + PAVE * w[&"ruins"]) / tot
	var high := smoothstep(14.0, 24.0, p.y - SkyLand.lean(l.y))
	var steep := smoothstep(0.92, 0.8, n.y)
	c = c.lerp(ROCKY, maxf(high * 0.7, steep))
	var t := l.length() / SkyLand.radius(atan2(l.y, l.x))
	c = c.lerp(SkyRealm.EDGE, smoothstep(0.88, 1.0, t) * 0.8)
	# broad patches: sunny yellow-green and deep green, and moss under the forest
	var patch := SkyLand._n(l * 0.55 + Vector2(300, 0))
	c = c.lerp(Color(0.72, 0.8, 0.42), clampf(patch, 0.0, 1.0) * 0.45)
	c = c.lerp(Color(0.3, 0.5, 0.32), clampf(-patch, 0.0, 1.0) * 0.4)
	if tot > 0.0 and w[&"forest"] / tot > 0.5:
		c = c.lerp(Color(0.22, 0.36, 0.22), clampf(SkyLand._n(l * 2.2) + 0.2, 0.0, 1.0) * 0.5)
	var nz := SkyLand._n(l * 3.0) * 0.08
	return Color(c.r + nz, c.g + nz * 1.2, c.b + nz * 0.5)

## The cliff under the rim and the long jagged underside. Returns the cliff band as collision.
func _cliff() -> PackedVector3Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var rim := []
	for s in SEGS:
		rim.append(_verts[1 + (RINGS - 1) * SEGS + s])
	var jag := []
	for s in SEGS:
		jag.append(_rng.randf_range(0.94, 1.05))
	# levels under the rim: [depth below the rim, share of the radius]
	var levels := [[0.0, 1.0], [3.0, 1.0], [12.0, 0.9], [26.0, 0.74], [44.0, 0.54], [64.0, 0.32], [82.0, 0.12]]
	var cols := [SkyRealm.EDGE.darkened(0.12), SkyRealm.CLIFF, SkyRealm.CLIFF.lerp(SkyRealm.UNDER, 0.3),
		SkyRealm.CLIFF.lerp(SkyRealm.UNDER, 0.6), SkyRealm.UNDER, SkyRealm.UNDER.darkened(0.15), SkyRealm.UNDER.darkened(0.3)]
	var pt := func(s: int, lv: int) -> Vector3:
		var r: Vector3 = rim[s % SEGS]
		var c := Vector3(SkyLand.CENTRE.x, r.y, SkyLand.CENTRE.z)
		var share: float = levels[lv][1] * (1.0 if lv < 2 else jag[s % SEGS] * (1.0 + 0.08 * sin(s * 0.7 + lv)))
		var q := c + (r - c) * share
		q.y = r.y - levels[lv][0] - (0.0 if lv < 2 else jag[(s * 7 + lv) % SEGS] * 4.0 - 2.0)
		return q
	for lv in levels.size() - 1:
		for s in SEGS:
			var a0: Vector3 = pt.call(s, lv)
			var a1: Vector3 = pt.call(s + 1, lv)
			var b0: Vector3 = pt.call(s, lv + 1)
			var b1: Vector3 = pt.call(s + 1, lv + 1)
			var out := Vector3(a0.x + a1.x - 2.0 * SkyLand.CENTRE.x, 0, a0.z + a1.z - 2.0 * SkyLand.CENTRE.z).normalized()
			if lv > 1:
				out = (out + Vector3.DOWN * (0.3 + lv * 0.15)).normalized()
			SkyRealm._tri(st, a0, b0, a1, [cols[lv], cols[lv + 1], cols[lv]], out)
			SkyRealm._tri(st, a1, b0, b1, [cols[lv], cols[lv + 1], cols[lv + 1]], out)
			if lv == 0:
				faces.append_array([a0, b0, a1, a1, b0, b1])
	var tip := Vector3(SkyLand.CENTRE.x + 12.0, SkyLand.CENTRE.y - 118.0, SkyLand.CENTRE.z - 8.0)
	var last := levels.size() - 1
	for s in SEGS:
		var a0: Vector3 = pt.call(s, last)
		var a1: Vector3 = pt.call(s + 1, last)
		SkyRealm._tri(st, a0, tip, a1, [cols[last], SkyRealm.UNDER.darkened(0.4), cols[last]], Vector3.DOWN)
	var mi := MeshInstance3D.new()
	mi.name = "Cliff"
	mi.mesh = st.commit()
	mi.material_override = SkyRealm._mat("ground")
	add_child(mi)
	return faces

# --- trees, grass, flowers, rocks ----------------------------------------------------------------

## Trees: thick in 空の森, a few on the hill and the meadow's edge. Drawn in pieces near the hero;
## from afar each piece of forest shows as a few soft green crowns.
func _trees(body: StaticBody3D) -> void:
	var by_chunk := {} # key -> [variant -> [Transform3D]]
	var far := Node3D.new()
	far.name = "FarCrowns"
	add_child(far)
	var crown := SphereMesh.new()
	crown.radius = 1.0
	crown.height = 2.0
	crown.radial_segments = 8
	crown.rings = 4
	var crown_m := StandardMaterial3D.new()
	crown_m.albedo_color = Color(0.3, 0.5, 0.32)
	crown_m.roughness = 1.0
	var n := 0
	var tries := 0
	var placed: Array[Vector2] = []
	while n < 190 and tries < 4000:
		tries += 1
		var l := Vector2(_rng.randf_range(-150, 120), _rng.randf_range(-150, 150))
		var p := SkyLand.rel(l)
		if not SkyLand.contains(p.x, p.z, 10.0):
			continue
		var area := SkyLand.area_at(p.x, p.z)
		var keep: float = {&"forest": 0.9, &"hills": 0.12, &"meadow": 0.05, &"ruins": 0.0}.get(area, 0.0)
		if area == &"forest" and l.distance_to(SkyLand.AREAS[0]["at"]) > 62.0:
			keep = 0.2
		if _rng.randf() > keep or _near_spot(l, 9.0) or placed.any(func(q): return q.distance_to(l) < 5.5):
			continue
		placed.append(l)
		var g := SkyLand.ground_l(l)
		var v := _rng.randi_range(0, 2)
		var sc := _rng.randf_range(0.9, 1.45) * (1.15 if area == &"forest" else 1.0)
		var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * sc)
		var key := Vector2i(floori(l.x / 60.0), floori(l.y / 60.0))
		if not by_chunk.has(key):
			by_chunk[key] = [[], [], []]
		by_chunk[key][v].append(Transform3D(b, g - Vector3(0, 0.15, 0)))
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.35 * sc
		cyl.height = 3.0
		cs.shape = cyl
		cs.position = g + Vector3(0, 1.5, 0)
		body.add_child(cs)
		var cm := MeshInstance3D.new()
		cm.mesh = crown
		cm.material_override = crown_m
		cm.position = g + Vector3(0, (4.6 + v * 0.6) * sc * 0.78, 0)
		cm.scale = Vector3(2.3, 1.9, 2.3) * sc
		far.add_child(cm)
		n += 1
	for key in by_chunk:
		for v in 3:
			var list: Array = by_chunk[key][v]
			if list.is_empty():
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = SkyRealm._tree(v)
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, list[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Trees_%d_%d_%d" % [key.x, key.y, v]
			mmi.multimesh = mm
			mmi.visibility_range_end = TREE_NEAR
			mmi.visibility_range_end_margin = 10.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			add_child(mmi)
	var joined := MeshBaker.bake(far)
	if joined:
		joined.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		joined.visibility_range_begin = TREE_NEAR - 20.0

## True when a camp, chest, find, the gate or a pad is within `r` of local point `l`.
func _near_spot(l: Vector2, r: float) -> bool:
	for c in SkyLand.CAMPS:
		if l.distance_to(c["at"]) < r + SkyLand.CAMP_R * 0.6:
			return true
	for c in SkyLand.CHESTS:
		if l.distance_to(c["at"]) < r:
			return true
	for f in SkyLand.FINDS:
		if l.distance_to(f["at"]) < r + 3.0:
			return true
	if l.distance_to(SkyLand.GATE) < r + 6.0:
		return true
	for p in SkyLayout.PADS:
		var pl := SkyLand.local(p["at"].x, p["at"].z)
		if l.distance_to(pl) < r + p["r"]:
			return true
	return false

## Grass tufts everywhere but the paving, flowers thick in the meadow; in squares near the hero.
func _grass() -> void:
	var tuft := SkyRealm._tuft_mesh()
	var flower_m := StandardMaterial3D.new()
	flower_m.vertex_color_use_as_albedo = true
	flower_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	flower_m.roughness = 0.7
	var flower_cols := [Color(1.0, 0.95, 0.6), Color(0.85, 0.7, 1.0), Color(1.0, 1.0, 1.0), Color(0.6, 0.85, 1.0)]
	var flowers := []
	for k in flower_cols.size():
		flowers.append(VegetationMeshes.flowers(4600 + k, flower_cols[k]))
	var lo := SkyLand.rel(Vector2(-170, -170))
	var cx := ceili(340.0 / CHUNK)
	for i in cx:
		for j in cx:
			var x0 := lo.x + i * CHUNK
			var z0 := lo.z + j * CHUNK
			var tufts: Array[Transform3D] = []
			var fl := [[], [], [], []]
			for k in 320:
				var x := x0 + _rng.randf() * CHUNK
				var z := z0 + _rng.randf() * CHUNK
				if not SkyLand.contains(x, z, 1.5):
					continue
				var area := SkyLand.area_at(x, z)
				var l := SkyLand.local(x, z)
				if area == &"ruins" and l.distance_to(SkyLand.AREAS[3]["at"]) < 34.0 and _rng.randf() < 0.85:
					continue
				var g := SkyLand.ground(x, z) - Vector3(0, 0.03, 0)
				var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.5))
				tufts.append(Transform3D(b, g))
				if area == &"meadow" and _rng.randf() < 0.45 or area == &"hills" and _rng.randf() < 0.12:
					fl[_rng.randi_range(0, 3)].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), g))
			if not tufts.is_empty():
				_multi("Grass_%d_%d" % [i, j], tuft, SkyRealm._mat("tuft"), tufts, GRASS_NEAR)
			for f in 4:
				if not fl[f].is_empty():
					_multi("Flowers_%d_%d_%d" % [i, j, f], flowers[f], flower_m, fl[f], GRASS_NEAR - 10.0)

func _multi(nm: String, mesh: Mesh, m: Material, list: Array, near: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nm
	mmi.multimesh = mm
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = near
	add_child(mmi)

## Grey boulders and stone teeth on 雲見の丘.
func _rocks(body: StaticBody3D) -> void:
	var list: Array[Transform3D] = []
	var hill: Vector2 = SkyLand.AREAS[2]["at"]
	for k in 26:
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(4.0, 46.0)
		var l := hill + Vector2(cos(a), sin(a)) * d
		var p := SkyLand.rel(l)
		if not SkyLand.contains(p.x, p.z, 12.0) or _near_spot(l, 6.0):
			continue
		var sc := _rng.randf_range(1.2, 3.4) * (1.4 if d < 14.0 else 1.0)
		var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc * _rng.randf_range(0.8, 1.6), sc))
		var g := SkyLand.ground_l(l)
		list.append(Transform3D(b, g - Vector3(0, sc * 0.15, 0)))
		var cs := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = sc * 0.8
		cs.shape = sp
		cs.position = g + Vector3(0, sc * 0.1, 0)
		body.add_child(cs)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = VegetationMeshes.rock(4602)
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Rocks"
	mmi.multimesh = mm
	add_child(mmi)

# --- 古の空都: the broken old city ----------------------------------------------------------------

## Paving, broken columns, wall pieces with windows, arches, and one tall tower. Near the floating
## stone everything stays low (SkyLand.SHORT_NEAR_FLOAT), so only 雲踏み reaches it.
func _ruins(body: StaticBody3D) -> void:
	var r := ruins
	var plaza: Vector2 = SkyLand.AREAS[3]["at"]
	var float_at: Vector2 = SkyLand.chest(&"m_float")["at"]
	var stone := SkyParts.mat("stone")
	var dark := SkyParts.mat("stone_dark")
	var pave_b := _pave_mat()
	# paving: a grid of slabs, some lost
	for i in range(-6, 7):
		for j in range(-6, 7):
			var l := plaza + Vector2(i, j) * 4.0
			if l.distance_to(plaza) > 26.0 or _rng.randf() < 0.22:
				continue
			var g := SkyLand.ground_l(l)
			SkyParts.box(r, Vector3(3.8, 0.12, 3.8), stone if (i + j) % 2 == 0 else pave_b, g + Vector3(0, 0.0, 0), Vector3(0, _rng.randf_range(-0.04, 0.04), 0))
	# a ring of columns around the plaza, broken to different heights
	for k in 14:
		var a := TAU * k / 14.0
		var l := plaza + Vector2(cos(a), sin(a)) * 29.0
		var low := l.distance_to(float_at) < SkyLand.FLOAT_CLEAR
		var h := _rng.randf_range(0.3, SkyLand.SHORT_NEAR_FLOAT - 0.6) if low else _rng.randf_range(2.5, 7.5)
		if _rng.randf() < 0.25:
			_fallen_column(r, body, l, a)
			continue
		_column(r, body, SkyLand.ground_l(l), h)
	# wall pieces with windows, along two old streets
	for w in [[Vector2(78, -6), 0.0, 16.0], [Vector2(70, 36), 1.3, 14.0], [Vector2(96, 12), 1.57, 12.0], [Vector2(40, 34), 0.6, 10.0]]:
		var l2: Vector2 = w[0]
		var low2 := l2.distance_to(float_at) < SkyLand.FLOAT_CLEAR
		_wall(r, body, l2, w[1], w[2], SkyLand.SHORT_NEAR_FLOAT if low2 else 5.2)
	# arches standing alone
	for ar in [[Vector2(100, 36), 0.4], [Vector2(104, -4), 1.2]]:
		var l3: Vector2 = ar[0]
		_arch(r, body, SkyLand.ground_l(l3), ar[1], l3.distance_to(float_at) < SkyLand.FLOAT_CLEAR)
	# the tall tower of the old city, seen from the islands
	var tl := Vector2(40, 62)
	var tg := SkyLand.ground_l(tl)
	SkyParts.cyl(r, 3.2, 3.8, 15.0, stone, tg + Vector3(0, 7.5, 0), 14)
	SkyParts.cyl(r, 3.6, 3.6, 0.6, dark, tg + Vector3(0, 15.2, 0), 14)
	for k in 5:
		var a2 := TAU * k / 5.0
		SkyParts.box(r, Vector3(0.9, 1.6 + (k % 2) * 1.2, 0.9), stone, tg + Vector3(cos(a2) * 3.1, 16.2 + (k % 2) * 0.6, sin(a2) * 3.1))
	for k in 4:
		var a3 := PI * 0.25 + k * PI * 0.5
		SkyParts.box(r, Vector3(0.7, 1.5, 0.25), SkyParts.mat("window"), tg + Vector3(cos(a3) * 3.55, 10.0, sin(a3) * 3.55), Vector3(0, -a3 + PI * 0.5, 0))
	SkyParts._solid(self, Vector3(6.6, 15.0, 6.6), tg + Vector3(0, 7.5, 0))
	MeshBaker.bake(r)
	var top := SkyParts.ball(r, 0.9, SkyParts.mat("glow"), tg + Vector3(0, 18.2, 0), Vector3(1, 1.6, 1))
	top.set_meta("move", true)
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _pave_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.74, 0.78)
	m.roughness = 0.9
	return m

func _column(r: Node3D, _body: StaticBody3D, g: Vector3, h: float) -> void:
	SkyParts.box(r, Vector3(1.6, 0.4, 1.6), SkyParts.mat("stone_dark"), g + Vector3(0, 0.2, 0))
	SkyParts.cyl(r, 0.55, 0.62, h, SkyParts.mat("stone"), g + Vector3(0, 0.4 + h * 0.5, 0), 10)
	SkyParts.box(r, Vector3(1.2, 0.18, 1.0), SkyParts.mat("stone"), g + Vector3(0.1, 0.4 + h + 0.05, 0), Vector3(0.12, 0.4, 0.2))
	SkyParts._solid(self, Vector3(1.2, h + 0.4, 1.2), g + Vector3(0, (h + 0.4) * 0.5, 0))

func _fallen_column(r: Node3D, body: StaticBody3D, l: Vector2, a: float) -> void:
	var g := SkyLand.ground_l(l)
	var len := _rng.randf_range(4.0, 6.5)
	var yaw := a + _rng.randf_range(0.8, 2.2)
	var dir := Vector3(cos(yaw), 0, -sin(yaw))
	SkyParts.cyl(r, 0.55, 0.6, len, SkyParts.mat("stone"), g + dir * len * 0.5 + Vector3(0, 0.45, 0), 10, Vector3(0, yaw, PI * 0.5))
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(len, 0.9, 1.0)
	cs.shape = bs
	cs.position = g + dir * len * 0.5 + Vector3(0, 0.45, 0)
	cs.rotation.y = yaw
	body.add_child(cs)

## A wall piece `len` long at local `l`, turned `yaw`, with two window holes (built in parts).
func _wall(r: Node3D, _body: StaticBody3D, l: Vector2, yaw: float, len: float, h: float) -> void:
	var g := SkyLand.ground_l(l)
	var along := Vector3(cos(yaw), 0, -sin(yaw))
	var parts := [[-0.5, -0.32], [-0.18, 0.18], [0.32, 0.5]] # solid stretches (share of the length)
	for pr in parts:
		var a: float = pr[0]
		var b: float = pr[1]
		var mid := (a + b) * 0.5 * len
		var ln := (b - a) * len
		var hh := h * _rng.randf_range(0.75, 1.0)
		SkyParts.box(r, Vector3(ln, hh, 0.9), SkyParts.mat("stone"), g + along * mid + Vector3(0, hh * 0.5 - 0.3, 0), Vector3(0, yaw, 0))
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(ln, hh, 0.9)
		cs.shape = bs
		cs.position = g + along * mid + Vector3(0, hh * 0.5 - 0.3, 0)
		cs.rotation.y = yaw
		_body_of().add_child(cs)
	# sills under the windows
	for x in [-0.25, 0.25]:
		SkyParts.box(r, Vector3(len * 0.12, 1.1, 0.95), SkyParts.mat("stone_dark"), g + along * x * len + Vector3(0, 0.25, 0), Vector3(0, yaw, 0))

func _arch(r: Node3D, _body: StaticBody3D, g: Vector3, yaw: float, low: bool) -> void:
	var h := 3.6 if low else 6.0
	var along := Vector3(cos(yaw), 0, -sin(yaw))
	for s in [-1.0, 1.0]:
		var p: Vector3 = g + along * s * 2.4
		SkyParts.box(r, Vector3(1.1, h, 1.1), SkyParts.mat("stone"), p + Vector3(0, h * 0.5, 0), Vector3(0, yaw, 0))
		SkyParts._solid(self, Vector3(1.1, h, 1.1), p + Vector3(0, h * 0.5, 0))
	SkyParts.box(r, Vector3(6.2, 0.8, 1.3), SkyParts.mat("stone"), g + Vector3(0, h + 0.4, 0), Vector3(0, yaw, 0))
	SkyParts.box(r, Vector3(1.0, 0.7, 1.32), SkyParts.mat("glow"), g + Vector3(0, h + 0.4, 0), Vector3(0, yaw, 0))

func _body_of() -> StaticBody3D:
	return get_node("Body") as StaticBody3D

# --- under the rim, over the rim ------------------------------------------------------------------

## Roots and rocks hanging under the rim, and small rocks floating beside it.
func _hanging() -> void:
	var deco := Node3D.new()
	deco.name = "Hanging"
	add_child(deco)
	for k in 70:
		var a := _rng.randf() * TAU
		var p := SkyLand.rim_point(a, _rng.randf_range(2.0, 14.0))
		var ln := _rng.randf_range(3.0, 11.0)
		var cy := CylinderMesh.new()
		cy.top_radius = _rng.randf_range(0.12, 0.3)
		cy.bottom_radius = 0.04
		cy.height = ln
		cy.radial_segments = 5
		cy.rings = 1
		var rt := SkyRealm._part(deco, cy, SkyRealm._mat("root"), p + Vector3(0, -3.0 - ln * 0.5, 0))
		rt.rotation = Vector3(_rng.randf_range(-0.2, 0.2), 0, _rng.randf_range(-0.2, 0.2))
	for k in 22:
		var a2 := _rng.randf() * TAU
		var p2 := SkyLand.rim_point(a2, -_rng.randf_range(8.0, 26.0))
		var sm := SphereMesh.new()
		sm.radius = _rng.randf_range(1.0, 3.2)
		sm.height = sm.radius * 1.2
		sm.radial_segments = 8
		sm.rings = 4
		var at := p2 + Vector3(0, _rng.randf_range(-14.0, 3.0), 0)
		var rk := SkyRealm._part(deco, sm, SkyRealm._mat("rock"), at)
		rk.scale = Vector3(1.0, 0.7, 1.1)
		var cone := CylinderMesh.new()
		cone.top_radius = sm.radius * 0.85
		cone.bottom_radius = 0.05
		cone.height = sm.radius * 1.8
		cone.radial_segments = 6
		cone.rings = 1
		SkyRealm._part(deco, cone, SkyRealm._mat("under"), at + Vector3(0, -sm.radius * 0.9, 0))
	var joined := MeshBaker.bake(deco)
	if joined:
		joined.visibility_range_end = 420.0

## Two falls pour over the rim and fade into the air (one is the find 雲落ちの滝).
func _falls() -> void:
	for f in [SkyLand.FINDS[1]["at"], Vector2(-30, -140)]:
		var l: Vector2 = f
		var a := atan2(l.y, l.x)
		var lip := SkyLand.rim_point(a, 0.5)
		var out := Vector3(cos(a), 0, sin(a))
		var root := Node3D.new()
		root.name = "Falls"
		add_child(root)
		root.position = lip
		root.rotation.y = atan2(out.x, out.z)
		var q := QuadMesh.new()
		q.size = Vector2(4.5, 46.0)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = _falls_mat()
		mi.position = Vector3(0, -22.5, 1.2)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		var stream := SkyParts.box(root, Vector3(3.8, 0.25, 4.0), SkyParts.mat("water"), Vector3(0, 0.1, -1.0))
		stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static var _fall_m: ShaderMaterial
func _falls_mat() -> ShaderMaterial:
	if _fall_m == null:
		_fall_m = ShaderMaterial.new()
		_fall_m.shader = load("res://shaders/sky_falls.gdshader")
	return _fall_m

## Low bushes and ferny clumps under the trees of 空の森 and along the hill's foot (one mesh).
func _bushes() -> void:
	var root := Node3D.new()
	root.name = "Bushes"
	add_child(root)
	var mats := []
	for c in [Color(0.24, 0.42, 0.24), Color(0.32, 0.52, 0.28), Color(0.4, 0.56, 0.3)]:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 1.0
		mats.append(m)
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 8
	sm.rings = 4
	var n := 0
	var tries := 0
	while n < 120 and tries < 3000:
		tries += 1
		var l := Vector2(_rng.randf_range(-150, 60), _rng.randf_range(-60, 150))
		var p := SkyLand.rel(l)
		if not SkyLand.contains(p.x, p.z, 8.0) or _near_spot(l, 5.0):
			continue
		var area := SkyLand.area_at(p.x, p.z)
		if not (area == &"forest" or (area == &"hills" and _rng.randf() < 0.3)):
			continue
		var g := SkyLand.ground_l(l)
		var s := _rng.randf_range(0.5, 1.2)
		for k in _rng.randi_range(1, 3):
			var off := Vector3(_rng.randf_range(-0.8, 0.8), 0, _rng.randf_range(-0.8, 0.8)) * s
			var mi := SkyParts._put(root, sm, mats[_rng.randi_range(0, 2)], g + off + Vector3(0, 0.25 * s, 0))
			mi.scale = Vector3(1.2, 0.75, 1.1) * s * _rng.randf_range(0.7, 1.1)
		n += 1
	var joined := MeshBaker.bake(root)
	if joined:
		joined.visibility_range_end = 150.0
		joined.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
