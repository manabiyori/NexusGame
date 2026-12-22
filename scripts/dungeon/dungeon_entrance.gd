class_name DungeonEntrance
extends Node3D
## A dungeon's door on the map. Small ones are a stone doorway in a rocky mound; big ones a
## ruined gate themed to their area with a glowing beacon visible from afar. Sites that need a
## power put the door out of reach: on a sheer rock (根渡り), on a tall ledge (風乗り) or at the
## bottom of a lake (水息).

const CLIMB_HEIGHT := 11.0
const LEDGE_HEIGHT := 2.9 ## above the highest ground beside it: past one jump (2.15 m), within two

var site: Dictionary
var _door_at := Vector3.ZERO ## local
var _out_at := Vector3.ZERO ## local, where the player stands on leaving

func build(s: Dictionary, gen: TerrainGen, on_enter: Callable) -> void:
	site = s
	var p: Vector3 = s["pos"]
	position = p
	rotation.y = atan2(-p.x, -p.z) # door (local +Z) faces the village
	var base := 0.0
	match s["needs"]:
		&"root_climb":
			var g := _ground_span(gen, p, 4.2)
			base = g.y + CLIMB_HEIGHT
			_pillar(base, g.x - 1.0, 4.2, true)
		&"wind_ride":
			# measured from the highest ground beside it, so no slope lets a plain jump reach it
			var g2 := _ground_span(gen, p, 3.6)
			base = maxf(g2.x + LEDGE_HEIGHT + 1.3, g2.y + LEDGE_HEIGHT - 0.4)
			_pillar(base, g2.x - 1.0, 3.6, false)
	if s.get("realm", false):
		_realm_gate(base, s["kind"])
	elif s["big"]:
		_big_gate(base, s["biome"])
	else:
		_small_door(base)
	if s["needs"] == &"water_breath":
		_out_at = Vector3(0, TerrainGen.WATER_LEVEL - p.y - 0.6, 4.0)
	else:
		_out_at = Vector3(0, base + 0.4, 3.2)
	var inter := Interactable.make("入る：" + s["name"], 3.0, on_enter)
	inter.position = _door_at + Vector3(0, 1.0, 1.4)
	add_child(inter)

## World position to stand at when coming back out.
func return_point() -> Vector3:
	return to_global(_out_at)

func _small_door(base: float) -> void:
	var stone := BuildPieces.mat(&"stone")
	var body := StaticBody3D.new()
	add_child(body)
	# a mound of rough blocks around the doorway
	var rng := RandomNumberGenerator.new()
	rng.seed = site["seed"]
	for i in 9:
		var a := PI * (i / 8.0)
		var r := 2.6
		var sz := Vector3(rng.randf_range(1.4, 2.2), rng.randf_range(1.8, 3.4), rng.randf_range(1.4, 2.2))
		var at := Vector3(cos(a) * r, base + sz.y * 0.5 - 0.3, -sin(a) * r * 0.7 - 1.2)
		_block(body, sz, stone, at, rng.randf() * PI)
	_block(body, Vector3(3.6, 1.0, 2.8), stone, Vector3(0, base + 3.3, -1.0), 0.0)
	for x in [-1.25, 1.25]:
		_block(body, Vector3(0.7, 3.0, 0.8), stone, Vector3(x, base + 1.5, 0.0), 0.0)
	_dark_door(Vector3(0, base + 1.4, -0.2), Vector2(1.8, 2.8))
	for x in [-1.7, 1.7]:
		var t := Node3D.new()
		add_child(t)
		BuildPieces._flame(t, Vector3(x, base + 2.4, 0.5), 0.7, 1.4, 8.0)
		_fade_lights(t)
	_door_at = Vector3(0, base, 0)

func _big_gate(base: float, biome: StringName) -> void:
	var theme: Array = DungeonFloor.THEMES.get(biome, DungeonFloor.THEMES[&"stone"])
	var stone := StandardMaterial3D.new()
	stone.albedo_color = theme[0].lightened(0.1)
	stone.roughness = 0.9
	var stone2 := BuildPieces.mat(&"stone")
	var accent := StandardMaterial3D.new()
	accent.albedo_color = theme[2]
	accent.emission_enabled = true
	accent.emission = theme[2]
	accent.emission_energy_multiplier = 1.6
	var body := StaticBody3D.new()
	add_child(body)
	for x in [-3.2, 3.2]:
		_block(body, Vector3(1.6, 7.5, 1.6), stone2, Vector3(x, base + 3.75, 0.0), 0.0)
		_block(body, Vector3(2.0, 0.6, 2.0), stone, Vector3(x, base + 7.8, 0.0), 0.0)
	_block(body, Vector3(8.6, 1.4, 2.0), stone, Vector3(0, base + 7.0, 0.0), 0.0)
	_block(body, Vector3(9.0, 0.5, 5.0), stone2, Vector3(0, base + 0.1, 1.0), 0.0)
	_block(body, Vector3(7.0, 6.5, 1.0), stone2, Vector3(0, base + 3.25, -2.2), 0.0)
	_dark_door(Vector3(0, base + 2.3, -1.6), Vector2(4.6, 4.6))
	# the area's mark: crystals, roots, water spouts or wind banners
	match biome:
		&"forest":
			for i in 6:
				var r := MeshInstance3D.new()
				var c := CylinderMesh.new()
				c.top_radius = 0.25
				c.bottom_radius = 0.45
				c.height = 9.0
				r.mesh = c
				r.material_override = BuildPieces.mat(&"plank_dark")
				r.position = Vector3(-4.2 + i * 1.7, base + 4.0, -0.9)
				r.rotation = Vector3(0.3 * (1 if i % 2 else -1), 0, 0.9 * (1 if i < 3 else -1))
				add_child(r)
		&"highland", &"riverbank", &"meadow":
			for i in 5:
				var sp := MeshInstance3D.new()
				var pm := PrismMesh.new()
				pm.size = Vector3(0.8, 2.4 + i % 2, 0.8)
				sp.mesh = pm
				sp.material_override = accent
				sp.position = Vector3(-3.0 + i * 1.5, base + 8.6, 0)
				add_child(sp)
	# beacon: a column of light over the gate, seen from far away
	var beam := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.6
	bm.bottom_radius = 0.9
	bm.height = 40.0
	beam.mesh = bm
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.albedo_color = Color(theme[2], 0.18)
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.mesh = bm
	beam.material_override = beam_mat
	beam.position = Vector3(0, base + 28.0, 0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	for x in [-2.2, 2.2]:
		var t := Node3D.new()
		add_child(t)
		BuildPieces._flame(t, Vector3(x, base + 3.2, 0.9), 1.0, 2.0, 12.0)
		_fade_lights(t)
	_door_at = Vector3(0, base, 0)

## 4-5: a far realm's gate. 風の環: a 7 m stone ring standing on the ledge, a pale swirl
## turning inside it and a column of pale blue light. (4-6 / 4-7 add the other two.)
var _swirl: Node3D

func _realm_gate(base: float, kind: StringName) -> void:
	if kind == &"city":
		_nameless_gate(base)
		return
	if kind == &"deep":
		_whirl_gate(base)
		return
	var stone := BuildPieces.mat(&"stone")
	var body := StaticBody3D.new()
	add_child(body)
	_block(body, Vector3(5.6, 0.5, 2.6), stone, Vector3(0, base + 0.05, 0), 0.0)
	for x in [-2.9, 2.9]:
		_block(body, Vector3(0.9, 1.4, 1.2), stone, Vector3(x, base + 0.9, 0), 0.0)
	var col: Color = RealmData.MAP_COLORS.get(kind, Color(0.7, 0.9, 1.0))
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 3.05
	tm.outer_radius = 3.5
	tm.rings = 40
	tm.ring_segments = 10
	ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.86, 0.88, 0.9)
	rm.roughness = 0.8
	rm.emission_enabled = true
	rm.emission = col
	rm.emission_energy_multiplier = 0.35
	ring.material_override = rm
	ring.rotation.x = PI * 0.5
	ring.position = Vector3(0, base + 3.85, 0)
	add_child(ring)
	for i in 8: # sky crystals set into the ring
		var a := TAU * i / 8.0
		var sp := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.35, 0.8, 0.35)
		sp.mesh = pm
		var cm := StandardMaterial3D.new()
		cm.albedo_color = col
		cm.emission_enabled = true
		cm.emission = col
		cm.emission_energy_multiplier = 1.6
		sp.material_override = cm
		sp.position = Vector3(cos(a) * 3.55, base + 3.85 + sin(a) * 3.55, 0)
		sp.rotation.z = a - PI * 0.5
		add_child(sp)
	_swirl = Node3D.new()
	_swirl.position = Vector3(0, base + 3.85, 0)
	add_child(_swirl)
	var disk := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 3.05
	dm.bottom_radius = 3.05
	dm.height = 0.04
	dm.radial_segments = 32
	disk.mesh = dm
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(col.lightened(0.3), 0.35)
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	disk.material_override = sm
	disk.rotation.x = PI * 0.5
	disk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_swirl.add_child(disk)
	for k in 3: # swirling arms of light
		var arm := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.8, 0.18, 0.06)
		arm.mesh = bm
		var am := StandardMaterial3D.new()
		am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		am.albedo_color = Color(1, 1, 1, 0.5)
		arm.material_override = am
		arm.rotation.z = TAU * k / 3.0
		arm.position = Vector3(cos(TAU * k / 3.0) * 1.2, sin(TAU * k / 3.0) * 1.2, 0.04)
		arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_swirl.add_child(arm)
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.6
	cyl.bottom_radius = 0.9
	cyl.height = 40.0
	beam.mesh = cyl
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.albedo_color = Color(col, 0.16)
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = beam_mat
	beam.position = Vector3(0, base + 28.0, 0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	_door_at = Vector3(0, base, 0)

## 水底の渦 (4-7): on the riverbed, five flat rings of blue-green light stacked and shrinking,
## turning; bubbles rising from the middle (seen from 60 m).
var _whirl: Array[Node3D] = []

func _whirl_gate(base: float) -> void:
	var col: Color = RealmData.MAP_COLORS[&"deep"]
	var stone := BuildPieces.mat(&"stone")
	var body := StaticBody3D.new()
	add_child(body)
	_block(body, Vector3(7.0, 0.4, 7.0), stone, Vector3(0, base - 0.1, 0), PI * 0.25)
	for i in 5:
		var n := Node3D.new()
		n.position = Vector3(0, base + 0.25 + i * 0.32, 0)
		add_child(n)
		var r := 3.2 - i * 0.55
		var tm := TorusMesh.new()
		tm.inner_radius = r - 0.16
		tm.outer_radius = r
		tm.rings = 40
		tm.ring_segments = 6
		var mi := MeshInstance3D.new()
		mi.mesh = tm
		var m := StandardMaterial3D.new()
		m.albedo_color = col.darkened(0.2)
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 1.2 + i * 0.35
		mi.material_override = m
		mi.scale = Vector3(1.0, 0.5, 1.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
		for k in 3: # a notch on each ring so the turning shows
			var b := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.5, 0.12, 0.2)
			b.mesh = bm
			b.material_override = m
			var a := TAU * k / 3.0 + i
			b.position = Vector3(cos(a) * (r - 0.08), 0.06, sin(a) * (r - 0.08))
			b.rotation.y = -a
			n.add_child(b)
		_whirl.append(n)
	var core := MeshInstance3D.new()
	var cm := SphereMesh.new()
	cm.radius = 0.45
	cm.height = 0.5
	core.mesh = cm
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = col.lightened(0.5)
	core.material_override = glow
	core.position = Vector3(0, base + 0.4, 0)
	add_child(core)
	var bubbles := GPUParticles3D.new()
	bubbles.amount = 40
	bubbles.lifetime = 3.0
	bubbles.visibility_range_end = 60.0
	bubbles.position = Vector3(0, base + 0.5, 0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 1.2
	pm.direction = Vector3.UP
	pm.spread = 12.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3(0, 0.6, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	bubbles.process_material = pm
	var bmesh := SphereMesh.new()
	bmesh.radius = 0.07
	bmesh.height = 0.14
	bmesh.radial_segments = 6
	bmesh.rings = 3
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.albedo_color = Color(0.85, 1.0, 1.0, 0.6)
	bmesh.material = bmat
	bubbles.draw_pass_1 = bmesh
	add_child(bubbles)
	_door_at = Vector3(0, base, 0)

## 名のない門 (4-6): a big plain grey gate with no carving at all, thin mist at its foot and a very
## faint white beam over it.
func _nameless_gate(base: float) -> void:
	var stone := BuildPieces.mat(&"stone")
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.6, 0.6, 0.63)
	grey.roughness = 0.95
	var body := StaticBody3D.new()
	add_child(body)
	for x in [-3.2, 3.2]:
		_block(body, Vector3(1.6, 7.5, 1.6), grey, Vector3(x, base + 3.75, 0.0), 0.0)
	_block(body, Vector3(8.6, 1.4, 2.0), grey, Vector3(0, base + 7.0, 0.0), 0.0)
	_block(body, Vector3(9.0, 0.5, 5.0), stone, Vector3(0, base + 0.1, 1.0), 0.0)
	_block(body, Vector3(7.0, 6.5, 1.0), grey, Vector3(0, base + 3.25, -2.2), 0.0)
	_dark_door(Vector3(0, base + 2.3, -1.6), Vector2(4.6, 4.6))
	var mist := MeshInstance3D.new()
	var mc := CylinderMesh.new()
	mc.top_radius = 6.0
	mc.bottom_radius = 6.0
	mc.height = 3.0
	mc.radial_segments = 32
	mist.mesh = mc
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.albedo_color = Color(0.88, 0.88, 0.95, 0.22)
	mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mist.material_override = mm
	mist.position = Vector3(0, base + 1.5, 0.5)
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mist)
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.6
	cyl.bottom_radius = 0.9
	cyl.height = 40.0
	beam.mesh = cyl
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.albedo_color = Color(1, 1, 1, 0.08)
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bmat
	beam.position = Vector3(0, base + 28.0, 0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	_door_at = Vector3(0, base, 0)

func _process(delta: float) -> void:
	if _swirl and _swirl.is_visible_in_tree():
		_swirl.rotation.z += delta * 0.8
	for i in _whirl.size():
		_whirl[i].rotation.y += delta * (0.4 + i * 0.25) * (1.0 if i % 2 == 0 else -1.0)

## A sheer rock with the door on top. `sheer` = too steep to climb without 根渡り.
## (lowest, highest) ground around a pillar of radius `r`, relative to the site height.
func _ground_span(gen: TerrainGen, p: Vector3, r: float) -> Vector2:
	var lo := 0.0
	var hi := 0.0
	if gen == null:
		return Vector2.ZERO
	for i in 12:
		var a := TAU * i / 12.0
		var at := Transform3D(Basis(Vector3.UP, rotation.y), p) * Vector3(cos(a) * (r + 1.2), 0, sin(a) * (r + 1.2) - 1.0)
		var y := gen.height_at(at.x, at.z) - p.y
		lo = minf(lo, y)
		hi = maxf(hi, y)
	return Vector2(lo, hi)

## A rock column from `bottom` up to `top` (local heights).
func _pillar(top: float, bottom: float, r: float, sheer: bool) -> void:
	var h := top
	var span := top - bottom
	var body := StaticBody3D.new()
	add_child(body)
	var rock := DungeonFloor.stone_material(Color(0.46, 0.44, 0.4), 0.35, 0.95)
	var rng := RandomNumberGenerator.new()
	rng.seed = site["seed"]
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r * (1.08 if sheer else 1.15)
	c.height = top - bottom
	c.radial_segments = 7
	mi.mesh = c
	mi.material_override = rock
	mi.position = Vector3(0, (top + bottom) * 0.5, -1.0)
	add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = top - bottom
	cs.shape = shape
	cs.position = mi.position
	body.add_child(cs)
	# jutting slabs break the silhouette (visual only, flush with the wall so no footholds)
	for i in 7:
		var a := TAU * i / 7.0 + rng.randf() * 0.4
		var slab := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(rng.randf_range(1.6, 2.6), rng.randf_range(span * 0.35, span * 0.75), 1.0)
		slab.mesh = b
		slab.material_override = rock
		slab.position = Vector3(cos(a) * (r - 0.35), bottom + b.size.y * 0.5 + rng.randf_range(0.0, span * 0.2), sin(a) * (r - 0.35) - 1.0)
		slab.rotation.y = -a + PI * 0.5
		add_child(slab)
	if sheer: # hanging roots hint at the way up
		var root_mat := BuildPieces.mat(&"plank_dark")
		for i in 5:
			var a2 := TAU * i / 5.0 + 0.3
			var vine := MeshInstance3D.new()
			var cy := CylinderMesh.new()
			cy.top_radius = 0.12
			cy.bottom_radius = 0.06
			cy.height = h * rng.randf_range(0.5, 0.9)
			vine.mesh = cy
			vine.material_override = root_mat
			vine.position = Vector3(cos(a2) * (r + 0.05), h - cy.height * 0.5, sin(a2) * (r + 0.05) - 1.0)
			add_child(vine)
	body.add_to_group("climbable" if sheer else "ledge")

func _block(body: StaticBody3D, size: Vector3, m: Material, at: Vector3, yaw: float) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = at
	mi.rotation.y = yaw
	add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = at
	cs.rotation.y = yaw
	body.add_child(cs)

func _dark_door(at: Vector3, size: Vector2) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.01, 0.01, 0.015)
	mi.material_override = m
	mi.position = at
	add_child(mi)

func _fade_lights(n: Node) -> void:
	for l in n.find_children("*", "OmniLight3D", true, false):
		(l as OmniLight3D).distance_fade_enabled = true
		(l as OmniLight3D).distance_fade_begin = 50.0
		(l as OmniLight3D).distance_fade_length = 20.0
		(l as OmniLight3D).shadow_enabled = false
