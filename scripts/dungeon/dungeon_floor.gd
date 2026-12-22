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
	&"sky": [Color(0.9, 0.9, 0.92), Color(0.8, 0.82, 0.86), Color(0.6, 0.88, 1.0), Color(0.72, 0.9, 1.0), &"cloud"],
	&"city": [Color(0.46, 0.44, 0.54), Color(0.32, 0.31, 0.4), Color(0.95, 0.78, 0.45), Color(0.78, 0.82, 1.0), &"loom"],
	&"deep": [Color(0.3, 0.42, 0.46), Color(0.2, 0.3, 0.36), Color(0.45, 0.92, 1.0), Color(0.55, 0.9, 1.0), &"coral"],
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
	var sky := is_sky()
	if sky:
		_sky_begin()
	for i in rooms.size():
		if sky:
			_sky_room(i, rooms[i]["cell"], _open_sides(i))
		else:
			_room(i, rooms[i]["cell"], _open_sides(i))
	for l in fl["links"]:
		_corridor(rooms[l.x]["cell"], rooms[l.y]["cell"])
	if sky:
		_sky_end()
		_commit(_walls, sky_marble(theme[0], false))
		_commit(_floors, sky_marble(theme[1], true))
		_commit(_accent, _accent_mat())
		return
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
			&"loom": # the weavers' undercroft: a thread post with spools, a shelf of stone, a glowing thread
				var yaw := _rng.randf() * PI
				_box(_walls, p + Vector3(0, 1.1, 0), Vector3(0.25, 2.2, 0.25), true, yaw)
				for k2 in 3:
					_box(_accent, p + Vector3(0, 0.5 + k2 * 0.6, 0), Vector3(0.5, 0.22, 0.5), false, yaw + k2 * 0.5)
				if _rng.randf() < 0.5:
					_box(_walls, p + Vector3(1.2, 0.9, 0), Vector3(0.5, 1.8, 2.2), true, yaw)
				_box(_accent, p + Vector3(0.6, 2.25, 0), Vector3(1.4, 0.03, 0.03), false, yaw)
			&"coral": # the drowned tower: a branching coral, a cluster of shells, a glowing sea pearl
				var yaw2 := _rng.randf() * PI
				var hc2 := _rng.randf_range(0.8, 1.6)
				_box(_walls, p + Vector3(0, 0.2, 0), Vector3(1.1, 0.4, 0.9), false, yaw2)
				_box(_accent, p + Vector3(0, 0.4 + hc2 * 0.5, 0), Vector3(0.16, hc2, 0.16), false, yaw2)
				for k3 in 3:
					var a3 := yaw2 + k3 * 2.1
					_box(_accent, p + Vector3(cos(a3) * 0.3, 0.5 + hc2 * (0.45 + k3 * 0.12), sin(a3) * 0.3), Vector3(0.1, hc2 * 0.55, 0.1), false, a3)
				if _rng.randf() < 0.45:
					_spike(_accent, p + Vector3(0.9, 0.0, 0.4), 0.3, 0.5)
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
		&"crystal", &"moss", &"cloud", &"loom", &"coral":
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

# --- 風鳴りの空殿 (theme sky): white halls open to the sky ----------------------------------
## The sky theme does not build a cave: white stone halls with windows onto the sky and the
## cloud sea, a skylight in every ceiling, round columns, inlaid floors and streaks of wind.
## The last floor's hall (the guardian's) has no roof and only low parapets, so the camera
## can stand back and see the whole fight. Openings are closed by unseen glass (GLASS_LAYER)
## that holds the hero and monsters but not the camera's spring arm.
const GLASS_LAYER := 8
const SKY_WIN := 6.0 ## window width
const SKY_SILL := 1.2 ## window sill / parapet height
const SKY_HEAD := 5.0 ## window top
const SKY_HOLE := 7.0 ## skylight
const OPEN_PARAPET := 1.3 ## the guardian's hall: wall height
const CLOUD_BELOW := -34.0

var _glass: StaticBody3D
var _cols: Array[Transform3D] = []
var _trim := SurfaceTool.new()

func is_sky() -> bool:
	return theme.size() > 4 and theme[4] == &"cloud"

## True for the room whose hall is open to the sky (the guardian's).
func open_air(i: int) -> bool:
	return is_sky() and kind(i) == &"goal"

func _sky_begin() -> void:
	_glass = StaticBody3D.new()
	_glass.name = "Glass"
	_glass.collision_layer = GLASS_LAYER
	_glass.collision_mask = 0
	add_child(_glass)
	_trim.begin(Mesh.PRIMITIVE_TRIANGLES)

func _glass_box(center: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = center
	_glass.add_child(cs)

## A piece of wall on side `out` running along `along`: `off` along it, `len` long, y0..y1 high.
func _wpiece(c: Vector3, out: Vector3, along: Vector3, off: float, len: float, y0: float, y1: float, solid := true) -> void:
	var size := along * len + (Vector3.ONE - along - Vector3.UP) * WALL + Vector3(0, y1 - y0, 0)
	_box(_walls, c + out + along * off + Vector3(0, (y0 + y1) * 0.5, 0), size, solid)

func _sky_room(i: int, cell: Vector2i, open: Array) -> void:
	var c := Vector3(cell.x * CELL, 0.0, cell.y * CELL)
	var h := ROOM * 0.5
	var full := ROOM + WALL * 2.0
	var air := open_air(i)
	_box(_floors, c + Vector3(0, -0.5, 0), Vector3(full, 1.0, full), true)
	if not air: # the ceiling: a frame round a skylight
		var side := (full - SKY_HOLE) * 0.5
		for s: float in [-1.0, 1.0]:
			_box(_walls, c + Vector3(0, HEIGHT + 0.5, s * (SKY_HOLE + side) * 0.5), Vector3(full, 1.0, side), true)
			_box(_walls, c + Vector3(s * (SKY_HOLE + side) * 0.5, HEIGHT + 0.5, 0), Vector3(side, 1.0, SKY_HOLE), true)
		_glass_box(c + Vector3(0, HEIGHT + 0.5, 0), Vector3(SKY_HOLE, 1.0, SKY_HOLE))
	for d in DIRS:
		var along := Vector3(absf(d.y), 0, absf(d.x))
		var out := Vector3(d.x, 0, d.y) * (h + WALL * 0.5)
		var gap := DOOR if d in open else SKY_WIN
		var seg := (full - gap) * 0.5
		var top := OPEN_PARAPET if air else HEIGHT
		for s: float in [-1.0, 1.0]:
			_wpiece(c, out, along, s * (gap + seg) * 0.5, seg, 0.0, top)
		if air: # low walls, posts by the door, glass above
			for s: float in [-1.0, 1.0]:
				_glass_box(c + out + along * s * (gap + seg) * 0.5 + Vector3(0, (OPEN_PARAPET + HEIGHT + 3.0) * 0.5, 0), along * seg + (Vector3.ONE - along - Vector3.UP) * WALL + Vector3(0, HEIGHT + 3.0 - OPEN_PARAPET, 0))
			if not d in open:
				_glass_box(c + out + Vector3(0, (OPEN_PARAPET + HEIGHT + 3.0) * 0.5, 0), along * gap + (Vector3.ONE - along - Vector3.UP) * WALL + Vector3(0, HEIGHT + 3.0 - OPEN_PARAPET, 0))
			if d in open:
				for s: float in [-1.0, 1.0]:
					_wpiece(c, out, along, s * (DOOR * 0.5 + 0.4), 0.8, 0.0, HEIGHT)
				_wpiece(c, out, along, 0.0, DOOR + 1.6, HEIGHT - 1.0, HEIGHT)
			else:
				_wpiece(c, out, along, 0.0, gap, 0.0, OPEN_PARAPET)
			continue
		if d in open:
			_wpiece(c, out, along, 0.0, DOOR, HEIGHT - 1.0, HEIGHT)
		else: # a window onto the sky
			_wpiece(c, out, along, 0.0, SKY_WIN, 0.0, SKY_SILL)
			_wpiece(c, out, along, 0.0, SKY_WIN, SKY_HEAD, HEIGHT)
			_glass_box(c + out + Vector3(0, (SKY_SILL + SKY_HEAD) * 0.5, 0), along * SKY_WIN + (Vector3.ONE - along - Vector3.UP) * WALL + Vector3(0, SKY_HEAD - SKY_SILL, 0))
			for s: float in [-1.0, 1.0]: # columns framing it
				_column(c + Vector3(d.x, 0, d.y) * (h - 0.7) + along * s * (SKY_WIN * 0.5 + 0.6), HEIGHT if not air else 4.0)
	# round columns in the corners (taller, broken-topped ones round the open hall)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_column(c + Vector3(sx * (h - 1.0), 0, sz * (h - 1.0)), HEIGHT + 1.5 if air else HEIGHT)
	# the floor's inlay: a ring and a cross of pale stone
	for k in 20:
		var a := TAU * k / 20.0
		_box(_trim, c + Vector3(cos(a) * 4.6, 0.01, sin(a) * 4.6), Vector3(1.5, 0.03, 0.22), false, -a + PI * 0.5)
	for s: float in [-1.0, 1.0]:
		_box(_trim, c + Vector3(s * 6.2, 0.01, 0), Vector3(3.0, 0.03, 0.22), false)
		_box(_trim, c + Vector3(0, 0.01, s * 6.2), Vector3(0.22, 0.03, 3.0), false)
	if not air:
		var placed := 0
		for d in DIRS:
			if placed >= 1 or d in open:
				continue
			_torch(c + Vector3(d.x, 0, d.y) * (h - 0.35) + Vector3(0, 2.8, 0) + Vector3(absf(d.y), 0, absf(d.x)) * (SKY_WIN * 0.5 + 1.6), -Vector3(d.x, 0, d.y))
			placed += 1
	_decorate(c, i)
	_wind_streaks(c, i)

## A round white column with a square foot and head (collision: a cylinder).
func _column(at: Vector3, hgt: float) -> void:
	_box(_walls, at + Vector3(0, 0.2, 0), Vector3(1.2, 0.4, 1.2), false)
	if hgt <= HEIGHT:
		_box(_walls, at + Vector3(0, hgt - 0.25, 0), Vector3(1.15, 0.5, 1.15), false)
	_cols.append(Transform3D(Basis().scaled(Vector3(1, hgt - 0.4, 1)), at + Vector3(0, 0.4 + (hgt - 0.4) * 0.5, 0)))
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.45
	shape.height = hgt
	cs.shape = shape
	cs.position = at + Vector3(0, hgt * 0.5, 0)
	_body.add_child(cs)

static var _wind_shader: Shader
static var _wind_mesh: QuadMesh

## Long thin streaks of moving air drifting through the hall.
func _wind_streaks(c: Vector3, i: int) -> void:
	if _wind_shader == null:
		_wind_shader = load("res://shaders/sky_wind.gdshader")
		_wind_mesh = QuadMesh.new()
		_wind_mesh.size = Vector2(7.0, 0.35)
	var m := ShaderMaterial.new()
	m.shader = _wind_shader
	for k in 3:
		var mi := MeshInstance3D.new()
		mi.mesh = _wind_mesh
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = c + Vector3(_rng.randf_range(-4, 4), _rng.randf_range(1.8, 4.8), _rng.randf_range(-4, 4))
		mi.rotation = Vector3(0, _rng.randf() * TAU, _rng.randf_range(-0.12, 0.12))
		mi.set_instance_shader_parameter("phase", _rng.randf() + i * 0.37)
		add_child(mi)

## After the rooms: the columns as one MultiMesh, the inlay, and the cloud sea below.
func _sky_end() -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.42
	cyl.bottom_radius = 0.46
	cyl.height = 1.0
	cyl.radial_segments = 12
	cyl.rings = 1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cyl
	mm.instance_count = _cols.size()
	for k in _cols.size():
		mm.set_instance_transform(k, _cols[k])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Columns"
	mmi.multimesh = mm
	mmi.material_override = sky_marble(theme[0].lightened(0.15), false)
	add_child(mmi)
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color(0.93, 0.88, 0.72)
	tm.roughness = 0.4
	tm.metallic = 0.25
	_commit(_trim, tm)
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = noise
	var sea := MeshInstance3D.new()
	sea.name = "CloudSea"
	var pm := PlaneMesh.new()
	pm.size = Vector2(2400, 2400)
	sea.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/cloud_sea.gdshader")
	sm.set_shader_parameter("noise_tex", tex)
	sm.set_shader_parameter("alpha", 1.0)
	sm.set_shader_parameter("puff", 0.4)
	sea.material_override = sm
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sea.position = Vector3(CELL * 2.0, CLOUD_BELOW, CELL * 2.0)
	add_child(sea)

## White stone for the sky halls: dressed blocks (walls) or square slabs (floors), pale veins.
static func sky_marble(c: Color, slabs: bool) -> StandardMaterial3D:
	var n := 64
	var img := Image.create(n * 2, n * 2, false, Image.FORMAT_RGB8)
	var vein := FastNoiseLite.new()
	vein.noise_type = FastNoiseLite.TYPE_SIMPLEX
	vein.frequency = 0.05
	vein.fractal_octaves = 3
	vein.seed = 4507 if slabs else 4508
	var rows := 4 if slabs else 6
	var cols := 4 if slabs else 3
	for y in n * 2:
		for x in n * 2:
			var cy := float(y) / (n * 2) * rows
			var shift := 0.0 if slabs or int(cy) % 2 == 0 else 0.5
			var cx := float(x) / (n * 2) * cols + shift
			var fy := cy - floorf(cy)
			var fx := cx - floorf(cx)
			var joint := minf(minf(fx, 1.0 - fx) * (n * 2.0 / cols), minf(fy, 1.0 - fy) * (n * 2.0 / rows))
			var k := 0.92 + 0.08 * sin(floorf(cx) * 12.9 + floorf(cy) * 78.2)
			var v := absf(vein.get_noise_2d(x, y))
			var col := c * k
			col = col.lerp(c.darkened(0.25), clampf(0.08 - v, 0.0, 0.08) * 6.0)
			if joint < 1.2:
				col = c.darkened(0.3)
			img.set_pixel(x, y, Color(col, 1.0))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * (0.22 if slabs else 0.3)
	m.roughness = 0.45 if slabs else 0.7
	return m
