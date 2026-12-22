class_name DeepRealm
extends Node3D
## 深海領域 (4-7) as seen and used: the valley's floor (one height field for collision, one mesh
## per part), the surface overhead and the light shafts of the shallows, coral, kelp and rocks
## (MultiMesh in chunks), the air domes with their shrines, bubble pillars, currents, the sunken
## tower (the gate of 沈み灯の塔), the arch and the water clock, the water valve, lighthouse corals,
## the round door and 記憶の間. Also the hero's small light and the water's colour by depth.
## RealmRun owns saving, breath, chests, finds, monsters and the guardian's reward.

const FLOOR_SHADER := preload("res://shaders/deep_floor.gdshader")
const SURFACE_SHADER := preload("res://shaders/deep_surface.gdshader")
const KELP_SHADER := preload("res://shaders/deep_kelp.gdshader")
const CHUNK := 48.0
const ENV_EASE := 1.5 ## the water's colour follows the depth over about 2 s

var origin := Vector3.ZERO
var run: RealmRun
var player: Player
var sections := {} ## A / B / C -> Node3D (at the realm origin)
var pillars: Array = [] ## local positions of the pillars standing
var lamp: OmniLight3D
var door := {}
var door_open := false
var depth_k := 0.0 ## 0 the shallows … 1 the blue … 2 the dark (eased)
var tower_gate := Vector3.ZERO ## local: where to stand before the gate of 沈み灯の塔
var _door_t := -1.0
var _valve := {}
var _t := 0.0

static var _heights := PackedFloat32Array()

static func heights() -> PackedFloat32Array:
	if _heights.is_empty():
		_heights = DeepLayout.heights()
	return _heights

## The water's look at depth `k` (0 / 1 / 2 = A / B / C): [fog strength (depth fog), ambient
## colour, ambient energy, fog colour, background, sun energy, fog begin, fog end (m)].
static func water_look(k: float) -> Array:
	var A := [0.9, Color(0.10, 0.40, 0.52), 0.9, Color(0.07, 0.30, 0.38), Color(0.04, 0.20, 0.27), 0.9, 6.0, 95.0]
	var B := [0.96, Color(0.05, 0.18, 0.30), 0.5, Color(0.03, 0.13, 0.21), Color(0.015, 0.08, 0.13), 0.25, 3.0, 55.0]
	var C := [1.0, Color(0.04, 0.09, 0.16), 0.45, Color(0.01, 0.04, 0.07), Color(0.008, 0.025, 0.045), 0.0, 2.0, 30.0]
	var a: Array = A if k < 1.0 else B
	var b: Array = B if k < 1.0 else C
	var t := clampf(k if k < 1.0 else k - 1.0, 0.0, 1.0)
	var out := []
	for i in a.size():
		out.append(lerp(a[i], b[i], t))
	return out

## The depth value the water's look aims for at height `y` (realm space).
static func depth_target(y: float) -> float:
	if y > -20.0:
		return 0.0
	if y > -45.0:
		return (-20.0 - y) / 25.0
	return 1.0 + clampf((-45.0 - y) / 30.0, 0.0, 1.0)

func build(p_origin: Vector3, p_run: RealmRun) -> void:
	origin = p_origin
	run = p_run
	player = run.player
	global_position = origin
	for s in DeepLayout.SECTIONS:
		var n := Node3D.new()
		n.name = "Part_" + String(s[0])
		add_child(n)
		sections[s[0]] = n
	_build_floor()
	_build_surface()
	_scatter()
	_build_domes()
	_build_pillars()
	_build_currents()
	_build_landmarks()
	door_open = &"door" in state()["devices"]
	if door_open:
		_set_door(1.0)
	lamp = OmniLight3D.new()
	lamp.name = "HeroLamp"
	lamp.light_color = Color(0.7, 0.9, 1.0)
	lamp.light_energy = 1.6
	lamp.omni_range = 13.0
	lamp.shadow_enabled = false
	add_child(lamp)
	depth_k = depth_target(player.global_position.y - origin.y)

func state() -> Dictionary:
	return run.state(&"deep")

func _section_of(x: float) -> Node3D:
	for s in DeepLayout.SECTIONS:
		if x < s[2]:
			return sections[s[0]]
	return sections[&"C"]

# --- the floor ---------------------------------------------------------------------------------

func _build_floor() -> void:
	var h := heights()
	var nx := DeepLayout.NX
	var nz := DeepLayout.NZ
	var cell := DeepLayout.CELL
	var body := StaticBody3D.new()
	body.name = "Floor"
	add_child(body)
	var shape := HeightMapShape3D.new()
	shape.map_width = nx
	shape.map_depth = nz
	shape.map_data = h
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(DeepLayout.X0 + (nx - 1) * cell * 0.5, 0, DeepLayout.Z0 + (nz - 1) * cell * 0.5)
	cs.scale = Vector3(cell, 1.0, cell)
	body.add_child(cs)
	var fm := ShaderMaterial.new()
	fm.shader = FLOOR_SHADER
	fm.set_shader_parameter("origin_y", origin.y)
	for s in DeepLayout.SECTIONS:
		var i0 := clampi(int((float(s[1]) - DeepLayout.X0) / cell), 0, nx - 1)
		var i1 := clampi(int((float(s[2]) - DeepLayout.X0) / cell), 0, nx - 1)
		var mesh := _floor_mesh(h, i0, i1)
		if mesh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = fm
		sections[s[0]].add_child(mi)

func _floor_mesh(h: PackedFloat32Array, i0: int, i1: int) -> ArrayMesh:
	var nx := DeepLayout.NX
	var nz := DeepLayout.NZ
	var cell := DeepLayout.CELL
	var top := DeepLayout.OUTSIDE_Y - 0.01
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := i1 - i0 + 1
	for j in nz:
		for i in range(i0, i1 + 1):
			var x := DeepLayout.X0 + i * cell
			var z := DeepLayout.Z0 + j * cell
			var y := h[j * nx + i]
			st.set_color(_floor_colour(x, z, y))
			st.add_vertex(Vector3(x, y, z))
	var any := false
	for j in nz - 1:
		for i in range(i0, i1):
			var a := j * nx + i
			if h[a] >= top and h[a + 1] >= top and h[a + nx] >= top and h[a + nx + 1] >= top:
				continue # the hidden top of the rock round the valley
			var la := j * w + (i - i0)
			st.add_index(la)
			st.add_index(la + 1)
			st.add_index(la + w)
			st.add_index(la + 1)
			st.add_index(la + w + 1)
			st.add_index(la + w)
			any = true
	if not any:
		return null
	st.generate_normals()
	return st.commit()

static func _floor_colour(x: float, z: float, y: float) -> Color:
	var sand := Color(0.55, 0.6, 0.5)
	var blue := Color(0.25, 0.38, 0.42)
	var dark := Color(0.10, 0.14, 0.20)
	var c: Color
	if y > -30.0:
		c = sand.lerp(blue, clampf((-y - 18.0) / 14.0, 0.0, 1.0) * 0.25)
	elif y > -62.0:
		c = sand.lerp(blue, clampf((-y - 26.0) / 14.0, 0.0, 1.0))
	else:
		c = blue.lerp(dark, clampf((-y - 60.0) / 22.0, 0.0, 1.0))
	var d := DeepLayout.inside(x, z)
	if d > 0.0: # the walls: grey-blue rock, darker the deeper the valley at its foot
		var rock := Color(0.26, 0.3, 0.33).lerp(Color(0.1, 0.12, 0.17), clampf((-DeepLayout.floor_y(x, z) - 20.0) / 70.0, 0.0, 1.0))
		c = c.lerp(rock, clampf(d / 4.0, 0.0, 1.0))
	var n := sin(x * 0.7 + z * 0.3) * sin(z * 0.9 - x * 0.2)
	return c * (0.92 + n * 0.08)

# --- the surface and the shafts of light -------------------------------------------------------

func _build_surface() -> void:
	var a: Node3D = sections[&"A"]
	var q := PlaneMesh.new()
	q.size = Vector2(200, 130)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	var sm := ShaderMaterial.new()
	sm.shader = SURFACE_SHADER
	mi.material_override = sm
	mi.position = Vector3(20, DeepLayout.SURFACE, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	a.add_child(mi)
	var b := MeshInstance3D.new() # over the corridor, darker
	var q2 := PlaneMesh.new()
	q2.size = Vector2(120, 150)
	b.mesh = q2
	var sm2 := ShaderMaterial.new()
	sm2.shader = SURFACE_SHADER
	sm2.set_shader_parameter("tint", Color(0.25, 0.55, 0.7, 0.35))
	b.material_override = sm2
	b.position = Vector3(150, DeepLayout.SURFACE, 60)
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sections[&"B"].add_child(b)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7401
	for i in 6: # the shafts of daylight in the shallows
		var x := rng.randf_range(-50.0, 100.0)
		var z := rng.randf_range(-40.0, 40.0)
		var fl := DeepLayout.floor_y(x, z)
		var hh := -fl
		var cone := DeepParts.cyl(0.6, rng.randf_range(4.0, 7.0), hh, 16)
		var s := MeshInstance3D.new()
		s.mesh = cone
		s.material_override = DeepParts.mat("shaft")
		s.position = Vector3(x, fl * 0.5, z)
		s.rotation = Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		a.add_child(s)

# --- coral, kelp, rocks and glowing things (MultiMesh, in chunks) ------------------------------

func _scatter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4707
	var lists := {} # [kind, chunk] -> transforms
	var add := func(kind: String, p: Vector3, b: Basis) -> void:
		var key := [kind, Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))]
		if not lists.has(key):
			lists[key] = []
		lists[key].append(Transform3D(b, p))
	var tries := 0
	var n_coral := 0
	var n_kelp := 0
	var n_rock := 0
	var n_glow := 0
	while tries < 6000 and (n_coral < 260 or n_kelp < 220 or n_rock < 380 or n_glow < 200):
		tries += 1
		var x := rng.randf_range(-80.0, 320.0)
		var z := rng.randf_range(-70.0, 235.0)
		var d := DeepLayout.inside(x, z)
		if d > 2.0:
			continue
		if not _clear(x, z):
			continue
		var y := DeepLayout.floor_y(x, z)
		var yaw := Basis(Vector3.UP, rng.randf() * TAU)
		var near_wall := d > -10.0
		if near_wall and n_rock < 380:
			var s := rng.randf_range(0.8, 3.2)
			add.call("rock", Vector3(x, y - 0.3, z), yaw.scaled(Vector3(s, s * rng.randf_range(0.6, 1.2), s)))
			n_rock += 1
		elif y > -30.0 and rng.randf() < 0.55 and n_coral < 260:
			var s2 := rng.randf_range(0.7, 1.8)
			add.call("coral%d" % (rng.randi() % 3), Vector3(x, y, z), yaw.scaled(Vector3.ONE * s2))
			n_coral += 1
		elif y > -34.0 and n_kelp < 220:
			for k in rng.randi_range(3, 7): # kelp grows in clumps
				var kp := Vector3(x + rng.randf_range(-2.5, 2.5), 0, z + rng.randf_range(-2.5, 2.5))
				kp.y = DeepLayout.floor_y(kp.x, kp.z)
				add.call("kelp", kp, Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1, rng.randf_range(0.7, 1.5), 1)))
				n_kelp += 1
		elif y < -36.0 and n_glow < 200:
			var s3 := rng.randf_range(0.5, 1.4)
			add.call("glow" if y < -60.0 else "coral2", Vector3(x, y, z), yaw.scaled(Vector3.ONE * s3))
			n_glow += 1
		elif n_rock < 380:
			var s4 := rng.randf_range(0.5, 1.6)
			add.call("rock", Vector3(x, y - 0.2, z), yaw.scaled(Vector3(s4, s4 * 0.7, s4)))
			n_rock += 1
	# the kelp forest (a find): a dense stand round it
	var kf := DeepLayout.find_at(&"deep_kelp")
	for k in 70:
		var a2 := rng.randf() * TAU
		var r2 := rng.randf_range(2.0, 13.0)
		var kp2 := Vector3(kf.x + cos(a2) * r2, 0, kf.z + sin(a2) * r2)
		kp2.y = DeepLayout.floor_y(kp2.x, kp2.z)
		add.call("kelp", kp2, Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.2, rng.randf_range(1.2, 2.0), 1.2)))
	var meshes := {"rock": DeepParts.rock_mesh(), "coral0": DeepParts.coral_mesh(11), "coral1": DeepParts.coral_mesh(23),
		"coral2": DeepParts.coral_mesh(37), "kelp": DeepParts.kelp_mesh(6.0), "glow": DeepParts.coral_mesh(41)}
	var km := ShaderMaterial.new()
	km.shader = KELP_SHADER
	var mats := {"rock": DeepParts.mat("rock"), "coral0": DeepParts.mat("coral_pink"), "coral1": DeepParts.mat("coral_orange"),
		"coral2": DeepParts.mat("coral_violet"), "kelp": km, "glow": DeepParts.mat("glow_violet")}
	for key in lists:
		var kind: String = key[0]
		var list: Array = lists[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[kind]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mats[kind]
		var c: Vector2i = key[1]
		var cx := (c.x + 0.5) * CHUNK
		var deep := DeepLayout.floor_y(cx, (c.y + 0.5) * CHUNK) < -45.0
		mi.visibility_range_end = 70.0 if deep else 130.0
		mi.visibility_range_end_margin = 10.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if kind != "rock":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_section_of(cx).add_child(mi)

## Kept clear of the domes, the door, the tower and the finds.
static func _clear(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	for s in DeepLayout.SHRINES:
		if p.distance_to(Vector2(s["at"].x, s["at"].z)) < DeepLayout.DOME_R + 2.0:
			return false
	if p.distance_to(Vector2(DeepLayout.HALL.x, DeepLayout.HALL.z)) < DeepLayout.HALL_R + 2.0:
		return false
	if p.distance_to(Vector2(DeepLayout.DOOR.x, DeepLayout.DOOR.z)) < 10.0:
		return false
	if p.distance_to(Vector2(DeepLayout.TOWER.x, DeepLayout.TOWER.z)) < 10.0:
		return false
	for f in DeepLayout.FINDS:
		if p.distance_to(f["at"]) < 4.0:
			return false
	for c in DeepLayout.CHESTS:
		if p.distance_to(c["at"]) < 3.0:
			return false
	return true

# --- domes, pillars, currents ------------------------------------------------------------------

func _build_domes() -> void:
	for s in DeepLayout.SHRINES:
		var id: StringName = s["id"]
		var at: Vector3 = s["at"]
		var root := Node3D.new()
		root.name = "Dome_" + String(id)
		root.position = at
		_section_of(at.x).add_child(root)
		root.add_child(DeepParts.dome(DeepLayout.DOME_R))
		# the shrine on one side, the way out on the other: the middle stays clear for the camera
		var out_dir := _way_on(id)
		var side := Vector3(out_dir.z, 0, -out_dir.x)
		var sh := DeepParts.shrine_stone()
		sh["root"].position = side * 3.4
		root.add_child(sh["root"])
		var rest := Interactable.make("休む（泡の祠）", 2.8, func(): run._rest(id))
		rest.position = Vector3(0, 1.0, 0)
		sh["root"].add_child(rest)
		var gate := DeepParts.exit_gate()
		gate.position = -side * 4.4
		gate.rotation.y = atan2(side.x, side.z)
		root.add_child(gate)
		var out := Interactable.make("外へ出る", 2.4, func(): run.leave())
		out.position = Vector3(0, 1.0, 0.5)
		gate.add_child(out)
	# 記憶の間
	var hall := Node3D.new()
	hall.name = "Hall"
	hall.position = DeepLayout.HALL
	sections[&"C"].add_child(hall)
	hall.add_child(DeepParts.dome(DeepLayout.HALL_R, "glass_hall"))
	for i in 3: # a spiral of glowing inlay on the floor, turning in toward the guardian
		for k in 14:
			var t := float(k) / 14.0
			var a2 := TAU * (t * 1.3 + i / 3.0)
			var rr := lerpf(4.0, DeepLayout.HALL_R - 4.0, t)
			var tile := MeshInstance3D.new()
			tile.mesh = DeepParts.box(Vector3(1.3, 0.05, 0.45))
			tile.material_override = DeepParts.mat("glow_soft")
			tile.position = Vector3(cos(a2) * rr, 0.08, sin(a2) * rr)
			tile.rotation.y = -a2
			tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			hall.add_child(tile)
	var stand := DeepParts.altar_stand()
	stand.position = DeepLayout.ALTAR_STAND - DeepLayout.HALL
	hall.add_child(stand)
	var hl := OmniLight3D.new()
	hl.light_color = Color(0.55, 0.85, 1.0)
	hl.light_energy = 1.6
	hl.omni_range = 34.0
	hl.position = Vector3(0, 14.0, 0)
	hall.add_child(hl)
	for i in 8: # pillars of pale coral round the hall's rim
		var a := TAU * i / 8.0
		var c := MeshInstance3D.new()
		c.mesh = DeepParts.cyl(0.5, 0.8, 9.0, 10)
		c.material_override = DeepParts.mat("coral_violet")
		c.position = Vector3(cos(a) * (DeepLayout.HALL_R - 3.0), 4.5, sin(a) * (DeepLayout.HALL_R - 3.0))
		hall.add_child(c)
		var g := MeshInstance3D.new()
		g.mesh = DeepParts.sph(0.45, 10)
		g.material_override = DeepParts.mat("glow")
		g.position = c.position + Vector3(0, 4.8, 0)
		hall.add_child(g)

## The way out of a dome toward the next part (flat).
func _way_on(id: StringName) -> Vector3:
	return Vector3(1, 0, 0.15).normalized() if id == &"dome_a" else Vector3(0.6, 0, 0.8).normalized()

func _build_pillars() -> void:
	pillars = DeepLayout.pillars(&"valve" in state()["devices"])
	for i in pillars.size():
		_add_pillar(pillars[i], i == 1)

func _add_pillar(lp: Vector3, big: bool) -> void:
	var n := DeepParts.pillar(big)
	n.position = Vector3(lp.x, DeepLayout.floor_y(lp.x, lp.z), lp.z)
	_section_of(lp.x).add_child(n)

## The water valve was turned: the extra pillars rise along the main way.
func add_extra_pillars() -> void:
	for p in DeepLayout.extra_pillars():
		pillars.append(p)
		_add_pillar(p, false)

func _build_currents() -> void:
	var dir := DeepLayout.current_dir()
	for i in DeepLayout.CURRENTS.size():
		var n := DeepParts.current(DeepLayout.CURRENT_SIZE)
		n.position = DeepLayout.current_at(i)
		n.rotation.y = atan2(dir.x, dir.z)
		sections[&"B"].add_child(n)

# --- landmarks ---------------------------------------------------------------------------------

func _build_landmarks() -> void:
	var b: Node3D = sections[&"B"]
	var dir := DeepLayout.current_dir()
	# the sunken tower and the gate of 沈み灯の塔 (facing back up the corridor)
	var tw := DeepParts.tower()
	var troot: Node3D = tw["root"]
	troot.name = "SunkenTower"
	troot.position = Vector3(DeepLayout.TOWER.x, DeepLayout.floor_y(DeepLayout.TOWER.x, DeepLayout.TOWER.z) - 0.5, DeepLayout.TOWER.z)
	troot.rotation.y = -PI * 0.5
	troot.rotation.z = 0.04
	b.add_child(troot)
	tower_gate = troot.position + Basis(Vector3.UP, troot.rotation.y) * (tw["door"] as Vector3) + Vector3(0, 0.6, 0)
	var gi := Interactable.make("入る：" + DungeonSites.DEEP_NAME, 3.2, func():
		run.world.dungeons.enter_deep(origin + tower_gate + Vector3(0, 0.3, 0)))
	gi.position = Vector3(0, 1.5, 5.6)
	troot.add_child(gi)
	# the arch over the water clock
	var ar := DeepParts.arch()
	ar.position = Vector3(DeepLayout.ARCH.x, DeepLayout.floor_y(DeepLayout.ARCH.x, DeepLayout.ARCH.z) - 0.5, DeepLayout.ARCH.z)
	ar.rotation.y = atan2(dir.x, dir.z) + PI * 0.5
	b.add_child(ar)
	# the water valve (考古学 Lv9)
	var on: bool = &"valve" in state()["devices"]
	_valve = DeepParts.valve()
	var vroot: Node3D = _valve["root"]
	vroot.position = Vector3(DeepLayout.VALVE.x, DeepLayout.floor_y(DeepLayout.VALVE.x, DeepLayout.VALVE.z), DeepLayout.VALVE.z)
	b.add_child(vroot)
	if on:
		DeepParts.open_valve(_valve)
	else:
		var vi := Interactable.make("回す（水の弁）", 2.6, func(): run._deep_valve())
		vi.position = Vector3(0, 1.4, 0)
		vroot.add_child(vi)
	# lighthouse corals
	for p in DeepLayout.BEACONS:
		var bc := DeepParts.beacon()
		bc.position = Vector3(p.x, DeepLayout.floor_y(p.x, p.z) - 0.2, p.z)
		sections[&"C"].add_child(bc)
	# the door without a key
	door = DeepParts.door()
	var droot: Node3D = door["root"]
	droot.name = "RoundDoor"
	droot.position = DeepLayout.DOOR
	var to_hall := DeepLayout.HALL - DeepLayout.DOOR
	droot.rotation.y = atan2(to_hall.x, to_hall.z)
	sections[&"C"].add_child(droot)
	if not door_open:
		var di := Interactable.make("押す（鍵のない扉）", 3.4, func(): push_door())
		di.position = Vector3(0, 1.2, -2.6)
		droot.add_child(di)

func valve_turned() -> void:
	DeepParts.open_valve(_valve)
	for n in (_valve["root"] as Node3D).get_children():
		if n is Interactable:
			n.queue_free()
	add_extra_pillars()

## [E] at the door: it rolls aside over 3 s (and stays open: saved).
func push_door() -> void:
	if door_open or _door_t >= 0.0:
		return
	_door_t = 0.0
	run.progress.add_to(&"deep", "devices", &"door")
	for n in (door["root"] as Node3D).get_children():
		if n is Interactable:
			n.queue_free()
	player.play_oneshot("Push", 1.2)
	run._toast("扉が、ゆっくりと転がりはじめた……")

func _set_door(k: float) -> void:
	var disc: Node3D = door["disc"]
	disc.position.x = DeepLayout.DOOR_R * 2.1 * k
	disc.rotation.z = -k * PI * 1.3
	if k >= 1.0:
		door_open = true
		(door["slab"] as CollisionShape3D).disabled = true
		(door["rim"] as StandardMaterial3D).emission_energy_multiplier = 1.2

# --- every frame -------------------------------------------------------------------------------

func update(hero: Vector3, delta: float) -> void:
	_t += delta
	var lp := hero - origin
	depth_k = lerpf(depth_k, depth_target(lp.y), clampf(delta * ENV_EASE, 0.0, 1.0)) if delta > 0.0 else depth_target(lp.y)
	var env: EnvironmentController = run.world.env
	env.deep_look = water_look(depth_k)
	env.deep_hall = DeepLayout.dome_at(lp) == &"hall"
	for s in DeepLayout.SECTIONS:
		var dx := maxf(maxf(float(s[1]) - lp.x, lp.x - float(s[2])), 0.0)
		var n: Node3D = sections[s[0]]
		var on := dx < RealmData.HIDE_FAR
		if n.visible != on:
			n.visible = on
	if _door_t >= 0.0 and not door_open:
		_door_t += delta
		_set_door(clampf(_door_t / DeepLayout.DOOR_OPEN_TIME, 0.0, 1.0))
		if door_open:
			run._toast("扉が開いた。奥に、空気の満ちた広間がある")
	lamp.visible = lp.y < -22.0
	lamp.global_position = hero + Vector3(0, 2.6, 0) - player.facing() * 0.5 # over the shoulder: lights the hero and the way

## Monster groups for RealmSpawner: [id, world centre, spots, tier].
func spawn_groups() -> Array:
	var out := []
	for g in DeepLayout.GROUPS:
		var spots := []
		for s in DeepLayout.monster_spots(g):
			spots.append({"sp": s["sp"], "guard": false, "at": origin + s["at"], "fence": s["fence"]})
		out.append([g[0], origin + g[2], spots, DeepLayout.tier(g[1])])
	return out

## Air domes a swimmer keeps out of: [[centre (world), radius], ...].
func keep_out() -> Array:
	var out := []
	for s in DeepLayout.SHRINES:
		out.append([origin + s["at"], DeepLayout.DOME_R])
	out.append([origin + DeepLayout.HALL, DeepLayout.HALL_R])
	return out
