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
	if s["big"]:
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
