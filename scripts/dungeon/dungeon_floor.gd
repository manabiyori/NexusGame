class_name DungeonFloor
extends Node3D
## One floor of a dungeon built from a DungeonLayout: stone rooms and corridors merged into a
## few meshes, one static body, wall torches and themed decoration. Content (monsters, chests,
## stairs) is placed by DungeonRun at room_center().

const CELL := 22.0
const ROOM := 16.0
const HEIGHT := 6.5
const DOOR := 4.0
const WALL := 1.0
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

## Per area: wall, floor, accent (decor), torch light, decor kind.
const THEMES := {
	&"forest": [Color(0.36, 0.33, 0.27), Color(0.24, 0.22, 0.17), Color(0.3, 0.21, 0.13), Color(1.0, 0.7, 0.4), &"roots"],
	&"meadow": [Color(0.62, 0.55, 0.42), Color(0.5, 0.43, 0.32), Color(0.85, 0.75, 0.5), Color(1.0, 0.78, 0.5), &"sand"],
	&"riverbank": [Color(0.32, 0.38, 0.4), Color(0.22, 0.27, 0.29), Color(0.3, 0.55, 0.6), Color(0.6, 0.85, 1.0), &"water"],
	&"highland": [Color(0.42, 0.4, 0.48), Color(0.3, 0.28, 0.36), Color(0.75, 0.55, 1.0), Color(0.8, 0.7, 1.0), &"crystal"],
	&"stone": [Color(0.4, 0.39, 0.37), Color(0.27, 0.26, 0.25), Color(0.35, 0.85, 0.75), Color(1.0, 0.68, 0.38), &"moss"],
	&"sky": [Color(0.7, 0.72, 0.78), Color(0.5, 0.53, 0.6), Color(0.6, 0.88, 1.0), Color(0.72, 0.9, 1.0), &"cloud"],
}

var layout: DungeonLayout
var floor_index := 0
var theme: Array
var _rng := RandomNumberGenerator.new()
var _walls := SurfaceTool.new()
var _floors := SurfaceTool.new()
var _accent := SurfaceTool.new()
var _body: StaticBody3D

func build(p_layout: DungeonLayout, f: int, theme_id: StringName, seed: int) -> void:
	layout = p_layout
	floor_index = f
	theme = THEMES.get(theme_id, THEMES[&"stone"])
	_rng.seed = seed + f * 101
	_body = StaticBody3D.new()
	add_child(_body)
	for st in [_walls, _floors, _accent]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fl: Dictionary = layout.floors[f]
	var rooms: Array = fl["rooms"]
	for i in rooms.size():
		_room(i, rooms[i]["cell"], _open_sides(i))
	for l in fl["links"]:
		_corridor(rooms[l.x]["cell"], rooms[l.y]["cell"])
	_commit(_walls, stone_material(theme[0], 0.5, 0.95))
	_commit(_floors, stone_material(theme[1], 0.7, 0.85))
	_commit(_accent, _accent_mat())

func room_center(i: int) -> Vector3:
	var c: Vector2i = layout.floors[floor_index]["rooms"][i]["cell"]
	return Vector3(c.x * CELL, 0.0, c.y * CELL)

func room_count() -> int:
	return layout.floors[floor_index]["rooms"].size()

func kind(i: int) -> StringName:
	return layout.floors[floor_index]["rooms"][i]["kind"]

## True if the point lies inside some room or corridor (for keeping monsters in).
func contains(p: Vector3) -> bool:
	var local := p - global_position
	for i in room_count():
		var c := room_center(i)
		if absf(local.x - c.x) < ROOM * 0.5 and absf(local.z - c.z) < ROOM * 0.5:
			return true
	return false

func _open_sides(i: int) -> Array:
	var rooms: Array = layout.floors[floor_index]["rooms"]
	var me: Vector2i = rooms[i]["cell"]
	var open := []
	for n in layout.neighbours(floor_index, i):
		open.append(rooms[n]["cell"] - me)
	return open

func _room(i: int, cell: Vector2i, open: Array) -> void:
	var c := Vector3(cell.x * CELL, 0.0, cell.y * CELL)
	var h := ROOM * 0.5
	_box(_floors, c + Vector3(0, -0.5, 0), Vector3(ROOM + WALL * 2.0, 1.0, ROOM + WALL * 2.0), true)
	_box(_walls, c + Vector3(0, HEIGHT + 0.5, 0), Vector3(ROOM + WALL * 2.0, 1.0, ROOM + WALL * 2.0), true)
	for d in DIRS:
		var along := Vector3(absf(d.y), 0, absf(d.x)) # wall runs perpendicular to d
		var out := Vector3(d.x, 0, d.y) * (h + WALL * 0.5)
		if d in open:
			var seg := (ROOM - DOOR) * 0.5
			for s: float in [-1.0, 1.0]:
				var mid := along * s * (DOOR * 0.5 + seg * 0.5)
				_box(_walls, c + out + mid + Vector3(0, HEIGHT * 0.5, 0), _wall_size(along, seg), true)
			# lintel over the doorway
			_box(_walls, c + out + Vector3(0, HEIGHT - 1.0, 0), _wall_size(along, DOOR) * Vector3(1, 0, 1) + Vector3(0, 2.0, 0), true)
		else:
			_box(_walls, c + out + Vector3(0, HEIGHT * 0.5, 0), _wall_size(along, ROOM + WALL * 2.0), true)
	# corner pillars and a band of trim
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(_walls, c + Vector3(sx * (h - 0.5), HEIGHT * 0.5, sz * (h - 0.5)), Vector3(1.2, HEIGHT, 1.2), true)
	# torches on two walls without doors (or beside doors)
	var placed := 0
	for d in DIRS:
		if placed >= 2:
			break
		var along := Vector3(absf(d.y), 0, absf(d.x))
		var at := c + Vector3(d.x, 0, d.y) * (h - 0.35) + along * (DOOR * 0.5 + 1.6 if d in open else 0.0) + Vector3(0, 2.8, 0)
		_torch(at, -Vector3(d.x, 0, d.y))
		placed += 1
	_decorate(c, i)

func _wall_size(along: Vector3, length: float) -> Vector3:
	return Vector3(along.x * length + (1.0 - along.x) * WALL, HEIGHT, along.z * length + (1.0 - along.z) * WALL)

func _corridor(a: Vector2i, b: Vector2i) -> void:
	var ca := Vector3(a.x * CELL, 0, a.y * CELL)
	var cb := Vector3(b.x * CELL, 0, b.y * CELL)
	var mid := (ca + cb) * 0.5
	var d := (cb - ca).normalized()
	var len := CELL - ROOM
	var along := Vector3(absf(d.x), 0, absf(d.z))
	var across := Vector3(absf(d.z), 0, absf(d.x))
	var size_len := along * len + across * DOOR
	_box(_floors, mid + Vector3(0, -0.5, 0), size_len + Vector3(0, 1.0, 0), true)
	_box(_walls, mid + Vector3(0, HEIGHT - 1.5 + 0.5 + 1.0, 0), size_len + Vector3(0, 1.0, 0), true)
	for s in [-1.0, 1.0]:
		_box(_walls, mid + across * s * (DOOR * 0.5 + WALL * 0.5) + Vector3(0, HEIGHT * 0.5, 0),
			along * len + across * WALL + Vector3(0, HEIGHT, 0), true)

func _decorate(c: Vector3, i: int) -> void:
	var k: StringName = theme[4]
	var n := _rng.randi_range(3, 6)
	for j in n:
		var p := c + Vector3(_rng.randf_range(-6.2, 6.2), 0, _rng.randf_range(-6.2, 6.2))
		if Vector2(p.x - c.x, p.z - c.z).length() < 2.6:
			continue # keep the middle free for content
		match k:
			&"crystal":
				var hgt := _rng.randf_range(0.8, 2.4)
				_spike(_accent, p, 0.35 * hgt, hgt)
			&"cloud": # sky crystal on a stone foot, and a fallen block of the old city
				var hc := _rng.randf_range(0.7, 1.8)
				_box(_walls, p + Vector3(0, 0.15, 0), Vector3(0.9, 0.3, 0.9), false, _rng.randf() * PI)
				_spike(_accent, p + Vector3(0, 0.3, 0), 0.28 * hc, hc)
			&"roots":
				# a gnarled root: thick at the wall end, thinning and bending as it creeps out
				var r := _rng.randf_range(0.22, 0.4)
				var ang := _rng.randf() * TAU
				var at := p
				for seg in 4:
					var l := _rng.randf_range(1.0, 1.8)
					var dir := Vector3(cos(ang), 0, sin(ang))
					_box(_accent, at + dir * l * 0.5 + Vector3(0, r * 0.55, 0), Vector3(l + r, r * 2.0, r * 2.0), false, -ang)
					at += dir * l
					ang += _rng.randf_range(-0.6, 0.6)
					r *= 0.72
			&"water":
				_box(_accent, p + Vector3(0, 0.02, 0), Vector3(_rng.randf_range(1.5, 3.5), 0.04, _rng.randf_range(1.5, 3.5)), false)
			&"sand":
				_spike(_accent, p, _rng.randf_range(0.8, 1.6), _rng.randf_range(0.25, 0.5))
			_: # glowing cave mushrooms
				for m in _rng.randi_range(2, 4):
					_spike(_accent, p + Vector3(_rng.randf_range(-0.6, 0.6), 0, _rng.randf_range(-0.6, 0.6)), 0.12, _rng.randf_range(0.25, 0.6))
		if _rng.randf() < 0.35:
			var rock := _rng.randf_range(0.3, 0.7)
			_box(_walls, p + Vector3(0.8, rock * 0.5, 0.4), Vector3(rock, rock, rock * 0.8), true, _rng.randf() * PI)

func _torch(at: Vector3, facing: Vector3) -> void:
	_box(_walls, at - facing * 0.15 + Vector3(0, -0.35, 0), Vector3(0.18, 0.7, 0.18), false)
	var root := Node3D.new()
	add_child(root)
	BuildPieces._flame(root, at, 0.8, 2.4, 14.0)
	for l in root.find_children("*", "OmniLight3D", true, false):
		(l as OmniLight3D).light_color = theme[3]
		(l as OmniLight3D).shadow_enabled = false

## Adds a box (optionally rotated about Y) to a surface; `solid` also adds collision.
func _box(st: SurfaceTool, center: Vector3, size: Vector3, solid: bool, yaw := 0.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	var h := size * 0.5
	var faces := [
		[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT],
	]
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var o := n * h
		var du := u * h
		var dv := v * h
		var quad := [o - du - dv, o - du + dv, o + du + dv, o + du - dv]
		var bn := b * n
		for idx in [0, 2, 1, 0, 3, 2]:
			st.set_normal(bn)
			st.add_vertex(center + b * quad[idx])
	if solid:
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		cs.position = center
		cs.rotation.y = yaw
		_body.add_child(cs)

func _spike(st: SurfaceTool, base: Vector3, r: float, h: float) -> void:
	var tip := base + Vector3(_rng.randf_range(-0.2, 0.2) * r, h, _rng.randf_range(-0.2, 0.2) * r)
	var pts: Array[Vector3] = []
	for k in 5:
		var a := TAU * k / 5.0 + _rng.randf() * 0.3
		pts.append(base + Vector3(cos(a) * r, 0, sin(a) * r))
	for k in 5:
		var a2 := pts[k]
		var b2 := pts[(k + 1) % 5]
		var n := (b2 - a2).cross(tip - a2).normalized()
		for p in [a2, tip, b2]:
			st.set_normal(-n)
			st.add_vertex(p)

func _commit(st: SurfaceTool, m: Material) -> void:
	var mesh := st.commit()
	if mesh.get_surface_count() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	add_child(mi)

static func stone_material(c: Color, freq_scale: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	# cellular noise reads as fitted stone blocks
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.frequency = 0.03
	n.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	n.fractal_type = FastNoiseLite.FRACTAL_NONE
	var edges := FastNoiseLite.new()
	edges.noise_type = FastNoiseLite.TYPE_CELLULAR
	edges.frequency = 0.03
	edges.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	edges.fractal_type = FastNoiseLite.FRACTAL_NONE
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = n
	var g := Gradient.new()
	g.set_color(0, c.darkened(0.3))
	g.set_color(1, c.lightened(0.2))
	tex.color_ramp = g
	m.albedo_texture = tex
	var nm := NoiseTexture2D.new()
	nm.width = 256
	nm.height = 256
	nm.seamless = true
	nm.as_normal_map = true
	nm.bump_strength = 10.0
	nm.noise = edges
	m.normal_enabled = true
	m.normal_texture = nm
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * freq_scale * 0.5
	m.roughness = rough
	return m

func _accent_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var a: Color = theme[2]
	m.albedo_color = a
	m.roughness = 0.6
	match theme[4]:
		&"crystal", &"moss", &"cloud":
			m.emission_enabled = true
			m.emission = a
			m.emission_energy_multiplier = 1.8 if theme[4] == &"moss" else 1.4
		&"water":
			m.albedo_color = Color(a, 0.75)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.metallic = 0.3
			m.roughness = 0.05
			m.emission_enabled = true
			m.emission = a * 0.4
	return m
