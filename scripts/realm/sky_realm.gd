class_name SkyRealm
extends Node3D
## 浮遊大陸 (4-5) as seen: the floating islands (one mesh and one convex body each, decorations
## joined per material), the sea of clouds, far island shadows, the rising winds and wind rings,
## drifting wind lines. Built at the realm origin from SkyLayout; RealmRun adds what the player uses.
## Islands far from the hero are hidden and stopped.

const CLOUD_Y := -35.0
const GRASS := Color(0.55, 0.78, 0.5)
const EDGE := Color(0.85, 0.85, 0.52)
const CLIFF := Color(0.86, 0.88, 0.9)
const UNDER := Color(0.45, 0.48, 0.55)
const DOME := 0.35 ## the top rises this much at the middle
const RIM := 1.6 ## the light cliff under the grass edge

var origin := Vector3.ZERO
var islands := {} ## id -> Node3D (at the island's centre)
var winds: Array = [] ## {id, x, z (world), bottom, top, node}
var rings: Array = [] ## {at (world), node}
var _clouds: Array[MeshInstance3D] = []
var _lines: MultiMeshInstance3D
var _line_off: Array[Vector3] = []
var _spin: Array[Node3D] = [] ## things that turn slowly (vanes, wind ribbons, the dais ring)
var _bob: Array = [] ## [node, base y, phase]
var _rise: Array = [] ## [node, bottom, height, phase] drops of the reverse falls
var _t := 0.0
var land: SkyContinent ## 天原, the great land in the middle
var steps: Array = [] ## cloud steps (雲踏み): {at (world top), node, shape, mat, hold, off}
var step_power := false ## the hero has 雲踏み: the cloud steps hold
static var _mats := {}

func build(p_origin: Vector3) -> void:
	origin = p_origin
	global_position = origin
	for i in SkyLayout.ISLANDS:
		_island(i)
	for p in SkyLayout.PADS: # anchors for what stands on the rim of 天原 (the shrine)
		var n := Node3D.new()
		n.name = "Pad_" + String(p["id"])
		n.position = p["at"]
		add_child(n)
		islands[p["id"]] = n
	land = SkyContinent.new()
	add_child(land)
	land.build()
	_cloud_steps()
	_cloud_sea()
	_far_islands()
	for w in SkyLayout.WINDS:
		_wind(w)
	for r in SkyLayout.rings():
		_ring(r)
	_wind_lines()

## World position of the middle of island `id`'s top.
func top(id: StringName) -> Vector3:
	var i := SkyLayout.island(id)
	return origin + i["at"] + Vector3(0, DOME, 0)

## World position on island `id`'s top, `frac` of the radius out toward `angle` (radians).
func spot(id: StringName, frac: float, angle: float) -> Vector3:
	var i := SkyLayout.island(id)
	var t := clampf(frac, 0.0, 1.0)
	return origin + i["at"] + Vector3(cos(angle) * i["r"] * t, DOME * (1.0 - t * t), sin(angle) * i["r"] * t)

## Island whose top the point is over (nearest centre within its radius), or &"".
func island_at(p: Vector3) -> StringName:
	var lp := p - origin
	if SkyLand.contains(lp.x, lp.z, -1.0) and lp.y > SkyLand.height(lp.x, lp.z) - 3.0 and lp.y < SkyLand.height(lp.x, lp.z) + 30.0:
		return SkyLand.ID
	var best := &""
	var best_d := INF
	for i in SkyLayout.ISLANDS:
		var c: Vector3 = origin + i["at"]
		var d := Vector2(p.x - c.x, p.z - c.z).length()
		if d < i["r"] + 2.0 and p.y > c.y - 3.0 and p.y < c.y + 30.0 and d < best_d:
			best_d = d
			best = i["id"]
	return best

## Lift (m/s up) a rising wind gives at `p` (0 outside every wind).
func lift_at(p: Vector3) -> float:
	for w in winds:
		var l := wind_lift(p, w)
		if l > 0.0:
			return l
	return 0.0

## Inside the column: full lift, easing to 0 over its last 4 m.
static func wind_lift(p: Vector3, w: Dictionary) -> float:
	if Vector2(p.x - w["x"], p.z - w["z"]).length() > SkyLayout.WIND_RADIUS or p.y < w["bottom"] - 0.5 or p.y > w["top"]:
		return 0.0
	return SkyLayout.WIND_LIFT * clampf((w["top"] - p.y) / 4.0, 0.0, 1.0)

## Index of the wind ring the point passes through, or −1.
func ring_at(p: Vector3) -> int:
	for k in rings.size():
		if p.distance_to(rings[k]["at"]) < SkyLayout.RING_RADIUS:
			return k
	return -1

## Hides islands (and what stands on them) far from the hero; moves the clouds and wind lines.
func update(hero: Vector3, delta: float) -> void:
	_t += delta
	for id in islands:
		var n: Node3D = islands[id]
		var on: bool = n.global_position.distance_to(hero) < RealmData.HIDE_FAR + SkyLayout.island(id)["r"]
		if n.visible != on:
			n.visible = on
			n.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	for c in _clouds:
		c.global_position = Vector3(hero.x, c.global_position.y, hero.z)
	for s in _spin:
		if is_instance_valid(s) and s.is_visible_in_tree():
			s.rotate_object_local(Vector3.UP, delta * float(s.get_meta("spin", 1.0)))
	for b in _bob:
		var n2: Node3D = b[0]
		if is_instance_valid(n2) and n2.is_visible_in_tree():
			n2.position.y = b[1] + sin(_t * 0.8 + b[2]) * 0.25
	for d in _rise:
		var n3: Node3D = d[0]
		if is_instance_valid(n3) and n3.is_visible_in_tree():
			n3.position.y = d[1] + fmod(_t * 3.0 + d[3], d[2])
	for k in rings.size():
		var rn: Node3D = rings[k]["node"]
		rn.scale = Vector3.ONE * (1.0 + 0.05 * sin(_t * 2.4 + k))
	_tick_steps(hero, delta)
	_move_lines(hero, delta)

# --- islands ---------------------------------------------------------------------------------

func _island(i: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "Island_" + String(i["id"])
	add_child(root)
	root.position = i["at"]
	islands[i["id"]] = root
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(i["id"])
	var r: float = i["r"]
	var depth := r * rng.randf_range(0.7, 1.0) + 3.0
	var shape := island_shape(r, depth, rng.randi())
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = shape["mesh"]
	mi.material_override = _mat("ground")
	root.add_child(mi)
	var body := StaticBody3D.new()
	body.name = "Body"
	var cs := CollisionShape3D.new()
	var cps := ConvexPolygonShape3D.new()
	cps.points = shape["hull"]
	cs.shape = cps
	body.add_child(cs)
	root.add_child(body)
	var deco := Node3D.new()
	deco.name = "Deco"
	root.add_child(deco)
	var boss: bool = i.get("boss", false)
	# sky crystals on the rim
	for k in rng.randi_range(3, 6):
		var a := rng.randf() * TAU
		var pm := PrismMesh.new()
		pm.size = Vector3(0.5, rng.randf_range(1.4, 3.0), 0.5) * (1.4 if boss else 1.0)
		var c := _part(deco, pm, _mat("crystal"), Vector3(cos(a) * r * 0.9, pm.size.y * 0.4 - 0.2, sin(a) * r * 0.9))
		c.rotation = Vector3(sin(a) * 0.35, rng.randf() * TAU, -cos(a) * 0.35)
	# roots hanging under the rim
	for k in rng.randi_range(4, 8):
		var a2 := rng.randf() * TAU
		var t2 := rng.randf_range(0.55, 0.9)
		var ln := rng.randf_range(2.0, 5.0) + r * 0.15
		var cy := CylinderMesh.new()
		cy.top_radius = rng.randf_range(0.08, 0.14)
		cy.bottom_radius = 0.03
		cy.height = ln
		cy.radial_segments = 5
		cy.rings = 1
		var under_y := -RIM - (depth - RIM) * (1.0 - t2) * 0.5
		var rt := _part(deco, cy, _mat("root"), Vector3(cos(a2) * r * t2, under_y - ln * 0.5 + 0.4, sin(a2) * r * t2))
		rt.rotation = Vector3(rng.randf_range(-0.15, 0.15), 0, rng.randf_range(-0.15, 0.15))
	# little floating rocks beside it
	for k in rng.randi_range(2, 4):
		var a3 := rng.randf() * TAU
		var sm := SphereMesh.new()
		sm.radius = rng.randf_range(0.6, 1.4)
		sm.height = sm.radius * 1.2
		sm.radial_segments = 7
		sm.rings = 4
		var rk := _part(deco, sm, _mat("rock"), Vector3(cos(a3) * (r + rng.randf_range(3.0, 7.0)), rng.randf_range(-3.0, 2.0), sin(a3) * (r + rng.randf_range(3.0, 7.0))))
		rk.scale = Vector3(1.0, 0.7, 1.1)
		var cone := CylinderMesh.new()
		cone.top_radius = sm.radius * 0.85
		cone.bottom_radius = 0.05
		cone.height = sm.radius * 1.6
		cone.radial_segments = 6
		cone.rings = 1
		_part(deco, cone, _mat("under"), rk.position + Vector3(0, -sm.radius * 0.8, 0))
	MeshBaker.bake(deco)
	# trees (not where the guardian fights, not on the tiny ones)
	if not boss and r >= 8.0:
		for k in rng.randi_range(0, 2):
			var a4 := rng.randf() * TAU
			var tr := MeshInstance3D.new()
			tr.mesh = _tree(rng.randi_range(0, 2))
			tr.position = Vector3(cos(a4) * r * 0.6, DOME * 0.6, sin(a4) * r * 0.6)
			tr.rotation.y = rng.randf() * TAU
			tr.scale = Vector3.ONE * rng.randf_range(0.8, 1.1)
			root.add_child(tr)
	_grass(root, r, rng)

## The island mesh: a gentle grassy dome, a pale cliff band, and a jagged cone underneath.
## Returns {"mesh": ArrayMesh, "hull": PackedVector3Array} (the hull is the walkable body).
static func island_shape(r: float, depth: float, seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var segs := 20 if r < 10.0 else (28 if r < 16.0 else 36)
	var rings := 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hull := PackedVector3Array()
	var tint := []
	for s in segs:
		tint.append(rng.randf_range(-0.045, 0.045))
	var top := func(k: int, s: int) -> Vector3:
		var t := float(k) / rings
		var a := TAU * (s % segs) / segs
		return Vector3(cos(a) * r * t, DOME * (1.0 - t * t), sin(a) * r * t)
	var top_col := func(k: int, s: int) -> Color:
		var t := float(k) / rings
		var c := GRASS.lerp(EDGE, smoothstep(0.55, 1.0, t))
		var n: float = tint[s % segs]
		return Color(c.r + n, c.g + n * 1.2, c.b + n * 0.5)
	for k in rings:
		for s in segs:
			var a0: Vector3 = top.call(k, s)
			var a1: Vector3 = top.call(k, s + 1)
			var b0: Vector3 = top.call(k + 1, s)
			var b1: Vector3 = top.call(k + 1, s + 1)
			if k > 0:
				_tri(st, a0, b0, a1, [top_col.call(k, s), top_col.call(k + 1, s), top_col.call(k, s + 1)], Vector3.UP, true)
			_tri(st, a1, b0, b1, [top_col.call(k, s + 1), top_col.call(k + 1, s), top_col.call(k + 1, s + 1)], Vector3.UP, true)
	for s in segs:
		hull.append(top.call(rings, s))
	hull.append(Vector3(0, DOME, 0))
	# the cliff band and the cone, with a ragged outline
	var jag := []
	for s in segs:
		jag.append(rng.randf_range(0.92, 1.08))
	var ring_at := func(s: int, y: float, k: float) -> Vector3:
		var a := TAU * (s % segs) / segs
		var rr: float = r * k * jag[s % segs]
		return Vector3(cos(a) * rr, y, sin(a) * rr)
	var mid_y := -RIM - (depth - RIM) * 0.45
	var tip := Vector3(rng.randf_range(-0.12, 0.12) * r, -depth, rng.randf_range(-0.12, 0.12) * r)
	for s in segs:
		var e0: Vector3 = top.call(rings, s)
		var e1: Vector3 = top.call(rings, s + 1)
		var c0: Vector3 = ring_at.call(s, -RIM, 1.0)
		var c1: Vector3 = ring_at.call(s + 1, -RIM, 1.0)
		var m0: Vector3 = ring_at.call(s, mid_y, 0.62)
		var m1: Vector3 = ring_at.call(s + 1, mid_y, 0.62)
		var out := Vector3(e0.x + e1.x, 0, e0.z + e1.z).normalized()
		var ec := EDGE.darkened(0.12)
		_tri(st, e0, c0, e1, [ec, CLIFF, ec], out)
		_tri(st, e1, c0, c1, [ec, CLIFF, CLIFF], out)
		_tri(st, c0, m0, c1, [CLIFF, CLIFF.lerp(UNDER, 0.6), CLIFF], out)
		_tri(st, c1, m0, m1, [CLIFF, CLIFF.lerp(UNDER, 0.6), CLIFF.lerp(UNDER, 0.6)], out)
		_tri(st, m0, tip, m1, [CLIFF.lerp(UNDER, 0.6), UNDER.darkened(0.25), CLIFF.lerp(UNDER, 0.6)], out + Vector3.DOWN)
	hull.append(tip)
	return {"mesh": st.commit(), "hull": hull}

## One triangle facing `out` (Godot's front faces wind clockwise). `smooth`: the dome's normal.
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, cols: Array, out: Vector3, smooth := false) -> void:
	var n := (b - a).cross(c - a)
	if n.dot(out) > 0.0:
		var t := b
		b = c
		c = t
		var tc = cols[1]
		cols = [cols[0], cols[2], tc]
		n = -n
	var face := -n.normalized()
	var pts := [a, b, c]
	for k in 3:
		var p: Vector3 = pts[k]
		st.set_color(cols[k])
		st.set_normal(Vector3(-p.x * DOME * 0.02, 1.0, -p.z * DOME * 0.02).normalized() if smooth else face)
		st.add_vertex(p)

func _grass(root: Node3D, r: float, rng: RandomNumberGenerator) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _tuft_mesh()
	var n := int(14 + r * 2.2)
	mm.instance_count = n
	for k in n:
		var a := rng.randf() * TAU
		var t := sqrt(rng.randf_range(0.04, 0.8))
		var p := Vector3(cos(a) * r * t, DOME * (1.0 - t * t) - 0.02, sin(a) * r * t)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.3))
		mm.set_instance_transform(k, Transform3D(b, p))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Grass"
	mmi.multimesh = mm
	mmi.material_override = _mat("tuft")
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 100.0
	root.add_child(mmi)

static func _tuft_mesh() -> ArrayMesh:
	if _mats.has("tuft_mesh"):
		return _mats["tuft_mesh"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 5:
		var a := TAU * k / 5.0 + 0.3
		var d := Vector3(cos(a), 0, sin(a))
		var side := d.cross(Vector3.UP) * 0.05
		var tip := d * 0.18 + Vector3(0, 0.45 + 0.1 * (k % 2), 0)
		st.set_normal(Vector3.UP)
		st.set_color(GRASS.darkened(0.25))
		st.add_vertex(-side)
		st.set_color(GRASS.darkened(0.25))
		st.add_vertex(side)
		st.set_color(GRASS.lightened(0.3))
		st.add_vertex(tip)
	var m := st.commit()
	_mats["tuft_mesh"] = m
	return m

static func _tree(v: int) -> Mesh:
	var key := "tree%d" % v
	if not _mats.has(key):
		_mats[key] = VegetationMeshes.tree(9100 + v * 37, 4.2 + v * 0.6, v % 2)
	return _mats[key]

static func _part(parent: Node3D, mesh: Mesh, m: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = at
	parent.add_child(mi)
	return mi

static func _mat(id: String) -> Material:
	if _mats.has(id):
		return _mats[id]
	var m := StandardMaterial3D.new()
	match id:
		"ground":
			m.vertex_color_use_as_albedo = true
			m.vertex_color_is_srgb = true
			m.roughness = 0.95
		"tuft":
			m.vertex_color_use_as_albedo = true
			m.vertex_color_is_srgb = true
			m.roughness = 1.0
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"crystal":
			m.albedo_color = Color(0.6, 0.85, 1.0)
			m.roughness = 0.15
			m.emission_enabled = true
			m.emission = Color(0.45, 0.78, 1.0)
			m.emission_energy_multiplier = 1.2
		"root":
			m.albedo_color = Color(0.36, 0.27, 0.2)
			m.roughness = 0.95
		"rock":
			m.albedo_color = Color(0.78, 0.8, 0.84)
			m.roughness = 0.9
		"under":
			m.albedo_color = UNDER
			m.roughness = 0.95
		"far":
			m.albedo_color = Color(0.66, 0.72, 0.82)
			m.roughness = 1.0
		"far_top":
			m.albedo_color = Color(0.62, 0.74, 0.62)
			m.roughness = 1.0
		"wind":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.92, 0.97, 1.0, 0.28)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"wind_glow":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.75, 0.92, 1.0, 0.07)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"wind_foot":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.7, 0.92, 1.0, 0.35)
		"speck":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.95, 0.98, 1.0, 0.7)
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		"ring":
			m.albedo_color = Color(0.75, 0.95, 1.0)
			m.emission_enabled = true
			m.emission = Color(0.55, 0.9, 1.0)
			m.emission_energy_multiplier = 2.2
			m.roughness = 0.3
		"line":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(1.0, 1.0, 1.0, 0.22)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[id] = m
	return m

# --- the sky around ----------------------------------------------------------------------------

func _cloud_sea() -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = noise
	tex.generate_mipmaps = true
	for k in 2:
		var mi := MeshInstance3D.new()
		mi.name = "Clouds%d" % k
		var pm := PlaneMesh.new()
		pm.size = Vector2(3000, 3000)
		mi.mesh = pm
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/cloud_sea.gdshader")
		sm.set_shader_parameter("noise_tex", tex)
		if k == 0: # the broken top layer
			sm.set_shader_parameter("alpha", 0.9)
			sm.set_shader_parameter("puff", 0.65)
		else: # the solid layer under it
			sm.set_shader_parameter("alpha", 1.0)
			sm.set_shader_parameter("puff", 0.0)
			sm.set_shader_parameter("scale", 0.0022)
			sm.set_shader_parameter("top_color", Color(0.86, 0.9, 0.98))
			sm.set_shader_parameter("low_color", Color(0.55, 0.62, 0.78))
			sm.render_priority = -1
		mi.material_override = sm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(0, CLOUD_Y - k * 4.0, 0)
		add_child(mi)
		_clouds.append(mi)

## Far island shadows (one joined mesh): islands far away in the haze, never reached.
func _far_islands() -> void:
	var far := Node3D.new()
	far.name = "FarIslands"
	add_child(far)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4505
	var centre := Vector3(50, 0, 165)
	for k in 16:
		var a := TAU * k / 16.0 + rng.randf_range(-0.15, 0.15)
		var d := rng.randf_range(430.0, 780.0)
		var at := centre + Vector3(cos(a) * d, rng.randf_range(-25.0, 45.0), sin(a) * d)
		var rr := rng.randf_range(16.0, 42.0)
		var cone := CylinderMesh.new()
		cone.top_radius = rr
		cone.bottom_radius = rr * 0.08
		cone.height = rr * rng.randf_range(0.9, 1.4)
		cone.radial_segments = 9
		cone.rings = 1
		var c := _part(far, cone, _mat("far"), at - Vector3(0, cone.height * 0.5, 0))
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var cap := CylinderMesh.new()
		cap.top_radius = rr * 0.9
		cap.bottom_radius = rr
		cap.height = rr * 0.12
		cap.radial_segments = 9
		cap.rings = 1
		_part(far, cap, _mat("far_top"), at + Vector3(0, cap.height * 0.5, 0))
	var joined := MeshBaker.bake(far)
	if joined:
		joined.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# --- rising winds and rings ----------------------------------------------------------------------

func _wind(w: Dictionary) -> void:
	var from := SkyLayout.island(w["from"])
	var bottom: float = origin.y + from["at"].y - 1.0
	var top_y: float = origin.y + w["top"]
	var h := top_y - bottom
	var node := Node3D.new()
	node.name = "Wind_" + String(w["id"])
	add_child(node)
	node.global_position = Vector3(origin.x + w["x"], bottom, origin.z + w["z"])
	winds.append({"id": w["id"], "x": origin.x + w["x"], "z": origin.z + w["z"], "bottom": bottom, "top": top_y, "node": node})
	# a faint column, a glowing foot and two slow spiral ribbons
	var col := CylinderMesh.new()
	col.top_radius = SkyLayout.WIND_RADIUS * 0.8
	col.bottom_radius = SkyLayout.WIND_RADIUS
	col.height = h
	col.radial_segments = 16
	col.rings = 1
	col.cap_top = false
	col.cap_bottom = false
	var cm := _part(node, col, _mat("wind_glow"), Vector3(0, h * 0.5, 0))
	cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var foot := CylinderMesh.new()
	foot.top_radius = SkyLayout.WIND_RADIUS
	foot.bottom_radius = SkyLayout.WIND_RADIUS
	foot.height = 0.06
	foot.radial_segments = 20
	var fm := _part(node, foot, _mat("wind_foot"), Vector3(0, 1.08, 0))
	fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var spiral := MeshInstance3D.new()
	spiral.mesh = _spiral_mesh(h)
	spiral.material_override = _mat("wind")
	spiral.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spiral.set_meta("spin", 1.4)
	node.add_child(spiral)
	_spin.append(spiral)
	var p := GPUParticles3D.new()
	p.amount = 40
	p.lifetime = h / 10.0
	p.preprocess = p.lifetime
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = SkyLayout.WIND_RADIUS * 0.85
	pm.emission_ring_inner_radius = 0.6
	pm.emission_ring_height = 1.0
	pm.direction = Vector3.UP
	pm.spread = 4.0
	pm.initial_velocity_min = 9.0
	pm.initial_velocity_max = 11.0
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.6)
	q.material = _mat("speck")
	p.draw_pass_1 = q
	p.visibility_aabb = AABB(Vector3(-5, -1, -5), Vector3(10, h + 3.0, 10))
	p.visibility_range_end = 140.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(p)

## Two ribbons winding up the column, 1 turn per 9 m.
static func _spiral_mesh(h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := int(h / 0.6)
	for band in 2:
		for k in steps:
			var y0 := h * k / steps
			var y1 := h * (k + 1) / steps
			var a0 := y0 / 9.0 * TAU + band * PI
			var a1 := y1 / 9.0 * TAU + band * PI
			var r := SkyLayout.WIND_RADIUS * 0.92
			var p0 := Vector3(cos(a0) * r, y0, sin(a0) * r)
			var p1 := Vector3(cos(a1) * r, y1, sin(a1) * r)
			var up := Vector3(0, 0.35, 0)
			for v in [p0, p1, p0 + up, p1, p1 + up, p0 + up]:
				st.set_normal(Vector3(v.x, 0, v.z).normalized())
				st.add_vertex(v)
	return st.commit()

func _ring(r: Dictionary) -> void:
	var node := Node3D.new()
	node.name = "Ring%d" % rings.size()
	add_child(node)
	node.global_position = origin + r["at"]
	node.rotation.y = r["yaw"]
	var tm := TorusMesh.new()
	tm.inner_radius = SkyLayout.RING_RADIUS - 0.35
	tm.outer_radius = SkyLayout.RING_RADIUS
	tm.rings = 32
	tm.ring_segments = 8
	var mi := _part(node, tm, _mat("ring"), Vector3.ZERO)
	mi.rotation.x = PI * 0.5 # the hole faces along the way
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in 4: # small feathers of light around it
		var pm := PrismMesh.new()
		pm.size = Vector3(0.25, 0.7, 0.08)
		var a := TAU * k / 4.0 + PI * 0.25
		var f := _part(node, pm, _mat("ring"), Vector3(cos(a) * (SkyLayout.RING_RADIUS + 0.45), sin(a) * (SkyLayout.RING_RADIUS + 0.45), 0))
		f.rotation.z = a - PI * 0.5
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rings.append({"at": origin + r["at"], "node": node})

# --- drifting wind lines around the hero ---------------------------------------------------------

func _wind_lines() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2(3.2, 0.04)
	mm.mesh = q
	mm.instance_count = 24
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for k in 24:
		_line_off.append(Vector3(rng.randf_range(-30, 30), rng.randf_range(-6, 10), rng.randf_range(-30, 30)))
	_lines = MultiMeshInstance3D.new()
	_lines.name = "WindLines"
	_lines.multimesh = mm
	_lines.material_override = _mat("line")
	_lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lines)

func _move_lines(hero: Vector3, delta: float) -> void:
	if _lines == null:
		return
	_lines.global_position = hero
	var mm := _lines.multimesh
	for k in _line_off.size():
		var o: Vector3 = _line_off[k]
		o.x += delta * (5.0 + (k % 5))
		if o.x > 30.0:
			o.x -= 60.0
		_line_off[k] = o
		var fade := 1.0 - absf(o.x) / 30.0
		mm.set_instance_transform(k, Transform3D(Basis.IDENTITY.scaled(Vector3(maxf(fade, 0.05), 1.0, 1.0)), o))

## Things RealmRun adds that should turn, bob or rise (vanes, stepping stones, the reverse falls).
func add_spin(n: Node3D, speed: float) -> void:
	n.set_meta("spin", speed)
	_spin.append(n)

func add_bob(n: Node3D) -> void:
	_bob.append([n, n.position.y, randf() * TAU])

func add_rise(n: Node3D, height: float) -> void:
	_rise.append([n, n.position.y, height, randf() * height])

# --- cloud steps (雲踏み) -------------------------------------------------------------------------

## Small clouds between w1 and the islet behind the clouds. They hold the hero only with 雲踏み,
## and only for SkyLayout.CLOUD_HOLD s at a time, then thin away and come back.
func _cloud_steps() -> void:
	for s in SkyLayout.cloud_steps():
		var node := Node3D.new()
		node.name = "CloudStep%d" % steps.size()
		add_child(node)
		node.position = s["at"]
		var p := SkyParts.cloud_puffs(SkyLayout.CLOUD_R)
		node.add_child(p["root"])
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = SkyLayout.CLOUD_R
		cyl.height = 0.6
		cs.shape = cyl
		cs.position = Vector3(0, -0.3, 0)
		cs.disabled = true
		body.add_child(cs)
		node.add_child(body)
		steps.append({"at": origin + s["at"], "node": node, "puffs": p["root"], "shape": cs, "mat": p["mat"], "hold": 0.0, "off": 0.0, "k": s["k"]})
	set_step_power(false)

func set_step_power(on: bool) -> void:
	step_power = on
	for c in steps:
		_step_look(c)

## Whether the cloud step `c` holds the hero now.
static func step_solid(c: Dictionary, power: bool) -> bool:
	return power and float(c["off"]) <= 0.0

func _step_look(c: Dictionary) -> void:
	var solid := step_solid(c, step_power)
	(c["shape"] as CollisionShape3D).disabled = not solid
	var m: StandardMaterial3D = c["mat"]
	var a := 0.9 if solid else (0.12 if float(c["off"]) > 0.0 else 0.35)
	if solid and float(c["hold"]) > 0.0:
		a = lerpf(0.9, 0.45, float(c["hold"]) / SkyLayout.CLOUD_HOLD)
	m.albedo_color.a = a
	m.emission_energy_multiplier = 0.45 if solid else 0.05

## Counts how long the hero stands on each cloud; thins it away after CLOUD_HOLD, back after CLOUD_BACK.
static func step_tick(c: Dictionary, on_it: bool, power: bool, delta: float) -> void:
	if float(c["off"]) > 0.0:
		c["off"] = maxf(float(c["off"]) - delta, 0.0)
		return
	if power and on_it:
		c["hold"] = float(c["hold"]) + delta
		if c["hold"] >= SkyLayout.CLOUD_HOLD:
			c["hold"] = 0.0
			c["off"] = SkyLayout.CLOUD_BACK
	else:
		c["hold"] = maxf(float(c["hold"]) - delta * 0.5, 0.0)

func _tick_steps(hero: Vector3, delta: float) -> void:
	for c in steps:
		var at: Vector3 = c["at"]
		var on_it := Vector2(hero.x - at.x, hero.z - at.z).length() < SkyLayout.CLOUD_R + 0.3 and absf(hero.y - at.y) < 0.7
		step_tick(c, on_it, step_power, delta)
		_step_look(c)
		var n: Node3D = c["puffs"]
		n.position.y = sin(_t * 1.1 + c["k"]) * 0.12 - float(c["hold"]) * 0.12
