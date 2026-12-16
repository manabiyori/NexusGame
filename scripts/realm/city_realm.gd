class_name CityRealm
extends Node3D
## 忘却都市 (4-6) as seen and used: the plaza and the four quarters over 忘却の淵, the hall of the
## pillar under the plaza and 編み手の書庫 behind it. Walls, floors and roofs are joined per material
## for each part; forgotten things (ghosts) are outlines until a stele is read, then fade into
## stone and become solid. Runs the city's devices: reading, the fog of forgetting, the basin's
## water and its gate, the turrets, the seal stands, the four-socket door, the pillar, naming and
## the archive. RealmRun owns saving, chests, finds, monsters and the guardian's reward.

const GHOST_SHADER := preload("res://shaders/city_ghost.gdshader")
const FADE_TIME := 1.5
const READ_TIME := 1.0
const FOG_EASE := 2.0

var origin := Vector3.ZERO
var run: RealmRun
var player: Player
var areas := {} ## part id (and &"far", &"ghosts") -> Node3D at the realm origin
var ghosts := {} ## ghost id -> {node, ghost_mi, stone_mi, body, mat, stone_mat, t (−1 forgotten, 0..1 fading, 2 solid)}
var winds: Array = [] ## {x, z, bottom, top} in world space (SkyRealm.wind_lift)
var turrets: Array = []
var stands := {} ## seal -> {root, disc, ring}
var water_y := CityLayout.WATER_TOP
var naming_root: Node3D
var memory_shown := 0.0 ## the fog follows the steles read, easing over 2 s
var _sts := {}
var _bodies := {}
var _spin: Array = [] ## [node, speed]
var _flames: Array = []
var _water: MeshInstance3D
var _drain_t := -1.0
var _gate_slab: Node3D
var _gate_body: StaticBody3D
var _door := {}
var _door_label: Label3D
var _door_inter: Interactable
var _pillar: Node3D
var _pillar_speed := 0.35
var _pillar_want := 0.35
var _hall_door := {}
var _archive_door := {}
var _weave_mat: StandardMaterial3D
var _stele_faces := {}
var _markers := {} ## turret index -> floor marker (K2)
var _reading := false
var _t := 0.0

# --- numbers the tests check -------------------------------------------------------------------

## 6-1: how far the hero sees after reading `n` steles (55 m + 8 m each, 151 m at twelve).
static func view_distance(n: float) -> float:
	return 55.0 + 8.0 * clampf(n, 0.0, 12.0)

static func fog_density(n: float) -> float:
	return lerpf(0.018, 0.006, clampf(n, 0.0, 12.0) / 12.0)

## The basin's water `t` seconds after it starts to drain (6 s to the floor).
static func water_level(t: float) -> float:
	return lerpf(CityLayout.WATER_TOP, CityLayout.WATER_LOW, clampf(t / CityLayout.DRAIN_TIME, 0.0, 1.0))

## Why stele `id` cannot be read ("" when it can).
static func read_problem(id: StringName, studies: Studies) -> String:
	var s := CityLayout.stele(id)
	if s.is_empty():
		return "読めない"
	if studies == null or studies.level(&"archaeo") < int(s["lv"]):
		return "読めない古い文字（考古学 Lv%d）" % s["lv"]
	return ""

# --- building ----------------------------------------------------------------------------------

func build(p_origin: Vector3, p_run: RealmRun) -> void:
	origin = p_origin
	run = p_run
	player = run.player
	global_position = origin
	for id in [&"plaza", &"root", &"wind", &"water", &"crystal", &"hall", &"far", &"ghosts"]:
		var n := Node3D.new()
		n.name = "Part_" + String(id)
		add_child(n)
		areas[id] = n
	_weave_mat = CityParts.mat("weave").duplicate()
	_build_plaza()
	_build_root()
	_build_wind()
	_build_water()
	_build_crystal()
	_build_hall()
	_build_far()
	_commit_all()
	_build_ghosts()
	_place_steles()
	_place_altars()
	_place_finds()
	_place_chests()
	var st := state()
	for id in st["steles"]:
		remember(id, true)
	if &"water" in st["levers"]:
		drain(true)
	if &"door" in st["levers"]:
		_open_door(true)
	if st["archive"]:
		_open_archive(true)
	memory_shown = float(st["steles"].size())
	_apply_fog()
	_update_weave()

func state() -> Dictionary:
	return run.state(&"city")

func _st(area: StringName, m: String) -> SurfaceTool:
	var key := "%s/%s" % [area, m]
	if not _sts.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_sts[key] = st
	return _sts[key]

func _body(area: StringName) -> StaticBody3D:
	if not _bodies.has(area):
		var b := StaticBody3D.new()
		b.name = "Body"
		areas[area].add_child(b)
		_bodies[area] = b
	return _bodies[area]

func _commit_all() -> void:
	for key in _sts:
		var area := StringName(key.get_slice("/", 0))
		var m: String = key.get_slice("/", 1)
		var mesh: ArrayMesh = (_sts[key] as SurfaceTool).commit()
		if mesh.get_surface_count() == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = _weave_mat if m == "weave" else CityParts.mat(m)
		if m in ["weave", "gold"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		areas[area].add_child(mi)
	_sts.clear()

## A triangle, turned so that it faces `n`.
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	if (b - a).cross(c - a).dot(n) < 0.0:
		var t := b
		b = c
		c = t
	for v in [a, b, c]:
		st.set_normal(n)
		st.add_vertex(v)

## A box into `st` (centre, size, basis). `uv`: also the face coordinates the ghost shader needs.
static func box_into(st: SurfaceTool, c: Vector3, size: Vector3, b := Basis(), uv := false) -> void:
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
		var uvs := [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)]
		var span := Vector2((u * size).length(), (v * size).length())
		var bn := (b * n).normalized()
		for idx in [0, 2, 1, 0, 3, 2]:
			st.set_normal(bn)
			if uv:
				st.set_uv(uvs[idx])
				st.set_uv2(span)
			st.add_vertex(c + b * quad[idx])

func _box(area: StringName, m: String, c: Vector3, size: Vector3, solid := true, b := Basis()) -> void:
	box_into(_st(area, m), c, size, b)
	if solid:
		_shape(area, c, size, b)

func _shape(area: StringName, c: Vector3, size: Vector3, b := Basis()) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(b, c)
	_body(area).add_child(cs)

## A round top at `top` (centre of the top face), radius r, height h, joined into the mesh.
func _cyl(area: StringName, m: String, top: Vector3, r: float, h: float, segs := 24, solid := true, bottom_r := -1.0) -> void:
	var st := _st(area, m)
	var rb := r if bottom_r < 0.0 else bottom_r
	for k in segs:
		var a0 := TAU * k / segs
		var a1 := TAU * (k + 1) / segs
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var t0 := top + d0 * r
		var t1 := top + d1 * r
		var b0 := top + d0 * rb - Vector3(0, h, 0)
		var b1 := top + d1 * rb - Vector3(0, h, 0)
		var n := ((d0 + d1) * 0.5).normalized()
		_tri(st, t0, b0, b1, n)
		_tri(st, t0, b1, t1, n)
		_tri(st, top, t0, t1, Vector3.UP)
		if rb > 0.01:
			_tri(st, top - Vector3(0, h, 0), b1, b0, Vector3.DOWN)
	if solid:
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = r
		sh.height = h
		cs.shape = sh
		cs.position = top - Vector3(0, h * 0.5, 0)
		_body(area).add_child(cs)

## A pitched roof over a block: ridge along x (yaw turns it), eaves at `base` (centre).
func _roof(area: StringName, base: Vector3, size: Vector3, yaw := 0.0) -> void:
	var st := _st(area, "roof")
	var b := Basis(Vector3.UP, yaw)
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var p := func(x: float, y: float, z: float) -> Vector3: return base + b * Vector3(x, y, z)
	var r0: Vector3 = p.call(-hx, size.y, 0)
	var r1: Vector3 = p.call(hx, size.y, 0)
	for sz in [-1.0, 1.0]:
		var e0: Vector3 = p.call(-hx, 0, sz * hz)
		var e1: Vector3 = p.call(hx, 0, sz * hz)
		var n := (b * Vector3(0, hz, sz * size.y)).normalized()
		_tri(st, e0, e1, r1, n)
		_tri(st, e0, r1, r0, n)
	for sx in [-1.0, 1.0]:
		_tri(st, p.call(sx * hx, 0, -hz), p.call(sx * hx, 0, hz), p.call(sx * hx, size.y, 0), b * Vector3(sx, 0, 0))

## A house of the city: a block with a gold band, dark windows and a roof.
func _house(area: StringName, at: Vector3, size: Vector3, yaw := 0.0, tall := false) -> void:
	var b := Basis(Vector3.UP, yaw)
	var h := size.y + (4.0 if tall else 0.0)
	_box(area, "wall", at + Vector3(0, h * 0.5, 0), Vector3(size.x, h, size.z), true, b)
	_box(area, "gold", at + Vector3(0, h - 0.2, 0), Vector3(size.x + 0.1, 0.2, size.z + 0.1), false, b)
	_box(area, "dark", at + Vector3(0, 0.3, 0), Vector3(size.x + 0.2, 0.6, size.z + 0.2), false, b)
	for side in [-1.0, 1.0]:
		var k := int(size.x / 2.6)
		for i in k:
			var x := -size.x * 0.5 + (i + 0.5) * size.x / k
			for fl in (2 if tall else 1):
				_box(area, "dark", at + b * Vector3(x, 2.4 + fl * 3.2, side * (size.z * 0.5 + 0.02)), Vector3(0.8, 1.4, 0.08), false, b)
	_roof(area, at + Vector3(0, h, 0), Vector3(size.x + 0.8, size.z * 0.45, size.z + 0.8), yaw)

## An arch over a way in (two posts and a lintel), `yaw` across the way.
func _arch(area: StringName, at: Vector3, width: float, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	for sx in [-1.0, 1.0]:
		_box(area, "wall", at + b * Vector3(sx * (width * 0.5 + 0.7), 4.0, 0), Vector3(1.4, 8.0, 1.4), true, b)
		_box(area, "gold", at + b * Vector3(sx * (width * 0.5 + 0.7), 8.1, 0), Vector3(1.6, 0.2, 1.6), false, b)
	_box(area, "dark", at + Vector3(0, 8.8, 0), Vector3(width + 3.2, 1.2, 1.8), false, b)
	_box(area, "weave", at + b * Vector3(0, 8.8, -0.92), Vector3(width, 0.06, 0.04), false, b)
	_box(area, "weave", at + b * Vector3(0, 8.8, 0.92), Vector3(width, 0.06, 0.04), false, b)

## Stone tapering down into the mist under a part (looks, no body).
func _underside(area: StringName, top: Vector3, half: Vector2) -> void:
	var st := _st(area, "dark")
	var depth := 30.0
	var bot := top - Vector3(0, depth, 0)
	var corners := [Vector3(-half.x, 0, -half.y), Vector3(half.x, 0, -half.y), Vector3(half.x, 0, half.y), Vector3(-half.x, 0, half.y)]
	for i in 4:
		var a: Vector3 = top + corners[i]
		var b2: Vector3 = top + corners[(i + 1) % 4]
		var n: Vector3 = ((corners[i] + corners[(i + 1) % 4]) * 0.5).normalized() + Vector3(0, -0.4, 0)
		_tri(st, a, b2, bot + (corners[i] + corners[(i + 1) % 4]) * 0.08, n.normalized())
		_tri(st, a, bot + (corners[i] + corners[(i + 1) % 4]) * 0.08, bot, n.normalized())

## A gold curb around a square top (looks only), with gaps where the streets come in.
func _curb(area: StringName, top: Vector3, half: Vector2, gaps: Array) -> void:
	for side in 4:
		var along_x := side < 2
		var sgn := -1.0 if side % 2 == 0 else 1.0
		var n := int((half.x if along_x else half.y) * 2.0 / 4.0)
		for i in n:
			var t := -1.0 + (i + 0.5) * 2.0 / n
			var p := top + (Vector3(t * half.x, 0.06, sgn * (half.y - 0.25)) if along_x else Vector3(sgn * (half.x - 0.25), 0.06, t * half.y))
			if gaps.any(func(g): return Vector2(p.x - g.x, p.z - g.z).length() < 6.0):
				continue
			_box(area, "gold", p, Vector3(3.2, 0.14, 0.4) if along_x else Vector3(0.4, 0.14, 3.2), false)

# --- the plaza ---------------------------------------------------------------------------------

func _build_plaza() -> void:
	var a := &"plaza"
	_cyl(a, "floor", Vector3.ZERO, CityLayout.PLAZA_R, 4.0, 48)
	_cyl(a, "dark", Vector3(0, -4, 0), CityLayout.PLAZA_R, 36.0, 24, false, 7.0)
	for k in 40: # the gold curb, open where the streets come in
		var ang := TAU * k / 40.0
		if absf(wrapf(ang, -PI * 0.25, PI * 0.25)) < 0.2:
			continue
		_box(a, "gold", Vector3(cos(ang), 0, sin(ang)) * (CityLayout.PLAZA_R - 0.4) + Vector3(0, 0.07, 0), Vector3(0.4, 0.14, 4.0), false, Basis(Vector3.UP, -ang))
	for ring in [8.5, 15.0, 21.0]: # the weave on the floor (glows as the city remembers)
		var segs := int(ring * 3.0)
		for k in segs:
			var ang := TAU * (k + 0.5) / segs
			_box(a, "weave", Vector3(cos(ang), 0.02, sin(ang)) * ring, Vector3(0.08, 0.03, TAU * ring / segs * 0.92), false, Basis(Vector3.UP, -ang))
	for k in 12: # spokes between the rings
		var ang := TAU * k / 12.0 + PI / 12.0
		var mid := (8.5 + 21.0) * 0.5
		_box(a, "weave", Vector3(cos(ang), 0.02, sin(ang)) * mid, Vector3(21.0 - 8.5, 0.03, 0.08), false, Basis(Vector3.UP, -ang))
	# the colonnade: columns and lintels, open toward the four streets and the way out
	var cols := []
	for k in 24:
		var ang := TAU * k / 24.0
		cols.append([ang, absf(wrapf(ang, -PI * 0.25, PI * 0.25)) < 0.3])
	for k in cols.size():
		if cols[k][1]:
			continue
		var ang: float = cols[k][0]
		var p := Vector3(cos(ang), 0, sin(ang)) * 23.5
		_cyl(a, "wall", p + Vector3(0, 7.0, 0), 0.55, 7.0, 10)
		_box(a, "gold", p + Vector3(0, 7.1, 0), Vector3(1.4, 0.25, 1.4), false)
		_box(a, "dark", p + Vector3(0, 0.25, 0), Vector3(1.5, 0.5, 1.5), false)
		var nk := (k + 1) % cols.size()
		if not cols[nk][1]:
			var q := Vector3(cos(cols[nk][0]), 0, sin(cols[nk][0])) * 23.5
			var mid := (p + q) * 0.5 + Vector3(0, 7.7, 0)
			_box(a, "dark", mid, Vector3(0.9, 0.9, p.distance_to(q) + 1.0), false, Basis.looking_at(q - p, Vector3.UP))
	for d in [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]:
		_arch(a, d * 24.8, 8.0, atan2(d.x, d.z)) # its pillars either side of the street
	# benches and planters among the columns
	for k in 6:
		var ang := TAU * k / 6.0 + 0.5
		var p := Vector3(cos(ang), 0, sin(ang)) * 18.0
		_box(a, "dark", p + Vector3(0, 0.25, 0), Vector3(2.6, 0.5, 0.8), true, Basis(Vector3.UP, -ang + PI * 0.5))
	# the great stele, the four-socket door, the bonfire and the way out
	_door = CityParts.door4()
	_door["root"].position = CityLayout.DOOR4
	areas[a].add_child(_door["root"])
	_door_label = Label3D.new()
	_door_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_door_label.font_size = 56
	_door_label.pixel_size = 0.01
	_door_label.modulate = Color(1.0, 0.92, 0.7)
	_door_label.outline_size = 10
	_door_label.position = CityLayout.DOOR4 + Vector3(0, 3.2, 0)
	_door_label.no_depth_test = false
	areas[a].add_child(_door_label)
	_door_inter = Interactable.make("四つ穴の扉を調べる", 4.6, _use_door)
	_door_inter.position = CityLayout.DOOR4 + Vector3(0, 1.0, 0)
	areas[a].add_child(_door_inter)
	_refresh_door()
	var fire := CityParts.bonfire()
	fire["root"].position = CityLayout.BONFIRE
	areas[a].add_child(fire["root"])
	_flames = fire["flames"]
	var rest := Interactable.make("休む（篝火）", 3.2, func(): run._rest(&"plaza"))
	rest.position = CityLayout.BONFIRE + Vector3(0, 1.0, 0)
	areas[a].add_child(rest)
	_light(a, CityLayout.BONFIRE + Vector3(0, 3.0, 0), Color(1.0, 0.7, 0.4), 3.2, 26.0)
	_exit_gate(a, CityLayout.EXIT_GATE, PI * 1.15)

func _exit_gate(area: StringName, at: Vector3, yaw: float) -> void:
	var gate := SkyParts.exit_gate()
	gate.position = at
	gate.rotation.y = yaw
	areas[area].add_child(gate)
	var out := Interactable.make("外へ出る", 2.6, func(): run.leave())
	out.position = Vector3(0, 1.0, 0.6)
	gate.add_child(out)

func _light(area: StringName, at: Vector3, col: Color, energy: float, rng: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 90.0
	l.distance_fade_length = 20.0
	areas[area].add_child(l)
	return l

# --- 根の区 --------------------------------------------------------------------------------------

func _build_root() -> void:
	var a := &"root"
	var c := Vector3(0, 2, -95)
	_box(a, "floor", c - Vector3(0, 3, 0), Vector3(56, 6, 56))
	_underside(a, c - Vector3(0, 6, 0), Vector2(28, 28))
	_curb(a, c, Vector2(28, 28), [Vector3(0, 2, -67)])
	_arch(a, Vector3(0, 2, -68.5), 8.0, 0.0)
	# the root tower: 14 m of sheer stone wrapped in roots (根渡り climbs it)
	_box(a, "wall", Vector3(0, 9, -103), Vector3(12, 14, 12))
	_box(a, "dark", Vector3(0, 2.6, -103), Vector3(12.3, 1.2, 12.3), false)
	_box(a, "gold", Vector3(0, 15.9, -103), Vector3(12.05, 0.2, 12.05), false)
	_roots(a, Vector3(0, 2, -103), 6.0, 14.0, 13)
	# the root pillar (a chest on top for climbers) and the little tower of R2
	_box(a, "wall", Vector3(-16, 8, -104), Vector3(4, 12, 4))
	_roots(a, Vector3(-16, 2, -104), 2.0, 12.0, 7)
	_box(a, "gold", Vector3(-16, 13.9, -104), Vector3(4.05, 0.2, 4.05), false)
	_box(a, "wall", Vector3(17, 6, -115), Vector3(5, 8, 5))
	_box(a, "gold", Vector3(17, 9.9, -115), Vector3(5.05, 0.2, 5.05), false)
	_roots(a, Vector3(17, 2, -115), 2.5, 8.0, 5)
	for z in [-77.0, -90.0, -118.0]:
		_house(a, Vector3(-22.5, 2, z), Vector3(9, 6, 7), PI * 0.5, z < -100.0)
	for z in [-78.0, -92.0, -104.0]:
		_house(a, Vector3(23, 2, z), Vector3(9, 6, 7), PI * 0.5, z == -92.0)
	_light(a, Vector3(0, 19.0, -107), CityLayout.altar(&"root")["light"], 2.4, 16.0)

## Roots climbing the faces of a square block (centre of its foot `foot`, half width `half`).
func _roots(area: StringName, foot: Vector3, half: float, h: float, n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(foot.x * 31.0 + foot.z * 7.0)
	for i in n:
		var side := i % 4
		var d: Vector3 = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)][side]
		var along := Vector3(d.z, 0, d.x)
		var off := rng.randf_range(-half * 0.8, half * 0.8)
		var x := off
		var y := 0.0
		var r := rng.randf_range(0.25, 0.4)
		while y < h - 0.5:
			var len := rng.randf_range(1.6, 3.0)
			var lean := rng.randf_range(-0.5, 0.5)
			var p0: Vector3 = foot + d * (half + r * 0.6) + along * x + Vector3(0, y, 0)
			var p1: Vector3 = p0 + Vector3(0, len, 0) + along * lean
			_box(area, "root", (p0 + p1) * 0.5, Vector3(r * 2.0, (p1 - p0).length(), r * 2.0), false, Basis.looking_at(d, (p1 - p0).normalized()))
			y += len
			x += lean
			r *= 0.85

# --- 風の区 --------------------------------------------------------------------------------------

func _build_wind() -> void:
	var a := &"wind"
	for p in CityLayout.PILLARS:
		var at: Vector3 = p["at"]
		if p.has("box"):
			var bx: Vector2 = p["box"]
			_box(a, "floor", at - Vector3(0, 3, 0), Vector3(bx.x, 6, bx.y))
			_underside(a, at - Vector3(0, 6, 0), bx * 0.5)
			_curb(a, at, bx * 0.5, [Vector3(66, 0, 0)])
		else:
			_cyl(a, "floor", at, p["r"], 3.0, 24)
			_cyl(a, "dark", at - Vector3(0, 3, 0), p["r"], 34.0, 12, false, 1.4)
			for k in 12: # a gold rim
				var ang := TAU * (k + 0.5) / 12.0
				_box(a, "gold", at + Vector3(cos(ang), 0, sin(ang)) * (p["r"] - 0.3) + Vector3(0, 0.07, 0), Vector3(0.35, 0.14, 2.6), false, Basis(Vector3.UP, -ang))
	var t: Vector3 = CityLayout.TERRACE["at"]
	var ts: Vector2 = CityLayout.TERRACE["size"]
	_box(a, "floor", t - Vector3(0, 2, 0), Vector3(ts.x, 4, ts.y))
	_underside(a, t - Vector3(0, 4, 0), ts * 0.5)
	_curb(a, t, ts * 0.5, [Vector3(94, 18, -28)])
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			if sx < 0.0 and sz > 0.0:
				continue
			var cp := t + Vector3(sx * (ts.x * 0.5 - 0.7), 0, sz * (ts.y * 0.5 - 0.7))
			_cyl(a, "wall", cp + Vector3(0, 2.6, 0), 0.4, 2.6, 8)
			_box(a, "gold", cp + Vector3(0, 2.7, 0), Vector3(1.0, 0.2, 1.0), false)
	_arch(a, Vector3(67.5, 0, 0), 8.0, PI * 0.5)
	_light(a, t + Vector3(0, 3.0, -3.0), CityLayout.altar(&"wind")["light"], 2.4, 16.0)
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.albedo_color = Color(0.8, 0.9, 1.0, 0.1)
	wm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rib := StandardMaterial3D.new()
	rib.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rib.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rib.albedo_color = Color(0.85, 0.95, 1.0, 0.4)
	rib.cull_mode = BaseMaterial3D.CULL_DISABLED
	for w in CityLayout.WINDS:
		var base: Vector3 = CityLayout.pillar(w["on"])["at"]
		var bottom := base.y
		var h: float = w["top"] - bottom
		winds.append({"x": origin.x + w["x"], "z": origin.z + w["z"], "bottom": origin.y + bottom, "top": origin.y + w["top"]})
		var col := CityParts.cyl(areas[a], SkyLayout.WIND_RADIUS, SkyLayout.WIND_RADIUS, h, wm, Vector3(w["x"], bottom + h * 0.5, w["z"]), 20)
		col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sp := MeshInstance3D.new()
		sp.mesh = SkyRealm._spiral_mesh(h)
		sp.material_override = rib
		sp.position = Vector3(w["x"], bottom, w["z"])
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		areas[a].add_child(sp)
		_spin.append([sp, 1.4])
		# the vent: a ring of dark stone with gold teeth
		_cyl(a, "dark", Vector3(w["x"], bottom + 0.15, w["z"]), SkyLayout.WIND_RADIUS * 0.8, 0.3, 16, false)

## Lift (m/s up) from the wind quarter's vents at `p` (world), 0 outside them.
func lift_at(p: Vector3) -> float:
	for w in winds:
		var l := SkyRealm.wind_lift(p, w)
		if l > 0.0:
			return l
	return 0.0

# --- 水の区 --------------------------------------------------------------------------------------

func _build_water() -> void:
	var a := &"water"
	var y := -1.0
	var bot := -11.0
	var hh := y - bot
	var cy := (y + bot) * 0.5
	_box(a, "floor", Vector3(-20, cy, 95), Vector3(16, hh, 56))
	_box(a, "floor", Vector3(0, cy, 75), Vector3(24, hh, 16))
	_box(a, "floor", Vector3(0, cy, 115), Vector3(24, hh, 16))
	_box(a, "floor", Vector3(14.5, cy, 95), Vector3(5, hh, 56))
	_box(a, "floor", Vector3(25.5, cy, 95), Vector3(5, hh, 56))
	_box(a, "floor", Vector3(20, cy, 68.5), Vector3(6, hh, 3))
	_box(a, "floor", Vector3(20, cy, 121.5), Vector3(6, hh, 3))
	var cf := CityLayout.CANAL_FLOOR
	_box(a, "dark", Vector3(20, (cf + bot) * 0.5, 95), Vector3(6, cf - bot, 50))
	_box(a, "floor", Vector3(0, CityLayout.BASIN_FLOOR - 1.0, 95), Vector3(24, 2, 24))
	_underside(a, Vector3(0, bot, 95), Vector2(28, 28))
	_curb(a, Vector3(0, y, 95), Vector2(28, 28), [Vector3(0, y, 67)])
	_arch(a, Vector3(0, y, 68.5), 8.0, 0.0)
	# a ramp down into the dry canal at its north end; a stair out of the basin along its west wall
	_slab_solid(a, "floor", Vector3(20, y, 70.2), Vector3(20, cf, 76.5), 6.0)
	_slab_solid(a, "floor", Vector3(-10.5, CityLayout.BASIN_FLOOR, 101.5), Vector3(-10.5, y, 85.5), 3.0)
	for i in 10: # the basin's rim of gold and the weave along its walls
		var z := 84.2 + i * 2.4
		_box(a, "weave", Vector3(-11.97, -4.0, z), Vector3(0.04, 0.06, 1.8), false)
		_box(a, "weave", Vector3(11.97, -4.0, z), Vector3(0.04, 0.06, 1.8), false)
	_box(a, "gold", Vector3(0, y + 0.06, 82.8), Vector3(24.4, 0.12, 0.4), false)
	_box(a, "gold", Vector3(0, y + 0.06, 107.2), Vector3(24.4, 0.12, 0.4), false)
	_box(a, "gold", Vector3(-12.2, y + 0.06, 95), Vector3(0.4, 0.12, 24.4), false)
	_box(a, "gold", Vector3(12.2, y + 0.06, 95), Vector3(0.4, 0.12, 24.4), false)
	# the chamber of the altar behind the water gate
	var g := Vector3(0, y, 116)
	_box(a, "wall", Vector3(-5, y + 3.5, 110.5), Vector3(6, 7, 1))
	_box(a, "wall", Vector3(5, y + 3.5, 110.5), Vector3(6, 7, 1))
	_box(a, "wall", Vector3(0, y + 6.0, 110.5), Vector3(4, 2, 1))
	_box(a, "wall", Vector3(0, y + 3.5, 122.5), Vector3(16, 7, 1))
	_box(a, "wall", Vector3(-8.5, y + 3.5, 116.5), Vector3(1, 7, 13))
	_box(a, "wall", Vector3(8.5, y + 3.5, 116.5), Vector3(1, 7, 13))
	_box(a, "dark", Vector3(0, y + 7.3, 116.5), Vector3(18, 0.6, 14))
	_roof(a, Vector3(0, y + 7.6, 116.5), Vector3(18.5, 3.5, 14.5), PI * 0.5)
	_box(a, "gold", Vector3(0, y + 5.1, 109.9), Vector3(4.4, 0.2, 0.2), false)
	_light(a, g + Vector3(0, 4.0, 2.0), CityLayout.altar(&"water")["light"], 2.2, 14.0)
	_gate_slab = Node3D.new()
	_gate_slab.position = Vector3(0, y, 110.5)
	areas[a].add_child(_gate_slab)
	CityParts.box(_gate_slab, Vector3(3.9, 5.0, 0.5), CityParts.mat("dark"), Vector3(0, 2.5, 0))
	for i in 3:
		CityParts.box(_gate_slab, Vector3(0.12, 4.6, 0.08), CityParts.mat("gold"), Vector3(-1.2 + i * 1.2, 2.5, -0.3))
	_gate_body = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(4.0, 5.0, 0.6)
	cs.shape = bs
	cs.position = Vector3(0, 2.5, 0)
	_gate_body.add_child(cs)
	_gate_slab.add_child(_gate_body)
	# the water and the valve at the bottom
	_water = MeshInstance3D.new()
	var q := BoxMesh.new()
	q.size = Vector3(23.9, 0.1, 23.9)
	_water.mesh = q
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.25, 0.42, 0.6, 0.62)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.roughness = 0.05
	wm.metallic = 0.2
	wm.emission_enabled = true
	wm.emission = Color(0.2, 0.35, 0.55)
	wm.emission_energy_multiplier = 0.3
	wm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_water.material_override = wm
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water.position = Vector3(0, CityLayout.WATER_TOP, 95)
	areas[a].add_child(_water)
	var v := CityParts.valve()
	v["root"].position = Vector3(4, CityLayout.BASIN_FLOOR, 98)
	areas[a].add_child(v["root"])
	var vi := Interactable.make("弁を回す", 2.4, func():
		if _drain_t < 0.0 and not &"water" in state()["levers"]:
			var tw := create_tween()
			tw.tween_property(v["wheel"], "rotation:y", v["wheel"].rotation.y + TAU, 1.2)
		_pull_water("弁を回した"))
	vi.position = Vector3(0, 1.3, 0)
	v["root"].add_child(vi)
	for z in [72.0, 86.0, 100.0]:
		_house(a, Vector3(25.5, y, z), Vector3(9, 6, 4.5), PI * 0.5, z == 86.0)
	for z in [101.0, 114.0]:
		_house(a, Vector3(-23, y, z), Vector3(9, 6, 9), PI * 0.5, z == 114.0)
	# the gate of 忘れ路の地下, at the canal's south end
	var dg := CityParts.dungeon_gate()
	var groot: Node3D = dg["root"]
	groot.position = CityLayout.DUNGEON_GATE
	areas[a].add_child(groot)
	var gi := Interactable.make("入る：" + DungeonSites.CITY_NAME, 3.0, func():
		run.world.dungeons.enter_city(groot.to_global(Vector3(0, 0.3, -4.0))))
	gi.position = dg["door"]
	groot.add_child(gi)

## A solid slab (stairs, ramps) whose top runs from a to b.
func _slab_solid(area: StringName, m: String, a: Vector3, b: Vector3, w: float, t := 1.0) -> void:
	var x := slab_xform(a, b, w, t)
	_box(area, m, x.origin, Vector3(w, t, a.distance_to(b)), true, x.basis)

## The centre and basis of a slab whose top runs from a to b.
static func slab_xform(a: Vector3, b: Vector3, w: float, t: float) -> Transform3D:
	var fwd := (b - a).normalized()
	var side := Vector3.UP.cross(fwd).normalized()
	if side.length() < 0.5:
		side = Vector3.RIGHT
	var up := fwd.cross(side).normalized()
	var basis := Basis(side, up, fwd)
	return Transform3D(basis, (a + b) * 0.5 - up * t * 0.5)

func _pull_water(what: String) -> void:
	if &"water" in state()["levers"] or _drain_t >= 0.0:
		run._toast("水はもう引いている")
		return
	run.progress.add_to(&"city", "levers", &"water")
	drain(false)
	run.world.combat_hud.banner("水が引いていく", "%s。水門が開いた" % what, Color(0.6, 0.85, 1.0), 3.5)
	run.world.save_game()

## Drains the basin (over 6 s) and opens the water gate.
func drain(instant: bool) -> void:
	if instant:
		_drain_t = CityLayout.DRAIN_TIME
		water_y = CityLayout.WATER_LOW
		_water.visible = false
		_gate_slab.position.y = -6.0
		_gate_body.process_mode = Node.PROCESS_MODE_DISABLED
		if _gate_body.get_parent():
			_gate_body.get_parent().remove_child(_gate_body)
		return
	_drain_t = 0.0
	var tw := create_tween()
	tw.tween_property(_gate_slab, "position:y", -6.0, 3.0).set_delay(1.5)
	tw.tween_callback(func():
		if _gate_body.get_parent():
			_gate_body.get_parent().remove_child(_gate_body))

# --- 結の区 --------------------------------------------------------------------------------------

func _build_crystal() -> void:
	var a := &"crystal"
	for g in CityLayout.GROUND:
		if g["at"].x > -60.0:
			continue
		_box(a, "floor", g["at"] - Vector3(0, g["t"] * 0.5, 0), Vector3(g["size"].x, g["t"], g["size"].y))
	_underside(a, Vector3(-95, -6, 0), Vector2(28, 28))
	_curb(a, Vector3(-95, 0, 0), Vector2(28, 28), [Vector3(-67, 0, 0), Vector3(-67, 0, -21)])
	_arch(a, Vector3(-68.5, 0, 0), 8.0, PI * 0.5)
	var wall := func(x0: float, z0: float, x1: float, z1: float, h: float) -> void:
		_box(a, "wall", Vector3((x0 + x1) * 0.5, h * 0.5, (z0 + z1) * 0.5), Vector3(maxf(x1 - x0, 1.0), h, maxf(z1 - z0, 1.0)))
	# the entry court
	wall.call(-78.0, 20.0, -67.0, 21.0, 6.0)
	wall.call(-78.0, -15.0, -70.0, -14.0, 6.0)
	wall.call(-79.0, -14.0, -78.0, 10.0, 6.0)
	wall.call(-79.0, 16.0, -78.0, 21.0, 6.0)
	# the corridors: walls and a roof each
	for c in CityLayout.CORRIDORS:
		var r: Rect2 = c["rect"]
		if c["along"] == &"x":
			wall.call(r.position.x, r.position.y - 1.0, r.end.x, r.position.y, 5.0)
			wall.call(r.position.x, r.end.y, r.end.x, r.end.y + 1.0, 5.0)
		else:
			wall.call(r.position.x - 1.0, r.position.y, r.position.x, r.end.y, 5.0)
			wall.call(r.end.x, r.position.y, r.end.x + 1.0, r.end.y, 5.0)
		_box(a, "dark", Vector3(r.get_center().x, 5.3, r.get_center().y), Vector3(r.size.x + 2.4, 0.6, r.size.y + 2.4))
		for k in int(maxf(r.size.x, r.size.y) / 4.0): # weave on the corridor floor
			var t := (k + 0.5) / int(maxf(r.size.x, r.size.y) / 4.0)
			var p := Vector3(r.position.x + r.size.x * t, 0.02, r.get_center().y) if c["along"] == &"x" else Vector3(r.get_center().x, 0.02, r.position.y + r.size.y * t)
			_box(a, "weave", p, Vector3(0.08, 0.03, 4.0) if c["along"] == &"x" else Vector3(4.0, 0.03, 0.08), false)
	# court 1 (x −112..−102, z 4..20) and court 2 (x −114..−100, z −27..−16), with a pillar each
	wall.call(-113.0, 20.0, -101.0, 21.0, 7.0)
	wall.call(-113.0, 4.0, -112.0, 20.0, 7.0)
	wall.call(-113.0, 3.0, -110.0, 4.0, 7.0)
	wall.call(-104.0, 3.0, -101.0, 4.0, 7.0)
	wall.call(-102.0, 4.0, -101.0, 10.0, 7.0)
	wall.call(-102.0, 16.0, -101.0, 20.0, 7.0)
	wall.call(-115.0, -16.0, -110.0, -15.0, 7.0)
	wall.call(-104.0, -16.0, -99.0, -15.0, 7.0)
	wall.call(-115.0, -28.0, -114.0, -16.0, 7.0)
	wall.call(-115.0, -29.0, -99.0, -28.0, 7.0)
	wall.call(-100.0, -28.0, -99.0, -24.0, 7.0)
	wall.call(-100.0, -18.0, -99.0, -16.0, 7.0)
	for p in [Vector3(-107, 0, 15), Vector3(-106, 0, -19.5)]:
		_cyl(a, "wall", p + Vector3(0, 7.5, 0), 1.1, 7.5, 12)
		_box(a, "gold", p + Vector3(0, 7.6, 0), Vector3(2.6, 0.3, 2.6), false)
		_box(a, "dark", p + Vector3(0, 8.0, 0), Vector3(5.0, 0.4, 5.0), false)
	# the altar room (x −80..−70, z −27..−15): from the third corridor, or by the side way (K1)
	wall.call(-80.0, -16.0, -70.0, -15.0, 6.0)
	wall.call(-81.0, -28.0, -69.0, -27.0, 6.0)
	wall.call(-81.0, -27.0, -80.0, -24.0, 6.0)
	wall.call(-81.0, -18.0, -80.0, -15.0, 6.0)
	wall.call(-70.0, -27.0, -69.0, -26.0, 6.0)
	wall.call(-70.0, -23.0, -69.0, -15.0, 6.0)
	_box(a, "dark", Vector3(-75, 6.3, -21.5), Vector3(12.4, 0.6, 14.4))
	_roof(a, Vector3(-75, 6.6, -21.5), Vector3(12.8, 3.0, 14.8), PI * 0.5)
	_light(a, Vector3(-75, 4.0, -22), CityLayout.altar(&"crystal")["light"], 2.2, 12.0)
	# the great hall between the corridors (closed) and houses around the edges
	_house(a, Vector3(-90.5, 0, -3), Vector3(22, 7, 19), 0.0, true)
	for p in [Vector3(-118.5, 0, -6), Vector3(-118.5, 0, 9), Vector3(-96, 0, 24.5), Vector3(-84, 0, 24.5), Vector3(-119, 0, 24.5)]:
		_house(a, p, Vector3(8, 6, 6), PI * 0.5 if p.x < -115.0 else 0.0, p.z > 20.0 and p.x > -100.0)
	# turrets (and their glow on the floor, shown once K2 is read)
	for i in CityLayout.TURRETS.size():
		var t: Dictionary = CityLayout.TURRETS[i]
		var tu := CityTurret.new()
		tu.position = t["at"]
		tu.player = player
		tu.origin = origin
		tu.phase = t["phase"]
		for c in CityLayout.CORRIDORS:
			if c["id"] == t["corridor"]:
				tu.corridor = c["rect"]
		areas[a].add_child(tu)
		tu.build()
		var mk := CityParts.cyl(areas[a], 1.0, 1.0, 0.04, CityParts.mat("glow"), Vector3(t["at"].x, 0.03, t["at"].z), 16)
		mk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mk.visible = false
		_markers[i] = mk
		turrets.append(tu)

# --- 柱の間 and 編み手の書庫 -------------------------------------------------------------------------

func _build_hall() -> void:
	var a := &"hall"
	var y := CityLayout.HALL_Y
	var hh := CityLayout.HALL_HALF
	var top := CityLayout.HALL_TOP
	var h := top - y
	_box(a, "floor", Vector3(0, y - 1, 0), Vector3(hh * 2, 2, hh * 2))
	_box(a, "dark", Vector3(0, top + 0.5, 0), Vector3(hh * 2 + 2, 1, hh * 2 + 2))
	_box(a, "wall", Vector3(hh + 0.5, y + h * 0.5, 0), Vector3(1, h, hh * 2 + 2))
	_box(a, "wall", Vector3(-hh - 0.5, y + h * 0.5, 0), Vector3(1, h, hh * 2 + 2))
	for sz in [-1.0, 1.0]: # north and south walls, each with a doorway 4 wide and 4.5 high
		_box(a, "wall", Vector3(-(hh + 2) * 0.5, y + h * 0.5, sz * (hh + 0.5)), Vector3(hh - 2, h, 1))
		_box(a, "wall", Vector3((hh + 2) * 0.5, y + h * 0.5, sz * (hh + 0.5)), Vector3(hh - 2, h, 1))
		_box(a, "wall", Vector3(0, y + 4.5 + (h - 4.5) * 0.5, sz * (hh + 0.5)), Vector3(4, h - 4.5, 1))
		_box(a, "gold", Vector3(0, y + 4.6, sz * (hh + 0.02)), Vector3(4.4, 0.2, 0.2), false)
	_box(a, "dark", Vector3(0, y + 2.25, hh + 2.0), Vector3(4, 4.5, 1)) # behind the stairs door
	for i in 6: # columns along the east and west walls
		var z := -hh + 3.0 + i * (hh * 2 - 6.0) / 5.0
		for sx in [-1.0, 1.0]:
			_box(a, "dark", Vector3(sx * (hh - 0.6), y + h * 0.5, z), Vector3(1.2, h, 1.2))
			_box(a, "gold", Vector3(sx * (hh - 0.6), top - 0.6, z), Vector3(1.5, 0.25, 1.5), false)
	for ring in [6.0, 10.0, 14.0]:
		var segs := int(ring * 3.0)
		for k in segs:
			var ang := TAU * (k + 0.5) / segs
			_box(a, "weave", Vector3(cos(ang) * ring, y + 0.02, sin(ang) * ring), Vector3(0.08, 0.03, TAU * ring / segs * 0.9), false, Basis(Vector3.UP, -ang))
	# the wind pillar: stone, gold bands, and eight vanes turning round it
	_cyl(a, "wall", Vector3(0, top, 0), CityLayout.PILLAR_R, h, 24)
	for by in [y + 1.0, y + 6.0, top - 1.0]:
		_cyl(a, "gold", Vector3(0, by + 0.2, 0), CityLayout.PILLAR_R + 0.08, 0.4, 24, false)
	_pillar = Node3D.new()
	_pillar.position = Vector3(0, y + 7.5, 0)
	areas[a].add_child(_pillar)
	for k in 8:
		var arm := Node3D.new()
		arm.rotation.y = TAU * k / 8.0
		_pillar.add_child(arm)
		var vane := CityParts.box(arm, Vector3(0.18, 5.0, 2.2), CityParts.mat("dark"), Vector3(CityLayout.PILLAR_R + 1.3, 0, 0), Vector3(0, 0, 0.12))
		vane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		CityParts.box(arm, Vector3(0.22, 5.0, 0.1), _weave_mat, Vector3(CityLayout.PILLAR_R + 1.3, 0, -1.12), Vector3(0, 0, 0.12))
	if run.progress.named == "" and state()["cleared"]:
		_pillar_speed = 0.0
		_pillar_want = 0.0
	_light(a, Vector3(0, top - 2.0, 6.0), Color(0.75, 0.8, 1.0), 2.6, 34.0)
	# the stairs back up (sealed until the guardian falls) and the way out
	_hall_door = CityParts.sealed_door(4.0, 4.5)
	_hall_door["root"].position = Vector3(0, y, hh + 0.5)
	areas[a].add_child(_hall_door["root"])
	var up := Interactable.make("階段を上る（広場へ）", 2.6, _use_hall_stairs)
	up.position = CityLayout.HALL_STAIRS + Vector3(0, 1.0, -0.8)
	areas[a].add_child(up)
	if state()["cleared"]:
		_open_sealed(_hall_door, true)
	_exit_gate(a, CityLayout.HALL_EXIT, PI)
	# 編み手の書庫 behind the north door: a short passage and a room of shelves
	var ar := CityLayout.ARCHIVE
	_box(a, "floor", Vector3(0, y - 1, -21.5), Vector3(4, 2, 6))
	_box(a, "wall", Vector3(-2.5, y + 2.5, -21.5), Vector3(1, 5, 6))
	_box(a, "wall", Vector3(2.5, y + 2.5, -21.5), Vector3(1, 5, 6))
	_box(a, "dark", Vector3(0, y + 5.5, -21.5), Vector3(6, 1, 6))
	_box(a, "floor", Vector3(ar.x, y - 1, ar.z), Vector3(16, 2, 12))
	_box(a, "wall", Vector3(ar.x, y + 3.5, ar.z - 6.5), Vector3(18, 7, 1))
	_box(a, "wall", Vector3(-8.5, y + 3.5, ar.z), Vector3(1, 7, 14))
	_box(a, "wall", Vector3(8.5, y + 3.5, ar.z), Vector3(1, 7, 14))
	_box(a, "wall", Vector3(-5.0, y + 3.5, ar.z + 6.5), Vector3(6, 7, 1))
	_box(a, "wall", Vector3(5.0, y + 3.5, ar.z + 6.5), Vector3(6, 7, 1))
	_box(a, "wall", Vector3(0, y + 6.0, ar.z + 6.5), Vector3(4, 2, 1))
	_box(a, "dark", Vector3(ar.x, y + 7.5, ar.z), Vector3(18, 1, 14))
	for sx in [-1.0, 1.0]:
		for i in 3:
			var z := ar.z - 4.0 + i * 3.5
			_box(a, "dark", Vector3(sx * 7.4, y + 2.6, z), Vector3(1.0, 5.2, 2.8))
			for s in 4:
				_box(a, "gold", Vector3(sx * 6.88, y + 0.9 + s * 1.2, z), Vector3(0.06, 0.08, 2.6), false)
				_box(a, "roof", Vector3(sx * 6.95, y + 1.25 + s * 1.2, z), Vector3(0.12, 0.6, 2.4), false)
	_archive_door = CityParts.sealed_door(4.0, 4.5)
	_archive_door["root"].position = Vector3(0, y, -hh - 0.5)
	areas[a].add_child(_archive_door["root"])
	var seal := Interactable.make("封印を読む（編み手の書庫）", 2.6, _use_archive)
	seal.position = CityLayout.ARCHIVE_DOOR + Vector3(0, 1.0, 1.0)
	seal.name = "ArchiveSeal"
	areas[a].add_child(seal)

func _open_sealed(d: Dictionary, instant: bool) -> void:
	var leaves: Array = d["leaves"]
	for i in leaves.size():
		var leaf: Node3D = leaves[i]
		var to := leaf.position + Vector3((-1.0 if i == 0 else 1.0) * 1.9, 0, 0)
		if instant:
			leaf.position = to
		else:
			create_tween().tween_property(leaf, "position", to, 1.4)
	(d["seal"] as Node3D).visible = false

# --- far: the city wall, towers in the mist, the abyss ----------------------------------------

func _build_far() -> void:
	var a := &"far"
	var sil := StandardMaterial3D.new()
	sil.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sil.albedo_color = Color(0.16, 0.15, 0.24)
	var segs := 40
	var r := 190.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in segs: # the high wall around the city
		var ang := TAU * k / segs
		var c := Vector3(cos(ang) * r, 10.0, sin(ang) * r)
		box_into(st, c, Vector3(4.0, 80.0, TAU * r / segs + 0.5), Basis(Vector3.UP, -ang))
		if k % 4 == 0:
			box_into(st, c + Vector3(0, 44, 0), Vector3(8.0, 10.0, 8.0), Basis(Vector3.UP, -ang))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4606
	for k in 10: # towers in the mist
		var ang := TAU * k / 10.0 + rng.randf_range(-0.2, 0.2)
		var d := rng.randf_range(215.0, 280.0)
		var hgt := rng.randf_range(50.0, 95.0)
		var w := rng.randf_range(7.0, 12.0)
		var c := Vector3(cos(ang) * d, hgt * 0.5 - 20.0, sin(ang) * d)
		box_into(st, c, Vector3(w, hgt, w), Basis(Vector3.UP, ang))
		box_into(st, c + Vector3(0, hgt * 0.5 + 4.0, 0), Vector3(w * 0.6, 8.0, w * 0.6), Basis(Vector3.UP, ang + 0.4))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = sil
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	areas[a].add_child(mi)
	for layer in [[-34.0, Color(0.1, 0.09, 0.16), 1.0], [-20.0, Color(0.3, 0.28, 0.42), 0.35]]:
		var ab := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(900, 900)
		ab.mesh = pm
		var am := StandardMaterial3D.new()
		am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		am.albedo_color = Color(layer[1], layer[2])
		if layer[2] < 1.0:
			am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ab.material_override = am
		ab.position = Vector3(0, layer[0], 0)
		ab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		areas[a].add_child(ab)

# --- ghosts ------------------------------------------------------------------------------------

func _build_ghosts() -> void:
	var root: Node3D = areas[&"ghosts"]
	for g in CityLayout.ghosts():
		var n := Node3D.new()
		n.name = "Ghost_" + String(g["id"])
		root.add_child(n)
		var gst := SurfaceTool.new()
		gst.begin(Mesh.PRIMITIVE_TRIANGLES)
		var sst := SurfaceTool.new()
		sst.begin(Mesh.PRIMITIVE_TRIANGLES)
		var wst := SurfaceTool.new()
		wst.begin(Mesh.PRIMITIVE_TRIANGLES)
		var body := StaticBody3D.new()
		for part in g["parts"]:
			var c: Vector3
			var size: Vector3
			var b := Basis()
			if part.has("box"):
				c = part["box"]
				size = part["size"]
			else:
				var x := slab_xform(part["a"], part["b"], part["w"], part["t"])
				c = x.origin
				b = x.basis
				size = Vector3(part["w"], part["t"], (part["a"] as Vector3).distance_to(part["b"]))
				for sx in [-1.0, 1.0]: # the weave along both edges of a bridge (glows once remembered)
					box_into(wst, c + b * Vector3(sx * (size.x * 0.5 - 0.25), size.y * 0.5 + 0.02, 0), Vector3(0.1, 0.04, size.z - 0.4), b)
			box_into(gst, c, size, b, true)
			box_into(sst, c, size, b)
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = size
			cs.shape = bs
			cs.transform = Transform3D(b, c)
			body.add_child(cs)
		var gmat := ShaderMaterial.new()
		gmat.shader = GHOST_SHADER
		var gmi := MeshInstance3D.new()
		gmi.mesh = gst.commit()
		gmi.material_override = gmat
		gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(gmi)
		var smat: StandardMaterial3D = CityParts.mat("floor").duplicate()
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.albedo_color.a = 0.0
		var smi := MeshInstance3D.new()
		smi.mesh = sst.commit()
		smi.material_override = smat
		smi.visible = false
		n.add_child(smi)
		var wmi := MeshInstance3D.new()
		wmi.mesh = wst.commit()
		wmi.material_override = _weave_mat
		wmi.visible = false
		wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(wmi)
		ghosts[g["id"]] = {"node": n, "ghost_mi": gmi, "stone_mi": smi, "weave_mi": wmi, "body": body, "mat": gmat, "stone_mat": smat, "t": -1.0}

## The ghosts of stele `id` come back (fading into stone over 1.5 s, or at once).
func remember(id: StringName, instant: bool) -> void:
	for g in CityLayout.ghosts_of(id):
		var d: Dictionary = ghosts[g["id"]]
		if d["t"] >= 0.0:
			continue
		d["node"].add_child(d["body"])
		d["stone_mi"].visible = true
		d["weave_mi"].visible = true
		d["t"] = 1.0 if instant else 0.0
		if instant:
			_settle(d)
		for c in CityLayout.CHESTS:
			if c.get("ghost", &"") == g["id"] and run._chests.has(c["id"]):
				run._chests[c["id"]].visible = true
		if g["id"] == &"water_pier":
			_add_pier_lever()
	if _stele_faces.has(id):
		(_stele_faces[id] as StandardMaterial3D).emission_energy_multiplier = 1.2
	if id == &"K2":
		for i in _markers:
			turrets[i].marker = _markers[i]

func is_remembered(ghost_id: StringName) -> bool:
	return ghosts.has(ghost_id) and float(ghosts[ghost_id]["t"]) >= 0.0

func _settle(d: Dictionary) -> void:
	d["t"] = 2.0
	d["ghost_mi"].visible = false
	d["stone_mi"].material_override = CityParts.mat("floor")

func _add_pier_lever() -> void:
	var lv := CityParts.lever()
	lv["root"].position = Vector3(6, -1, 101.6)
	lv["root"].rotation.y = PI
	areas[&"water"].add_child(lv["root"])
	if &"water" in state()["levers"]:
		lv["arm"].rotation.x = 0.6
	var li := Interactable.make("レバーを引く", 2.2, func():
		if not &"water" in state()["levers"]:
			create_tween().tween_property(lv["arm"], "rotation:x", 0.6, 0.4)
		_pull_water("レバーを引いた"))
	li.position = Vector3(0, 1.0, 0)
	lv["root"].add_child(li)

# --- steles ------------------------------------------------------------------------------------

func _place_steles() -> void:
	var read: Array = state()["steles"]
	var great_done := false
	for s in CityLayout.STELES:
		var area: StringName = s["area"]
		if area == &"archive":
			area = &"hall"
		var at: Vector3 = s["at"]
		var yaw: float = s["yaw"]
		if s.get("great", false):
			if not great_done:
				great_done = true
				var d := CityParts.stele(true, &"P1" in read)
				d["root"].position = CityLayout.GREAT_STELE
				areas[area].add_child(d["root"])
				_stele_faces[&"P1"] = d["face"]
				_stele_faces[&"P2"] = d["face"]
		else:
			var d2 := CityParts.stele(false, s["id"] in read)
			d2["root"].position = at + Vector3(-sin(yaw), 0, -cos(yaw)) * 1.1
			d2["root"].rotation.y = yaw
			areas[area].add_child(d2["root"])
			_stele_faces[s["id"]] = d2["face"]
		var id: StringName = s["id"]
		var inter := Interactable.make("碑を読む", 1.8, func(): read_stele(id))
		inter.position = at + Vector3(0, 1.0, 0)
		areas[area].add_child(inter)

## Reading stele `id` (6-3): too hard → a toast; else 1 s still in a ring of light, then the text,
## the forgotten things come back, the fog thins, archaeology +15 the first time.
func read_stele(id: StringName) -> void:
	if _reading:
		return
	var why := read_problem(id, player.combat.studies)
	if why != "":
		run._toast(why)
		return
	_reading = true
	player.input_enabled = false
	player.velocity = Vector3.ZERO
	var ring := CityParts._ring(self, 1.0, 1.25, CityParts.mat("glow"), player.global_position - origin + Vector3(0, 0.1, 0))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	create_tween().tween_property(ring, "scale", Vector3.ONE * 1.6, READ_TIME)
	Burst.spawn(run.world, player.global_position + Vector3.UP, Color(0.75, 0.88, 1.0), 20)
	await get_tree().create_timer(READ_TIME).timeout
	ring.queue_free()
	player.input_enabled = true
	_reading = false
	if not is_inside_tree():
		return
	var s := CityLayout.stele(id)
	var first := run.progress.add_to(&"city", "steles", id)
	if first:
		player.combat.studies.on_stele(id)
	var back := CityLayout.ghosts_of(id).filter(func(g): return not is_remembered(g["id"]))
	remember(id, false)
	_update_weave()
	run.hud.set_city(self)
	if s.get("frag", false):
		run.fragment_found.emit(Studies.fragment_for_realm(id))
		if not first:
			var f := StudyData.fragment(Studies.fragment_for_realm(id))
			run.world.story.dialogue.say("碑文　第%d片「%s」" % [f["no"], f["title"]], [f["text"]])
	else:
		run.world.story.dialogue.say("碑　%s" % id, [s["text"]])
	if not back.is_empty():
		run._toast("忘れられていたものを、思い出した")
		if run.progress.first(&"city_ghost"):
			get_tree().create_timer(2.5).timeout.connect(func(): run._toast("思い出したものには、もう触れられる。霧も少し晴れた"))
	run.world.save_game()

# --- altars and seals --------------------------------------------------------------------------

func _place_altars() -> void:
	for a in CityLayout.ALTARS:
		if a["seal"] in state()["seals"] or run._no_monsters:
			reveal_stand(a["seal"], true)

## The seal stand of `seal` appears (its keeper fell). Quiet when built so.
func reveal_stand(seal: StringName, quiet := false) -> void:
	if stands.has(seal):
		return
	var a := CityLayout.altar(seal)
	var taken: bool = seal in state()["seals"]
	var d := CityParts.seal_stand(taken)
	d["root"].position = a["at"]
	node_for(a["at"]).add_child(d["root"])
	stands[seal] = d
	_spin.append([d["ring"], 0.8])
	if not taken:
		var inter := Interactable.make("息の印を受け取る", 2.6, func(): take_seal(seal))
		inter.position = Vector3(0, 1.2, 0)
		d["root"].add_child(inter)
		if not quiet:
			Burst.spawn(run.world, d["root"].global_position + Vector3.UP * 1.5, Color(1.0, 0.85, 0.5), 30)
			run._toast("守りが倒れた。祭壇に印の台座が現れた")

func take_seal(seal: StringName) -> void:
	if not run.progress.add_to(&"city", "seals", seal):
		return
	var d: Dictionary = stands[seal]
	(d["ring"] as MeshInstance3D).material_override = CityParts.mat("seal_on")
	(d["disc"] as Node3D).visible = false
	run._drop_interact("息の印を受け取る", seal)
	Burst.spawn(run.world, d["root"].global_position + Vector3.UP * 1.8, Color(1.0, 0.85, 0.5), 40)
	var n: int = state()["seals"].size()
	if n >= 4:
		run.world.combat_hud.banner("四つの息の印がそろった", "広場の四つ穴の扉へ。印をはめれば、柱の間への階段が開く", Color(1.0, 0.88, 0.55), 5.5)
	else:
		run.world.combat_hud.banner("息の印を受け取った：%s" % CityLayout.SEAL_NAMES[seal], "印 %d/4　残りの区の祭壇へ" % n, Color(1.0, 0.88, 0.55), 4.0)
	_refresh_door()
	run.hud.set_city(self)
	run.world.save_game()

# --- the four-socket door ----------------------------------------------------------------------

func _refresh_door() -> void:
	var n: int = state()["seals"].size()
	var open: bool = &"door" in state()["levers"]
	_door_label.text = "四つ穴の扉" if open else "四つ穴の扉　印 %d/4" % n
	var rings: Array = _door["rings"]
	for i in rings.size():
		(rings[i] as MeshInstance3D).material_override = CityParts.mat("seal_on") if i < n or open else CityParts.mat("seal_off")
	_door_inter.action = "階段を降りる（柱の間へ）" if open else ("四つの印をはめる" if n >= 4 else "四つ穴の扉を調べる")

func _use_door() -> void:
	var st := state()
	if &"door" in st["levers"]:
		go_down()
		return
	var n: int = st["seals"].size()
	if n < 4:
		run._toast("四つ穴の扉：息の印 %d/4（四つの区の祭壇で受け取る）" % n)
		return
	run.progress.add_to(&"city", "levers", &"door")
	var rings: Array = _door["rings"]
	var tw := create_tween()
	for r in rings: # the four seals set one by one
		tw.tween_callback(func():
			Burst.spawn(run.world, (r as Node3D).global_position + Vector3.UP * 0.4, Color(1.0, 0.85, 0.5), 18))
		tw.tween_interval(0.45)
	tw.tween_callback(func(): _open_door(false))
	run.world.save_game()

func _open_door(instant: bool) -> void:
	var slab: Node3D = _door["slab"]
	if instant:
		slab.position = Vector3(0, -3.0, 0)
		slab.visible = false
	else:
		var tw := create_tween()
		tw.tween_property(slab, "position:y", -3.0, 1.6)
		tw.tween_callback(func(): slab.visible = false)
		run.world.combat_hud.banner("四つ穴の扉が開いた", "階段が、柱の間へ降りている", Color(0.85, 0.8, 1.0), 4.5)
	(_door["stairs"] as Node3D).visible = true
	_refresh_door()

func go_down() -> void:
	run.world.combat_hud.show_fade("柱の間", "四つ穴の扉の下へ", func():
		run.place(CityLayout.HALL_ENTRY, PI * 0.0)
		if run.progress.first(&"city_door"):
			run._toast("広場への扉が閉ざされた。外へは祠から出られる"), 0.6)

func _use_hall_stairs() -> void:
	if not state()["cleared"]:
		run._toast("扉は固く閉ざされている。柱の守衛が倒れるまで開かない（外へは祠から）")
		return
	run.world.combat_hud.show_fade("名なしの大門前", "", func(): run.place(Vector3(0, 0.6, 6.5), PI), 0.6)

# --- the guardian, the pillar, naming, the archive --------------------------------------------

## The guardian fell: the pillar slows to a stop (until the city is named), the stairs open and the
## naming stone shows.
func on_boss_killed() -> void:
	if run._chests.has(&"core"):
		run._chests[&"core"].visible = true
	_open_sealed(_hall_door, false)
	if run.progress.named == "":
		_pillar_want = 0.0
	_show_naming()

func _show_naming() -> void:
	if naming_root:
		return
	naming_root = CityParts.naming_stone()
	naming_root.position = CityLayout.NAMING
	areas[&"hall"].add_child(naming_root)
	var inter := Interactable.make("柱に触れる", 2.4, touch_pillar)
	inter.position = Vector3(0, 1.0, 0)
	naming_root.add_child(inter)

func show_naming_if_due() -> void:
	if state()["cleared"]:
		_show_naming()

const NAMING_LINES := ["柱が、ゆっくりと回りを止めた。根もとの石に、掌のかたちの窪みがある。",
	"触れると、遠くで誰かが息をのむ気配がした。",
	"――この都には、名がない。名を、呼んでやってほしい。"]

func touch_pillar() -> void:
	var named := run.progress.named
	if named != "":
		run.world.story.dialogue.say("", ["柱は静かに回っている。この都の名は「%s」。" % NameMenu.city_name(named)])
		return
	run.world.story.dialogue.say("", NAMING_LINES, func(): run.open_name_menu())

## A name was chosen ("" = later).
func on_named(id: String) -> void:
	if id == "":
		run._toast("名は、あとで呼べばよい（柱に触れると、また選べる）")
		return
	_pillar_want = 0.35
	Burst.spawn(run.world, _pillar.global_position + Vector3.UP * 2.0, Color(0.8, 0.88, 1.0), 50)

func _use_archive() -> void:
	if state()["archive"]:
		return
	if not state()["cleared"]:
		run._toast("封印は固い。柱の守衛が倒れるまでは開かない")
		return
	if not player.combat.studies.unlocked(&"deep_city"):
		run._toast("封印の文字が読めない（考古学 Lv10）")
		return
	state()["archive"] = true
	_open_archive(false)
	run.world.combat_hud.banner(CityLayout.area(&"archive")["name"], "封印がほどけ、書庫の扉が開いた", Color(0.85, 0.8, 1.0), 4.0)
	run.world.save_game()

func _open_archive(instant: bool) -> void:
	_open_sealed(_archive_door, instant)
	var n: Node = areas[&"hall"].get_node_or_null("ArchiveSeal")
	if n:
		n.queue_free()

## The part node a thing at relative `p` belongs to (the nearest quarter; the hall below).
func node_for(p: Vector3) -> Node3D:
	if p.y < -12.0:
		return areas[&"hall"]
	var best := &"plaza"
	var bd := INF
	for id in [&"plaza", &"root", &"wind", &"water", &"crystal"]:
		var c: Vector3 = CityLayout.area(id)["at"]
		var d := Vector2(p.x - c.x, p.z - c.z).length()
		if d < bd:
			bd = d
			best = id
	return areas[best]

# --- finds and chests --------------------------------------------------------------------------

func _place_finds() -> void:
	for f in CityLayout.FINDS:
		var fid: StringName = f["id"]
		var d := CityParts.find(fid)
		var n: Node3D = d["root"]
		n.position = f["at"]
		n.rotation.y = float(hash(fid) % 628) / 100.0 if fid != &"city_dry_canal" else 0.0
		node_for(f["at"]).add_child(n)
		for s in d["spin"]:
			_spin.append(s)
		if fid in state()["finds"]:
			continue
		var inter := Interactable.make("調べる", 3.4, func(): run._examine(fid))
		inter.position = Vector3(0, 1.0, 0)
		n.add_child(inter)

func _place_chests() -> void:
	for c in CityLayout.CHESTS:
		var ch: Node3D = run.add_chest(c["id"], node_for(c["at"]), c["at"], c.get("big", false))
		if c.has("ghost") and not c["id"] in state()["chests"]:
			var g := CityLayout.ghost(c["ghost"])
			ch.visible = g["stele"] in state()["steles"]
		if c.get("boss", false) and not c["id"] in state()["chests"] and not state()["cleared"]:
			ch.visible = false

# --- every frame -------------------------------------------------------------------------------

func update(hero: Vector3, delta: float) -> void:
	_t += delta
	var lp := hero - origin
	for id in areas:
		if id in [&"far", &"ghosts", &"hall"]:
			continue
		var a := CityLayout.area(id)
		var n: Node3D = areas[id]
		var on := Vector2(lp.x - a["at"].x, lp.z - a["at"].z).length() < view_distance(memory_shown) + 70.0 and lp.y > -12.0
		if n.visible != on:
			n.visible = on
			n.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	var under := lp.y < -8.0
	var hall: Node3D = areas[&"hall"]
	if hall.visible != (under or lp.distance_to(Vector3.ZERO) < 60.0):
		hall.visible = not hall.visible
	# ghosts fading into stone
	for id in ghosts:
		var d: Dictionary = ghosts[id]
		var t: float = d["t"]
		if t >= 0.0 and t < 1.0:
			t = minf(t + delta / FADE_TIME, 1.0)
			d["t"] = t
			(d["mat"] as ShaderMaterial).set_shader_parameter("fade", t)
			(d["stone_mat"] as StandardMaterial3D).albedo_color.a = t
			if t >= 1.0:
				_settle(d)
	# the fog of forgetting thins as the steles are read
	var want := float(state()["steles"].size())
	if absf(memory_shown - want) > 0.001:
		memory_shown = move_toward(memory_shown, want, delta / FOG_EASE * maxf(absf(want - memory_shown), 1.0))
		_apply_fog()
		_update_weave()
	# water
	if _drain_t >= 0.0 and _drain_t < CityLayout.DRAIN_TIME:
		_drain_t += delta
		water_y = water_level(_drain_t)
		_water.position.y = water_y
		if _drain_t >= CityLayout.DRAIN_TIME:
			_water.visible = false
	var in_basin := CityLayout.BASIN.has_point(Vector2(lp.x, lp.z)) and lp.y < water_y + 1.5 and _water.visible
	player.sea_surface = origin.y + water_y if in_basin else INF
	# moving things
	for s in _spin:
		var nd: Node3D = s[0]
		if is_instance_valid(nd) and nd.is_visible_in_tree():
			nd.rotate_object_local(Vector3.UP, delta * float(s[1]))
	for i in _flames.size():
		var f: Node3D = _flames[i]
		f.scale = Vector3(1.0, 1.0 + 0.18 * sin(_t * (7.0 + i * 1.3) + i), 1.0)
	_pillar_speed = move_toward(_pillar_speed, _pillar_want, delta * 0.12)
	if _pillar and hall.visible:
		_pillar.rotation.y += _pillar_speed * delta

func _apply_fog() -> void:
	var env: EnvironmentController = run.world.env
	env.city_fog = fog_density(memory_shown)
	env.city_seen = view_distance(memory_shown)

func _update_weave() -> void:
	_weave_mat.emission_energy_multiplier = lerpf(0.08, 1.2, clampf(memory_shown / 12.0, 0.0, 1.0)) if memory_shown > 0.0 else 0.04

## Monster groups for RealmSpawner: [id, world centre, spots, tier]; keepers whose seal was taken
## do not come back.
func spawn_groups() -> Array:
	var out := []
	for g in CityLayout.GROUPS:
		if g.has("altar") and g["altar"] in state()["seals"]:
			continue
		var spots := []
		for s in CityLayout.monster_spots(g):
			spots.append({"sp": s["sp"], "guard": s["guard"], "at": origin + s["at"], "fence": s["fence"]})
		out.append([g["id"], origin + g["at"], spots, CityLayout.tier(CityLayout.area_at(g["at"]))])
	return out

## The group `id` fell: a keeper's fall shows its seal stand.
func on_group_cleared(id: StringName) -> void:
	for g in CityLayout.GROUPS:
		if g["id"] == id and g.has("altar"):
			reveal_stand(g["altar"])
