class_name SkyParts
extends RefCounted
## The things that stand on the floating islands, built from simple shapes (plain parts are joined
## per material): the wind shrines, the six finds, the old wind pillar, the guardian's ring of
## stones and the lantern on its altar. Moving parts are returned so SkyRealm can turn them.

static var _m := {}

static func mat(id: String) -> StandardMaterial3D:
	if _m.has(id):
		return _m[id]
	var m := StandardMaterial3D.new()
	m.roughness = 0.85
	match id:
		"stone":
			m.albedo_color = Color(0.82, 0.8, 0.74)
		"stone_dark":
			m.albedo_color = Color(0.55, 0.56, 0.6)
		"brass":
			m.albedo_color = Color(0.86, 0.72, 0.42)
			m.metallic = 0.6
			m.roughness = 0.35
		"cloth":
			m.albedo_color = Color(0.92, 0.95, 1.0)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"glow":
			m.albedo_color = Color(0.75, 0.95, 1.0)
			m.emission_enabled = true
			m.emission = Color(0.55, 0.88, 1.0)
			m.emission_energy_multiplier = 1.8
		"moss":
			m.albedo_color = Color(0.4, 0.75, 0.6)
			m.emission_enabled = true
			m.emission = Color(0.35, 0.95, 0.75)
			m.emission_energy_multiplier = 0.9
		"stem":
			m.albedo_color = Color(0.45, 0.68, 0.42)
		"bell":
			m.albedo_color = Color(0.85, 0.95, 1.0, 0.55)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.emission_enabled = true
			m.emission = Color(0.6, 0.85, 1.0)
			m.emission_energy_multiplier = 0.8
			m.roughness = 0.1
		"water":
			m.albedo_color = Color(0.75, 0.9, 1.0, 0.4)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.emission_enabled = true
			m.emission = Color(0.5, 0.8, 1.0)
			m.emission_energy_multiplier = 0.5
			m.roughness = 0.05
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"window":
			m.albedo_color = Color(0.08, 0.1, 0.14)
		"lamp_off":
			m.albedo_color = Color(0.55, 0.62, 0.7, 0.8)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.2
		"root_wood":
			m.albedo_color = Color(0.38, 0.29, 0.21)
			m.roughness = 0.95
		"mist":
			m.albedo_color = Color(0.95, 0.97, 1.0, 0.45)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		"hide":
			m.albedo_color = Color(0.62, 0.5, 0.36)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"twig":
			m.albedo_color = Color(0.45, 0.36, 0.25)
		"feather":
			m.albedo_color = Color(0.86, 0.9, 0.96)
		"veil":
			m.albedo_color = Color(0.7, 0.92, 1.0, 0.5)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"lamp_on":
			m.albedo_color = Color(1.0, 0.92, 0.7)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.82, 0.5)
			m.emission_energy_multiplier = 4.0
	_m[id] = m
	return m

static func box(p: Node3D, size: Vector3, m: Material, at: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _put(p, b, m, at, rot)

static func cyl(p: Node3D, top: float, bottom: float, h: float, m: Material, at: Vector3, segs := 10, rot := Vector3.ZERO) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	return _put(p, c, m, at, rot)

static func ball(p: Node3D, r: float, m: Material, at: Vector3, sc := Vector3.ONE) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 10
	s.rings = 6
	var mi := _put(p, s, m, at)
	mi.scale = sc
	return mi

static func _put(p: Node3D, mesh: Mesh, m: Material, at: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = at
	mi.rotation = rot
	p.add_child(mi)
	return mi

static func _solid(root: Node3D, size: Vector3, at: Vector3) -> void:
	var body := root.get_node_or_null("Body") as StaticBody3D
	if body == null:
		body = StaticBody3D.new()
		body.name = "Body"
		root.add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = at
	body.add_child(cs)

## 風の祠: four short stone posts and a three-bladed vane turning over a round step.
## Returns {"root", "vane"}.
static func shrine() -> Dictionary:
	var root := Node3D.new()
	cyl(root, 2.6, 2.9, 0.35, mat("stone"), Vector3(0, 0.1, 0), 16)
	for k in 4:
		var a := TAU * k / 4.0 + PI * 0.25
		box(root, Vector3(0.5, 2.2, 0.5), mat("stone"), Vector3(cos(a) * 2.2, 1.2, sin(a) * 2.2))
		box(root, Vector3(0.7, 0.2, 0.7), mat("stone_dark"), Vector3(cos(a) * 2.2, 2.35, sin(a) * 2.2))
		_solid(root, Vector3(0.5, 2.2, 0.5), Vector3(cos(a) * 2.2, 1.2, sin(a) * 2.2))
	cyl(root, 0.12, 0.16, 3.2, mat("brass"), Vector3(0, 1.9, 0), 8)
	MeshBaker.bake(root)
	var vane := Node3D.new()
	vane.position = Vector3(0, 3.5, 0)
	root.add_child(vane)
	for k in 3:
		var arm := Node3D.new()
		arm.rotation.y = TAU * k / 3.0
		vane.add_child(arm)
		box(arm, Vector3(1.5, 0.05, 0.5), mat("cloth"), Vector3(0.85, 0, 0), Vector3(0.35, 0, 0))
	ball(vane, 0.22, mat("glow"), Vector3.ZERO)
	return {"root": root, "vane": vane}

## The way out of a realm: a pale stone gate with a veil of light (no lamp).
static func exit_gate() -> Node3D:
	var root := Node3D.new()
	for x in [-1.3, 1.3]:
		box(root, Vector3(0.55, 3.4, 0.55), mat("stone"), Vector3(x, 1.7, 0))
		_solid(root, Vector3(0.55, 3.4, 0.55), Vector3(x, 1.7, 0))
	box(root, Vector3(3.3, 0.5, 0.7), mat("stone"), Vector3(0, 3.55, 0))
	MeshBaker.bake(root)
	var veil := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.05, 3.1)
	veil.mesh = q
	var vm := StandardMaterial3D.new()
	vm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vm.albedo_color = Color(0.7, 0.9, 1.0, 0.45)
	vm.cull_mode = BaseMaterial3D.CULL_DISABLED
	veil.material_override = vm
	veil.position = Vector3(0, 1.6, 0)
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(veil)
	return root

## The visible mark of a realm find. Returns {"root", "spin": [nodes], "bob": [nodes], "rise": [[node, h]]}.
static func find(id: StringName) -> Dictionary:
	var root := Node3D.new()
	var out := {"root": root, "spin": [], "bob": [], "rise": []}
	match id:
		&"sky_moss": # glowing moss on the underside of a tilted rock
			var rock := ball(root, 1.1, mat("stone_dark"), Vector3(0, 0.7, 0), Vector3(1.3, 0.7, 1.0))
			rock.rotation.z = 0.5
			for k in 7:
				var a := TAU * k / 7.0
				cyl(root, 0.32, 0.36, 0.06, mat("moss"), Vector3(cos(a) * 0.7, 0.2 + (k % 3) * 0.12, sin(a) * 0.55), 8)
		&"sky_windbell": # thin stems with clear bells
			for k in 6:
				var a2 := TAU * k / 6.0
				var h := 0.9 + (k % 3) * 0.3
				var at := Vector3(cos(a2) * 0.5, h * 0.5, sin(a2) * 0.5)
				cyl(root, 0.02, 0.03, h, mat("stem"), at, 5, Vector3(sin(a2) * 0.15, 0, cos(a2) * 0.15))
				ball(root, 0.13, mat("bell"), at + Vector3(0, h * 0.5 + 0.08, 0), Vector3(1, 1.2, 1))
		&"sky_inverse_falls": # a thin rope of water climbing from the edge into the sky
			cyl(root, 0.32, 0.55, 14.0, mat("water"), Vector3(0, 7.0, 0), 10)
			cyl(root, 1.2, 1.4, 0.3, mat("water"), Vector3(0, 0.15, 0), 14)
			for k in 6:
				var drop := ball(root, 0.18, mat("water"), Vector3(0.3 * cos(k), 0.0, 0.3 * sin(k)))
				drop.set_meta("move", true)
				out["rise"].append([drop, 14.0])
		&"sky_stepstones": # the floating feet of an old stone bridge
			for k in 5:
				var st := box(root, Vector3(1.4, 0.7, 1.4), mat("stone"), Vector3(0, -0.6, -2.5 - k * 2.6), Vector3(0, k * 0.3, 0.1))
				st.set_meta("move", true)
				out["bob"].append(st)
			box(root, Vector3(2.0, 0.9, 2.0), mat("stone"), Vector3(0, 0.3, 0))
		&"sky_ring_dais": # the dais of the lost ring: the wind still turns above it
			cyl(root, 2.0, 2.3, 0.5, mat("stone"), Vector3(0, 0.25, 0), 14)
			for k in 3:
				var a3 := TAU * k / 3.0
				box(root, Vector3(0.45, 1.2 + k * 0.5, 0.45), mat("stone"), Vector3(cos(a3) * 1.6, 0.8 + k * 0.25, sin(a3) * 1.6), Vector3(0, a3, 0.12 * k))
			var ring := Node3D.new()
			ring.position = Vector3(0, 2.6, 0)
			root.add_child(ring)
			var tm := TorusMesh.new()
			tm.inner_radius = 1.5
			tm.outer_radius = 1.6
			tm.rings = 24
			tm.ring_segments = 4
			var rm := _put(ring, tm, mat("glow"), Vector3.ZERO, Vector3(0.3, 0, 0))
			rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			out["spin"].append([ring, 0.9])
		&"sky_observatory": # a small round tower, every window to where the land was
			cyl(root, 1.6, 1.9, 6.0, mat("stone"), Vector3(0, 3.0, 0), 12)
			cyl(root, 0.0, 2.3, 2.0, mat("stone_dark"), Vector3(0, 7.0, 0), 12)
			for k in 4:
				var a4 := PI * 0.2 + k * 0.32
				box(root, Vector3(0.5, 1.2, 0.2), mat("window"), Vector3(cos(a4) * 1.72, 4.2, sin(a4) * 1.72), Vector3(0, -a4 + PI * 0.5, 0))
			_solid(root, Vector3(3.2, 6.0, 3.2), Vector3(0, 3.0, 0))
		&"sky_cloudtree": # the great tree of 空の森, mist curling from its crown
			var tree := MeshInstance3D.new()
			tree.mesh = VegetationMeshes.tree(9177, 9.5, 1, 2.2, 1.6)
			tree.scale = Vector3.ONE * 1.35
			tree.set_meta("move", true) # kept apart from the baked parts (its own materials)
			root.add_child(tree)
			for k in 6:
				var a5 := TAU * k / 6.0
				box(root, Vector3(2.4, 0.5, 0.6), mat("root_wood"), Vector3(cos(a5) * 1.6, 0.15, sin(a5) * 1.6), Vector3(0, -a5, -0.25))
			var mist := Node3D.new()
			mist.position = Vector3(0, 10.5, 0)
			root.add_child(mist)
			for k in 5:
				var a6 := TAU * k / 5.0
				var puff := ball(mist, 1.6, mat("mist"), Vector3(cos(a6) * 4.2, sin(a6 * 2.0) * 0.6, sin(a6) * 4.2), Vector3(1.6, 0.6, 1.2))
				puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				puff.set_meta("move", true)
			out["spin"].append([mist, 0.15])
			_solid(root, Vector3(1.8, 6.0, 1.8), Vector3(0, 3.0, 0))
		&"sky_rimfalls": # a lookout stone on the rim beside the falls
			box(root, Vector3(2.2, 0.6, 1.6), mat("stone"), Vector3(0, 0.3, 0), Vector3(0, 0.2, 0))
			box(root, Vector3(0.4, 1.4, 0.4), mat("stone"), Vector3(-0.7, 1.2, 0))
			box(root, Vector3(1.2, 0.18, 0.5), mat("stone_dark"), Vector3(-0.45, 1.95, 0), Vector3(0, 0, 0.12))
			for k in 5:
				cyl(root, 0.3, 0.34, 0.06, mat("moss"), Vector3(0.5 + (k % 2) * 0.3, 0.62, -0.5 + k * 0.25), 8)
			_solid(root, Vector3(2.2, 0.6, 1.6), Vector3(0, 0.3, 0))
		&"sky_star_floor": # a round floor of dark stone set with glowing stones in the islands' order
			cyl(root, 4.2, 4.4, 0.16, mat("stone_dark"), Vector3(0, 0.08, 0), 24)
			cyl(root, 4.5, 4.5, 0.1, mat("brass"), Vector3(0, 0.03, 0), 24)
			var sky_l := SkyLand.outline(24)
			var lo := Vector2(INF, INF)
			var hi := Vector2(-INF, -INF)
			for i in SkyLayout.ISLANDS:
				lo = Vector2(minf(lo.x, i["at"].x), minf(lo.y, i["at"].z))
				hi = Vector2(maxf(hi.x, i["at"].x), maxf(hi.y, i["at"].z))
			var k2 := 7.0 / maxf(hi.x - lo.x, hi.y - lo.y)
			var mid := (lo + hi) * 0.5
			for i in SkyLayout.ISLANDS:
				if i.get("cloud", false):
					continue
				var q := (Vector2(i["at"].x, i["at"].z) - mid) * k2
				cyl(root, 0.05 + i["r"] * 0.012, 0.05 + i["r"] * 0.012, 0.05, mat("glow"), Vector3(q.x, 0.18, q.y), 6)
			for k in sky_l.size():
				var q2 := (sky_l[k] - mid) * k2
				cyl(root, 0.08, 0.08, 0.05, mat("moss"), Vector3(q2.x, 0.18, q2.y), 5)
		&"sky_hidden_bell": # a small bell tower of pale stone, the bell of clear crystal
			for k in 4:
				var a7 := TAU * k / 4.0 + PI * 0.25
				box(root, Vector3(0.45, 4.0, 0.45), mat("stone"), Vector3(cos(a7) * 1.1, 2.0, sin(a7) * 1.1))
				_solid(root, Vector3(0.45, 4.0, 0.45), Vector3(cos(a7) * 1.1, 2.0, sin(a7) * 1.1))
			cyl(root, 0.0, 1.9, 1.4, mat("stone_dark"), Vector3(0, 4.7, 0), 4, Vector3(0, PI * 0.25, 0))
			box(root, Vector3(2.4, 0.3, 2.4), mat("stone"), Vector3(0, 0.15, 0))
			var bell := Node3D.new()
			bell.position = Vector3(0, 3.6, 0)
			root.add_child(bell)
			var b := cyl(bell, 0.25, 0.6, 0.8, mat("bell"), Vector3(0, -0.4, 0), 12)
			b.set_meta("move", true)
			out["spin"].append([bell, 0.6])
	MeshBaker.bake(root)
	return out

## The old wind pillar beside the observatory (考古学 Lv9): a stone base and a column of light.
## Returns {"root", "beam"} (the beam shows once it is set going).
static func device(on: bool) -> Dictionary:
	var root := Node3D.new()
	cyl(root, 1.1, 1.3, 0.9, mat("stone_dark"), Vector3(0, 0.45, 0), 8)
	for k in 4:
		var a := TAU * k / 4.0
		box(root, Vector3(0.25, 0.5, 0.25), mat("brass"), Vector3(cos(a) * 0.95, 1.1, sin(a) * 0.95))
	_solid(root, Vector3(2.2, 0.9, 2.2), Vector3(0, 0.45, 0))
	MeshBaker.bake(root)
	var beam := cyl(root, 0.35, 0.45, 9.0, mat("glow"), Vector3(0, 5.4, 0), 10)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.visible = on
	return {"root": root, "beam": beam}

## The guardian's island: six stones in a ring and the altar with its lantern (lit once the
## guardian has fallen). Returns {"root", "lamp" (the lantern's glass), "light"}.
static func boss_ring(lit: bool) -> Dictionary:
	var root := Node3D.new()
	for k in 6:
		var a := TAU * k / 6.0 + 0.3
		var h := 3.0 + (k % 2) * 1.4
		box(root, Vector3(1.0, h, 0.8), mat("stone"), Vector3(cos(a) * 17.0, h * 0.5, sin(a) * 17.0), Vector3(0, -a, 0))
		box(root, Vector3(1.3, 0.3, 1.1), mat("stone_dark"), Vector3(cos(a) * 17.0, h + 0.1, sin(a) * 17.0), Vector3(0, -a, 0))
		_solid(root, Vector3(1.0, h, 0.8), Vector3(cos(a) * 17.0, h * 0.5, sin(a) * 17.0))
	# the altar on the far side
	var alt := Vector3(0, 0, 19.5)
	cyl(root, 1.4, 1.7, 1.0, mat("stone"), alt + Vector3(0, 0.5, 0), 12)
	for x in [-0.9, 0.9]:
		box(root, Vector3(0.25, 3.2, 0.25), mat("stone_dark"), alt + Vector3(x, 2.6, 0))
	box(root, Vector3(2.2, 0.25, 0.4), mat("stone_dark"), alt + Vector3(0, 4.2, 0))
	_solid(root, Vector3(2.8, 1.0, 2.8), alt + Vector3(0, 0.5, 0))
	MeshBaker.bake(root)
	var lamp := ball(root, 0.45, mat("lamp_on" if lit else "lamp_off"), alt + Vector3(0, 3.1, 0), Vector3(1, 1.3, 1))
	lamp.set_meta("move", true)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.85, 0.55)
	light.light_energy = 2.2
	light.omni_range = 12.0
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 80.0
	light.distance_fade_length = 20.0
	light.position = alt + Vector3(0, 3.1, 0)
	light.visible = lit
	root.add_child(light)
	return {"root": root, "lamp": lamp, "light": light}

static func light_lamp(d: Dictionary) -> void:
	(d["lamp"] as MeshInstance3D).material_override = mat("lamp_on")
	(d["light"] as OmniLight3D).visible = true

# --- 天原 (the great land) -----------------------------------------------------------------------

## A monster camp: a ring of leaning stakes, a big nest of twigs with feathers, a hide on a frame
## and a few bones. One baked mesh.
static func camp(seed: int) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for k in 9:
		var a := TAU * k / 9.0 + rng.randf_range(-0.1, 0.1)
		var h := rng.randf_range(1.2, 2.1)
		var at := Vector3(cos(a) * 7.0, h * 0.5 - 0.15, sin(a) * 7.0)
		cyl(root, 0.06, 0.12, h, mat("twig"), at, 6, Vector3(sin(a) * 0.3, 0, -cos(a) * 0.3))
	for k in 10: # the nest
		var a2 := TAU * k / 10.0
		box(root, Vector3(2.2, 0.22, 0.22), mat("twig"), Vector3(cos(a2) * 1.1, 0.25 + (k % 2) * 0.12, sin(a2) * 1.1), Vector3(0, -a2 + PI * 0.5, 0.2))
	for k in 6:
		var a3 := TAU * k / 6.0 + 0.3
		var f := PrismMesh.new()
		f.size = Vector3(0.18, 0.7, 0.05)
		var fm := _put(root, f, mat("feather"), Vector3(cos(a3) * 0.9, 0.6, sin(a3) * 0.9), Vector3(0.4, a3, 0.3))
		fm.scale = Vector3.ONE
	ball(root, 0.32, mat("stone"), Vector3(0.2, 0.32, -0.1), Vector3(1, 0.8, 1.2)) # an egg-like stone
	# a hide stretched on a frame
	var hf := Vector3(4.2, 0, 2.0)
	for x in [-0.8, 0.8]:
		cyl(root, 0.06, 0.08, 2.0, mat("twig"), hf + Vector3(x, 1.0, 0), 6)
	box(root, Vector3(1.6, 1.3, 0.04), mat("hide"), hf + Vector3(0, 1.2, 0), Vector3(0, 0, 0.05))
	for k in 3:
		box(root, Vector3(0.7, 0.1, 0.12), mat("lamp_off"), Vector3(-3.2 + k * 0.5, 0.05, -3.0 + k * 0.3), Vector3(0, k * 0.9, 0))
	MeshBaker.bake(root)
	return root

## 風鳴りの空殿's gate: a stone stair up to a deep arch with a veil of light, two broken spires and
## a lit crystal on top. Returns {"root", "door" (local, where [E] works), "out" (local stand point)}.
static func sky_gate() -> Dictionary:
	var root := Node3D.new()
	box(root, Vector3(11.0, 0.6, 9.0), mat("stone_dark"), Vector3(0, -0.22, -1.5)) # a worn floor, flush with the ground
	for k in 3:
		box(root, Vector3(6.0 - k * 1.2, 0.6, 1.2), mat("stone"), Vector3(0, -0.2, 3.9 + k * 1.3))
	for s in [-1.0, 1.0]:
		box(root, Vector3(1.8, 7.5, 2.4), mat("stone"), Vector3(s * 2.8, 4.55, -2.0))
		_solid(root, Vector3(1.8, 7.5, 2.4), Vector3(s * 2.8, 4.55, -2.0))
		box(root, Vector3(2.1, 0.5, 2.7), mat("stone_dark"), Vector3(s * 2.8, 8.4, -2.0))
		cyl(root, 0.0, 0.8, 3.2 + (0.8 if s > 0 else 0.0), mat("stone"), Vector3(s * 2.8, 10.3 + (0.4 if s > 0 else 0.0), -2.0), 6)
	box(root, Vector3(7.4, 1.2, 2.6), mat("stone"), Vector3(0, 8.0, -2.0))
	box(root, Vector3(4.0, 6.6, 0.6), mat("window"), Vector3(0, 4.1, -3.0)) # the dark way in
	cyl(root, 0.3, 0.3, 0.5, mat("brass"), Vector3(0, 8.85, -0.8), 8)
	MeshBaker.bake(root)
	var veil := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(3.8, 6.3)
	veil.mesh = q
	veil.material_override = mat("veil")
	veil.position = Vector3(0, 4.0, -1.9)
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(veil)
	var gem := ball(root, 0.55, mat("glow"), Vector3(0, 9.6, -2.0), Vector3(1, 1.5, 1))
	gem.set_meta("move", true)
	gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := OmniLight3D.new()
	light.light_color = Color(0.6, 0.85, 1.0)
	light.light_energy = 1.6
	light.omni_range = 9.0
	light.position = Vector3(0, 4.0, -0.5)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 70.0
	light.distance_fade_length = 15.0
	root.add_child(light)
	return {"root": root, "door": Vector3(0, 1.0, -0.6), "out": Vector3(0, 0.6, 5.2)}

## The floating stone over the old city: a slab of pale stone with a glowing underside.
static func float_stone() -> Node3D:
	var root := Node3D.new()
	box(root, Vector3(3.4, 0.7, 3.0), mat("stone"), Vector3(0, -0.35, 0), Vector3(0, 0.3, 0))
	cyl(root, 1.3, 0.1, 1.8, mat("stone_dark"), Vector3(0, -1.6, 0), 7)
	_solid(root, Vector3(3.2, 0.7, 2.8), Vector3(0, -0.35, 0))
	MeshBaker.bake(root)
	var g := cyl(root, 0.5, 0.5, 0.06, mat("glow"), Vector3(0, -2.55, 0), 10)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root

## A cloud step: a few soft puffs (its own material, so it can thin away alone).
static func cloud_puffs(r: float) -> Dictionary:
	var root := Node3D.new()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.97, 0.98, 1.0, 0.9)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color(0.75, 0.85, 1.0)
	m.emission_energy_multiplier = 0.25
	m.roughness = 1.0
	for k in 5:
		var a := TAU * k / 5.0
		var p := ball(root, r * 0.55, m, Vector3(cos(a) * r * 0.55, -0.35, sin(a) * r * 0.55), Vector3(1.0, 0.45, 1.0))
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mid := ball(root, r * 0.7, m, Vector3(0, -0.3, 0), Vector3(1.0, 0.4, 1.0))
	mid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return {"root": root, "mat": m}

## 風鳴りの空殿: a wind stone (a carved post with a dark crystal that lights when rung).
static func wind_stone() -> Dictionary:
	var root := Node3D.new()
	cyl(root, 0.9, 1.1, 0.4, mat("stone_dark"), Vector3(0, 0.2, 0), 8)
	box(root, Vector3(0.7, 2.6, 0.7), mat("stone"), Vector3(0, 1.7, 0), Vector3(0, PI * 0.25, 0))
	for k in 3:
		box(root, Vector3(0.8, 0.12, 0.8), mat("brass"), Vector3(0, 0.9 + k * 0.7, 0), Vector3(0, PI * 0.25, 0))
	_solid(root, Vector3(0.9, 3.0, 0.9), Vector3(0, 1.5, 0))
	MeshBaker.bake(root)
	var gem := ball(root, 0.38, mat("lamp_off"), Vector3(0, 3.35, 0), Vector3(1, 1.5, 1))
	gem.set_meta("move", true)
	return {"root": root, "gem": gem}

static func ring_stone(d: Dictionary) -> void:
	(d["gem"] as MeshInstance3D).material_override = mat("glow")
	var l := OmniLight3D.new()
	l.light_color = Color(0.6, 0.88, 1.0)
	l.light_energy = 1.8
	l.omni_range = 8.0
	l.position = Vector3(0, 3.3, 0)
	(d["root"] as Node3D).add_child(l)
