class_name DeepParts
extends RefCounted
## 深海領域 (4-7): the pieces seen in the valley, built from simple shapes — the air domes, their
## shrine stones and exit gates, bubble pillars, current streaks, the water valve, the round door,
## lighthouse corals, the sunken tower and arch, the finds, and the meshes the scatter uses.

const DRIFT := preload("res://shaders/deep_drift.gdshader")
const KELP := preload("res://shaders/deep_kelp.gdshader")
const GLOW_COLUMN := preload("res://shaders/deep_glow_column.gdshader")

static var _mats := {}

static func mat(id: String) -> Material:
	if _mats.has(id):
		return _mats[id]
	if id == "pillar_col": # a bubble pillar's faint column (its own shader: a guide in the dark)
		var sm := ShaderMaterial.new()
		sm.shader = GLOW_COLUMN
		_mats[id] = sm
		return sm
	var m := StandardMaterial3D.new()
	m.roughness = 0.9
	match id:
		"rock":
			m.albedo_color = Color(0.3, 0.38, 0.42)
		"rock_dark":
			m.albedo_color = Color(0.14, 0.18, 0.24)
		"stone":
			m.albedo_color = Color(0.52, 0.58, 0.6)
		"stone_old":
			m.albedo_color = Color(0.38, 0.46, 0.48)
		"bronze":
			m.albedo_color = Color(0.45, 0.62, 0.55)
			m.metallic = 0.5
			m.roughness = 0.45
		"pearl":
			m.albedo_color = Color(0.86, 0.8, 0.84)
			m.metallic = 0.25
			m.roughness = 0.25
		"coral_pink":
			m.albedo_color = Color(0.92, 0.48, 0.5)
		"coral_orange":
			m.albedo_color = Color(0.95, 0.62, 0.32)
		"coral_violet":
			m.albedo_color = Color(0.6, 0.45, 0.85)
		"shell":
			m.albedo_color = Color(0.82, 0.74, 0.7)
			m.roughness = 0.4
		"glow":
			m.albedo_color = Color(0.55, 0.95, 1.0)
			m.emission_enabled = true
			m.emission = Color(0.45, 0.9, 1.0)
			m.emission_energy_multiplier = 2.2
		"glow_soft":
			m.albedo_color = Color(0.4, 0.8, 0.9)
			m.emission_enabled = true
			m.emission = Color(0.3, 0.8, 0.95)
			m.emission_energy_multiplier = 1.0
		"glow_warm":
			m.albedo_color = Color(1.0, 0.85, 0.6)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.7, 0.4)
			m.emission_energy_multiplier = 1.8
		"glow_violet":
			m.albedo_color = Color(0.8, 0.6, 1.0)
			m.emission_enabled = true
			m.emission = Color(0.7, 0.45, 1.0)
			m.emission_energy_multiplier = 2.0
		"glass":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.6, 0.92, 1.0, 0.12)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		"glass_hall": # 記憶の間 is seen from inside: the faintest sheen
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.6, 0.92, 1.0, 0.035)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		"veil":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.7, 0.95, 1.0, 0.35)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		"shaft":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.albedo_color = Color(0.55, 0.9, 0.95, 0.12)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			# fades out close to the camera, so swimming through a shaft does not wash the screen
			m.disable_fog = true # added light: fog would add its own colour on top
			m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
			m.distance_fade_min_distance = 3.0
			m.distance_fade_max_distance = 14.0
	_mats[id] = m
	return m

static func _mi(parent: Node3D, mesh: Mesh, m: Material, pos: Vector3, scale := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.scale = scale
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

static func sph(r: float, segs := 14) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = maxi(segs / 2, 4)
	return s

static func cyl(top: float, bottom: float, h: float, segs := 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = segs
	return c

static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

## A solid box (a shape on the static body `body`, and its mesh on `parent`).
static func solid(parent: Node3D, body: StaticBody3D, size: Vector3, m: Material, pos: Vector3, yaw := 0.0) -> void:
	_mi(parent, box(size), m, pos, Vector3.ONE, Vector3(0, rad_to_deg(yaw), 0))
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos # the body sits at the parent's origin
	cs.rotation.y = yaw
	body.add_child(cs)

static func no_shadow(n: Node) -> void:
	for c in n.find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# --- domes -------------------------------------------------------------------------------------

## An air dome: a glassy half sphere, a glowing ring at its foot and a stone floor inside.
static func dome(r: float, glass := "glass") -> Node3D:
	var root := Node3D.new()
	var hs := SphereMesh.new()
	hs.radius = r
	hs.height = r
	hs.is_hemisphere = true
	hs.radial_segments = 48
	hs.rings = 16
	_mi(root, hs, mat(glass), Vector3.ZERO)
	var ring := TorusMesh.new()
	ring.inner_radius = r - 0.25
	ring.outer_radius = r + 0.15
	ring.rings = 64
	ring.ring_segments = 6
	_mi(root, ring, mat("glow_soft"), Vector3(0, 0.05, 0))
	_mi(root, cyl(r - 0.3, r - 0.1, 0.3, 48), mat("stone_old"), Vector3(0, -0.1, 0))
	for i in 12: # the tiles' joints
		var a := TAU * i / 12.0
		_mi(root, box(Vector3(r * 0.9, 0.04, 0.08)), mat("rock_dark"), Vector3(cos(a) * r * 0.45, 0.06, sin(a) * r * 0.45), Vector3.ONE, Vector3(0, -rad_to_deg(a), 0))
	no_shadow(root)
	return root

## 泡の祠: a short pillar holding a big glowing pearl, with three bubbles drifting up from it.
static func shrine_stone() -> Dictionary:
	var root := Node3D.new()
	_mi(root, cyl(0.55, 0.75, 1.0, 12), mat("stone"), Vector3(0, 0.5, 0))
	_mi(root, cyl(0.7, 0.55, 0.15, 12), mat("bronze"), Vector3(0, 1.05, 0))
	var pearl := _mi(root, sph(0.42, 18), mat("glow"), Vector3(0, 1.55, 0))
	var mm := drift_column(14, 5.0, 0.6, 0.12, Color(0.7, 0.95, 1.0))
	mm.position = Vector3(0, 1.6, 0)
	root.add_child(mm)
	return {"root": root, "pearl": pearl}

## The way out: an arch of pale coral with a veil of light in it.
static func exit_gate() -> Node3D:
	var root := Node3D.new()
	for sx in [-1.0, 1.0]:
		_mi(root, cyl(0.22, 0.32, 3.2, 8), mat("coral_pink"), Vector3(sx * 1.2, 1.6, 0), Vector3.ONE, Vector3(0, 0, sx * -6))
	var tm := TorusMesh.new()
	tm.inner_radius = 1.1
	tm.outer_radius = 1.4
	tm.rings = 24
	_mi(root, tm, mat("coral_pink"), Vector3(0, 3.0, 0), Vector3(1, 1, 0.6), Vector3(90, 0, 0))
	var veil := QuadMesh.new()
	veil.size = Vector2(2.2, 3.4)
	_mi(root, veil, mat("veil"), Vector3(0, 1.75, 0))
	no_shadow(root)
	return root

# --- drift (bubbles, streaks, motes) -----------------------------------------------------------

## A MultiMesh of `n` small glowing things sliding up over `span` m (the drift shader).
static func drift_column(n: int, span: float, spread: float, size: float, col: Color, dir := Vector3.UP, speed := 2.2) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = sph(size, 6)
	mm.instance_count = n
	var rng := RandomNumberGenerator.new()
	rng.seed = n * 31 + int(span * 10.0)
	for i in n:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(rng.randf_range(-spread, spread), 0, rng.randf_range(-spread, spread))))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var sm := ShaderMaterial.new()
	sm.shader = DRIFT
	sm.set_shader_parameter("tint", col)
	sm.set_shader_parameter("dir", dir)
	sm.set_shader_parameter("span", span)
	sm.set_shader_parameter("speed", speed)
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-spread - 1, -1, -spread - 1) + dir.min(Vector3.ZERO) * span, Vector3(spread * 2 + 2, 2, spread * 2 + 2) + dir.abs() * span)
	return mi

## A bubble pillar: a ring of dark vent stones on the floor, a faint column, twenty bubbles rising.
static func pillar(big := false) -> Node3D:
	var root := Node3D.new()
	for i in 7:
		var a := TAU * i / 7.0
		_mi(root, sph(0.5 + (i % 3) * 0.15, 8), mat("rock_dark"), Vector3(cos(a) * 1.4, 0.15, sin(a) * 1.4), Vector3(1.0, 0.6, 1.1))
	_mi(root, cyl(0.6, 0.9, 0.3, 12), mat("glow_soft"), Vector3(0, 0.1, 0))
	var col := cyl(DeepLayout.PILLAR_R * 0.7, DeepLayout.PILLAR_R * 0.9, 26.0, 16)
	var cm := mat("pillar_col")
	_mi(root, col, cm, Vector3(0, 13.0, 0))
	var mm := drift_column(30 if big else 20, 26.0, 1.2, 0.16 if big else 0.12, Color(0.75, 0.97, 1.0))
	root.add_child(mm)
	no_shadow(root)
	return root

## Streaks of a current, carried along local +z through a box `size` (across, up, along).
static func current(size: Vector3) -> Node3D:
	var root := Node3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box(Vector3(0.025, 0.025, 1.4))
	mm.instance_count = 60
	var rng := RandomNumberGenerator.new()
	rng.seed = 707
	for i in 60:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(rng.randf_range(-0.5, 0.5) * size.x, rng.randf_range(-0.5, 0.5) * size.y, -size.z * 0.5)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var sm := ShaderMaterial.new()
	sm.shader = DRIFT
	sm.set_shader_parameter("tint", Color(0.7, 0.95, 1.0, 0.3))
	sm.set_shader_parameter("dir", Vector3(0, 0, 1))
	sm.set_shader_parameter("span", size.z)
	sm.set_shader_parameter("speed", 6.0)
	sm.set_shader_parameter("wobble", 0.3)
	sm.set_shader_parameter("energy", 0.6)
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(-size * 0.5 - Vector3.ONE, size + Vector3.ONE * 2.0)
	root.add_child(mi)
	return root

# --- devices -----------------------------------------------------------------------------------

## A water valve: a bronze pipe out of the floor and a wheel on it; opened, a blue light and bubbles.
static func valve() -> Dictionary:
	var root := Node3D.new()
	_mi(root, cyl(0.7, 0.9, 0.4, 12), mat("stone"), Vector3(0, 0.2, 0))
	_mi(root, cyl(0.22, 0.22, 1.2, 10), mat("bronze"), Vector3(0, 0.9, 0))
	var wheel := Node3D.new()
	wheel.position = Vector3(0, 1.55, 0)
	root.add_child(wheel)
	var tm := TorusMesh.new()
	tm.inner_radius = 0.42
	tm.outer_radius = 0.52
	tm.rings = 24
	_mi(wheel, tm, mat("bronze"), Vector3.ZERO)
	for i in 4:
		_mi(wheel, box(Vector3(0.9, 0.06, 0.06)), mat("bronze"), Vector3.ZERO, Vector3.ONE, Vector3(0, i * 45.0, 0))
	var glow := _mi(root, sph(0.18, 10), mat("rock_dark"), Vector3(0, 1.55, 0))
	var bubbles := drift_column(16, 6.0, 0.5, 0.1, Color(0.7, 0.95, 1.0))
	bubbles.position = Vector3(0, 1.0, 0)
	bubbles.visible = false
	root.add_child(bubbles)
	return {"root": root, "wheel": wheel, "glow": glow, "bubbles": bubbles}

static func open_valve(d: Dictionary) -> void:
	var w: Node3D = d["wheel"]
	if w.is_inside_tree():
		var tw := w.create_tween()
		tw.tween_property(w, "rotation:y", w.rotation.y + TAU, 1.2)
	(d["glow"] as MeshInstance3D).material_override = mat("glow")
	(d["bubbles"] as Node3D).visible = true

## The round door without a key: a 9 m stone disc in a square frame of rock, its rim glowing; the
## disc rolls aside when pushed. Collision: a square slab (no gaps at the corners).
static func door() -> Dictionary:
	var root := Node3D.new()
	var body := StaticBody3D.new()
	root.add_child(body)
	var rock: Material = mat("rock")
	var d := DeepLayout.DOOR_R
	# the wall reaches the surface and well past the passage's sides: no swimming over or round it
	solid(root, body, Vector3(26.0, 100.0, 3.0), rock, Vector3(-d - 13.0, 50.0, 0))
	solid(root, body, Vector3(26.0, 100.0, 3.0), rock, Vector3(d + 13.0, 50.0, 0))
	solid(root, body, Vector3(d * 2.0, 100.0 - d * 2.0, 3.0), rock, Vector3(0, d * 2.0 + (100.0 - d * 2.0) * 0.5, 0))
	_mi(root, box(Vector3(d * 2.0 + 0.6, d * 2.0 + 0.6, 0.6)), mat("stone_old"), Vector3(0, d, 1.3)) # the frame behind
	var disc := Node3D.new()
	disc.position = Vector3(0, d, -0.2)
	root.add_child(disc)
	_mi(disc, cyl(d, d, 1.2, 40), mat("stone"), Vector3.ZERO, Vector3.ONE, Vector3(90, 0, 0))
	var rim := StandardMaterial3D.new()
	rim.albedo_color = Color(0.5, 0.9, 1.0)
	rim.emission_enabled = true
	rim.emission = Color(0.4, 0.85, 1.0)
	rim.emission_energy_multiplier = 2.6
	var tm := TorusMesh.new()
	tm.inner_radius = d - 0.25
	tm.outer_radius = d + 0.05
	tm.rings = 48
	tm.ring_segments = 6
	_mi(disc, tm, rim, Vector3(0, 0, -0.62), Vector3.ONE, Vector3(90, 0, 0))
	for i in 6: # a spiral of glyphs
		var a := TAU * i / 6.0
		_mi(disc, box(Vector3(0.5, 0.12, 0.05)), rim, Vector3(cos(a) * (1.2 + i * 0.4), sin(a) * (1.2 + i * 0.4), -0.62), Vector3.ONE, Vector3(0, 0, rad_to_deg(a)))
	var slab := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(d * 2.0, d * 2.0, 1.4)
	slab.shape = bs
	slab.position = Vector3(0, d, -0.2)
	body.add_child(slab)
	var light := OmniLight3D.new()
	light.light_color = Color(0.5, 0.9, 1.0)
	light.light_energy = 2.0
	light.omni_range = 14.0
	light.position = Vector3(0, d, -3.0)
	root.add_child(light)
	return {"root": root, "disc": disc, "slab": slab, "rim": rim, "light": light}

# --- landmarks ---------------------------------------------------------------------------------

## A lighthouse coral: a tall twisted coral holding a bright bulb, with a light seen far off.
static func beacon() -> Node3D:
	var root := Node3D.new()
	for i in 5:
		_mi(root, cyl(0.35 - i * 0.05, 0.45 - i * 0.05, 1.6, 8), mat("coral_violet"), Vector3(sin(i * 0.8) * 0.3, 0.8 + i * 1.5, cos(i * 0.8) * 0.3), Vector3.ONE, Vector3(sin(i) * 10, 0, cos(i) * 10))
	_mi(root, sph(0.7, 16), mat("glow"), Vector3(0, 8.4, 0))
	for i in 4:
		var a := TAU * i / 4.0
		_mi(root, cyl(0.06, 0.12, 1.4, 6), mat("coral_violet"), Vector3(cos(a) * 0.6, 7.6, sin(a) * 0.6), Vector3.ONE, Vector3(cos(a) * 35, 0, -sin(a) * 35))
	var l := OmniLight3D.new()
	l.light_color = Color(0.5, 0.9, 1.0)
	l.light_energy = 2.4
	l.omni_range = 18.0
	l.position = Vector3(0, 8.4, 0)
	root.add_child(l)
	return root

## The sunken tower of 青の回廊: a leaning stack of rings, broken at the top, windows glowing faintly,
## and the arch of its gate (the way into 沈み灯の塔). Returns {root, door (local, before the gate)}.
static func tower() -> Dictionary:
	var root := Node3D.new()
	var body := StaticBody3D.new()
	root.add_child(body)
	var r := 5.0
	for i in 6:
		var y := i * 4.0
		var rr := r - i * 0.25
		_mi(root, cyl(rr, rr + 0.1, 4.0, 20), mat("stone_old"), Vector3(0, y + 2.0, 0))
		_mi(root, cyl(rr + 0.25, rr + 0.25, 0.4, 20), mat("stone"), Vector3(0, y + 4.0, 0))
		if i > 0:
			for k in 4:
				var a := TAU * k / 4.0 + i * 0.4
				_mi(root, box(Vector3(0.9, 1.6, 0.3)), mat("glow_soft"), Vector3(cos(a) * (rr + 0.02), y + 2.2, sin(a) * (rr + 0.02)), Vector3.ONE, Vector3(0, -rad_to_deg(a) + 90, 0))
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = r + 0.35 # past the wall and its stone rings: the camera stops outside them
	shape.height = 24.0
	cs.shape = shape
	cs.position = Vector3(0, 12.0, 0)
	body.add_child(cs)
	# broken top: jagged blocks
	for k in 5:
		var a2 := TAU * k / 5.0
		_mi(root, box(Vector3(1.4, 2.0 + k % 3, 1.0)), mat("stone_old"), Vector3(cos(a2) * 3.6, 25.0, sin(a2) * 3.6), Vector3.ONE, Vector3(0, -rad_to_deg(a2), 8 * (k % 2)))
	# the gate on +z: two posts, a lintel, a dark doorway
	for sx in [-1.0, 1.0]:
		solid(root, body, Vector3(1.0, 5.0, 1.4), mat("stone"), Vector3(sx * 1.9, 2.5, r + 0.4))
	solid(root, body, Vector3(5.0, 1.0, 1.6), mat("stone"), Vector3(0, 5.4, r + 0.4))
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.0, 0.02, 0.04)
	dark.emission_enabled = true
	dark.emission = Color(0.1, 0.4, 0.6)
	dark.emission_energy_multiplier = 0.6
	_mi(root, box(Vector3(2.8, 4.6, 0.1)), dark, Vector3(0, 2.4, r + 0.15))
	# the doorway is shut to the camera too: stopped behind the dark panel, it filled the screen blue
	var dcs := CollisionShape3D.new()
	var dsh := BoxShape3D.new()
	dsh.size = Vector3(3.0, 5.0, 0.8)
	dcs.shape = dsh
	dcs.position = Vector3(0, 2.4, r + 0.1)
	body.add_child(dcs)
	_mi(root, box(Vector3(3.6, 0.15, 0.15)), mat("glow"), Vector3(0, 4.95, r + 1.15))
	return {"root": root, "door": Vector3(0, 0, r + 2.4)}

## A stone arch, half sunk, with weed hanging from it.
static func arch() -> Node3D:
	var root := Node3D.new()
	var body := StaticBody3D.new()
	root.add_child(body)
	for sx in [-1.0, 1.0]:
		solid(root, body, Vector3(2.0, 12.0, 2.0), mat("stone_old"), Vector3(sx * 7.0, 6.0, 0))
	solid(root, body, Vector3(16.0, 2.0, 2.4), mat("stone_old"), Vector3(0, 12.5, 0))
	for i in 6:
		_mi(root, box(Vector3(0.15, 2.5 + (i % 3), 0.05)), mat("coral_orange"), Vector3(-5 + i * 2.0, 10.5 - (i % 3) * 0.5, 0.9))
	return root

# --- finds -------------------------------------------------------------------------------------

## The look of find `fid` (standing on the floor at its origin).
static func find(fid: StringName) -> Node3D:
	var root := Node3D.new()
	match fid:
		&"deep_lampcoral": # a branching coral whose tips glow blue
			for i in 7:
				var a := TAU * i / 7.0
				var h := 1.2 + (i % 3) * 0.5
				_mi(root, cyl(0.06, 0.12, h, 6), mat("coral_violet"), Vector3(cos(a) * 0.4, h * 0.5, sin(a) * 0.4), Vector3.ONE, Vector3(cos(a) * 20, 0, -sin(a) * 20))
				_mi(root, sph(0.14, 8), mat("glow"), Vector3(cos(a) * (0.4 + h * 0.34), h, sin(a) * (0.4 + h * 0.34)))
		&"deep_kelp": # a big strand of kelp with a stone at its foot
			_mi(root, sph(1.2, 10), mat("rock"), Vector3(0, 0.3, 0), Vector3(1.2, 0.5, 1.0))
			var km := ShaderMaterial.new()
			km.shader = KELP
			km.set_shader_parameter("height", 9.0)
			for i in 5:
				var a := TAU * i / 5.0
				_mi(root, kelp_mesh(9.0), km, Vector3(cos(a) * 0.8, 0.0, sin(a) * 0.8), Vector3(1.8, 1, 1), Vector3(0, rad_to_deg(a), 0))
		&"deep_bubblespring": # the spring: a cleft in the floor with bubbles rising thick
			for i in 5:
				_mi(root, box(Vector3(0.8, 0.6, 2.2)), mat("rock_dark"), Vector3((i - 2) * 0.7, 0.2, (i % 2) * 0.6 - 0.3), Vector3.ONE, Vector3(0, i * 20, 8))
			_mi(root, cyl(0.4, 1.0, 0.2, 12), mat("glow"), Vector3(0, 0.12, 0))
		&"deep_waterclock": # a stone ring dial with a stopped hand, bronze gears half buried
			_mi(root, cyl(2.0, 2.2, 0.6, 24), mat("stone"), Vector3(0, 0.3, 0))
			var tm := TorusMesh.new()
			tm.inner_radius = 1.6
			tm.outer_radius = 1.9
			_mi(root, tm, mat("bronze"), Vector3(0, 0.65, 0))
			for i in 12:
				var a := TAU * i / 12.0
				_mi(root, box(Vector3(0.1, 0.1, 0.35)), mat("glow_soft"), Vector3(cos(a) * 1.75, 0.7, sin(a) * 1.75), Vector3.ONE, Vector3(0, -rad_to_deg(a), 0))
			_mi(root, box(Vector3(0.12, 0.08, 1.5)), mat("bronze"), Vector3(0.3, 0.72, -0.5), Vector3.ONE, Vector3(0, 30, 0))
			for k in 2:
				_mi(root, cyl(0.7 - k * 0.2, 0.7 - k * 0.2, 0.15, 14), mat("bronze"), Vector3(2.4 + k * 0.9, 0.3, 0.6 - k), Vector3.ONE, Vector3(70, 0, 10))
		&"deep_whorlhill": # a heap of great shells
			for i in 9:
				var a := i * 1.9
				var s := 1.6 - (i % 4) * 0.25
				_mi(root, sph(s, 12), mat("shell"), Vector3(cos(a) * (2.4 - i * 0.2), s * 0.6 + i * 0.25, sin(a) * (2.4 - i * 0.2)), Vector3(1.0, 0.8, 1.2), Vector3(0, i * 40, 20))
			_mi(root, sph(0.35, 10), mat("glow_violet"), Vector3(0, 3.2, 0))
		&"deep_altar": # a small altar with glyphs that glow, waiting to be read
			_mi(root, box(Vector3(2.2, 0.4, 1.6)), mat("stone"), Vector3(0, 0.2, 0))
			_mi(root, box(Vector3(1.6, 1.0, 1.0)), mat("stone_old"), Vector3(0, 0.9, 0))
			_mi(root, box(Vector3(1.8, 0.15, 1.2)), mat("stone"), Vector3(0, 1.47, 0))
			for i in 3:
				_mi(root, box(Vector3(0.3, 0.3, 0.04)), mat("glow"), Vector3(-0.5 + i * 0.5, 0.95, -0.52))
	no_shadow(root)
	return root

## The stand of the memory altar inside 記憶の間 (the guardian kept it).
static func altar_stand() -> Node3D:
	var root := Node3D.new()
	_mi(root, cyl(1.6, 2.0, 0.6, 20), mat("stone"), Vector3(0, 0.3, 0))
	_mi(root, cyl(0.6, 0.8, 1.6, 14), mat("stone_old"), Vector3(0, 1.4, 0))
	_mi(root, sph(0.5, 16), mat("pearl"), Vector3(0, 2.6, 0), Vector3(1.0, 0.8, 1.0))
	var tm := TorusMesh.new()
	tm.inner_radius = 0.6
	tm.outer_radius = 0.7
	_mi(root, tm, mat("glow"), Vector3(0, 2.3, 0))
	return root

# --- scatter meshes ----------------------------------------------------------------------------

## A branching coral as one mesh (for the MultiMesh scatter).
static func coral_mesh(seed: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	st.append_from(sph(0.35, 8), 0, Transform3D(Basis().scaled(Vector3(1.2, 0.5, 1.2)), Vector3(0, 0.1, 0)))
	for i in 6:
		var a := rng.randf() * TAU
		var tilt := rng.randf_range(0.2, 0.6)
		var h := rng.randf_range(0.6, 1.3)
		var b := Basis(Vector3(cos(a + PI * 0.5), 0, sin(a + PI * 0.5)), tilt)
		st.append_from(cyl(0.05, 0.09, h, 6), 0, Transform3D(b, b * Vector3(0, h * 0.5, 0) + Vector3(0, 0.1, 0)))
		st.append_from(sph(0.09, 6), 0, Transform3D(Basis(), b * Vector3(0, h, 0) + Vector3(0, 0.1, 0)))
	st.generate_normals()
	return st.commit()

## A rounded boulder.
static func rock_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(sph(1.0, 8), 0, Transform3D(Basis().scaled(Vector3(1.2, 0.7, 1.0)), Vector3(0, 0.25, 0)))
	st.append_from(sph(0.6, 6), 0, Transform3D(Basis(), Vector3(0.7, 0.5, 0.2)))
	return st.commit()

## A strand of kelp (a flat ribbon of a few segments; the kelp shader sways it).
static func kelp_mesh(h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 6
	for i in n:
		var y0 := h * i / n
		var y1 := h * (i + 1) / n
		var w0 := 0.28 * (1.0 - 0.6 * float(i) / n)
		var w1 := 0.28 * (1.0 - 0.6 * float(i + 1) / n)
		var a := Vector3(-w0, y0, 0)
		var b := Vector3(w0, y0, 0)
		var c := Vector3(w1, y1, 0)
		var d := Vector3(-w1, y1, 0)
		st.set_normal(Vector3(0, 0, 1))
		for v in [a, b, c, a, c, d]:
			st.add_vertex(v)
	return st.commit()
