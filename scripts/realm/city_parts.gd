class_name CityParts
extends RefCounted
## The things of 忘却都市 built from simple shapes (plain parts are joined per material): the
## steles, the seal stands of the altars, the four-socket door, the valve and the lever, the
## naming stone, the archive's sealed door, the gate of 忘れ路の地下, the bonfire, the six finds and
## the thread lamps of the undercroft. Moving parts are returned for CityRealm to animate.

static var _m := {}

static func mat(id: String) -> StandardMaterial3D:
	if _m.has(id):
		return _m[id]
	var m: StandardMaterial3D
	match id:
		"wall":
			m = DungeonFloor.sky_marble(Color(0.52, 0.52, 0.58), false)
		"floor":
			m = DungeonFloor.sky_marble(Color(0.44, 0.45, 0.52), true)
		"dark":
			m = DungeonFloor.sky_marble(Color(0.38, 0.4, 0.48), false)
		_:
			m = StandardMaterial3D.new()
			m.roughness = 0.85
	match id:
		"roof":
			m.albedo_color = Color(0.3, 0.27, 0.38)
			m.roughness = 0.7
		"gold":
			m.albedo_color = Color(0.95, 0.78, 0.42)
			m.metallic = 0.6
			m.roughness = 0.35
			m.emission_enabled = true # a faint glow of its own: gold, not brown, under the dim light
			m.emission = Color(1.0, 0.76, 0.32)
			m.emission_energy_multiplier = 0.35
		"weave":
			m.albedo_color = Color(0.7, 0.85, 1.0)
			m.emission_enabled = true
			m.emission = Color(0.7, 0.85, 1.0)
			m.emission_energy_multiplier = 1.2
		"glow":
			m.albedo_color = Color(0.8, 0.9, 1.0)
			m.emission_enabled = true
			m.emission = Color(0.7, 0.85, 1.0)
			m.emission_energy_multiplier = 2.4
		"fire":
			m.albedo_color = Color(1.0, 0.7, 0.35)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.55, 0.2)
			m.emission_energy_multiplier = 4.0
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		"ember":
			m.albedo_color = Color(0.25, 0.12, 0.08)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.4, 0.15)
			m.emission_energy_multiplier = 1.5
		"black":
			m.albedo_color = Color(0.02, 0.02, 0.04)
			m.roughness = 1.0
		"wood":
			m.albedo_color = Color(0.36, 0.27, 0.2)
		"cloth":
			m.albedo_color = Color(0.55, 0.5, 0.7)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"thread":
			m.albedo_color = Color(1.0, 0.9, 0.6)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.8, 0.45)
			m.emission_energy_multiplier = 1.6
		"thread_off":
			m.albedo_color = Color(0.5, 0.45, 0.4)
		"flower":
			m.albedo_color = Color(0.95, 0.95, 0.9)
			m.emission_enabled = true
			m.emission = Color(0.8, 0.85, 1.0)
			m.emission_energy_multiplier = 0.4
		"stem":
			m.albedo_color = Color(0.4, 0.5, 0.42)
		"root":
			m.albedo_color = Color(0.32, 0.25, 0.2)
			m.roughness = 0.95
		"leaf":
			m.albedo_color = Color(0.35, 0.45, 0.35)
		"shadow":
			m.albedo_color = Color(0.05, 0.05, 0.1, 0.65)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		"seal_off":
			m.albedo_color = Color(0.4, 0.42, 0.5)
			m.metallic = 0.3
		"seal_on":
			m.albedo_color = Color(1.0, 0.85, 0.5)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.78, 0.4)
			m.emission_energy_multiplier = 3.0
	_m[id] = m
	return m

static func box(p: Node3D, size: Vector3, m: Material, at: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	return SkyParts.box(p, size, m, at, rot)

static func cyl(p: Node3D, top: float, bottom: float, h: float, m: Material, at: Vector3, segs := 12, rot := Vector3.ZERO) -> MeshInstance3D:
	return SkyParts.cyl(p, top, bottom, h, m, at, segs, rot)

static func ball(p: Node3D, r: float, m: Material, at: Vector3, sc := Vector3.ONE) -> MeshInstance3D:
	return SkyParts.ball(p, r, m, at, sc)

static func solid(root: Node3D, size: Vector3, at: Vector3) -> void:
	SkyParts._solid(root, size, at)

static func _ring(p: Node3D, inner: float, outer: float, m: Material, at: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 24
	t.ring_segments = 8
	return SkyParts._put(p, t, m, at, rot)

## A stele: a tall slab of dark stone on a step, gold along the top, the weave cut into its face
## (it glows once read). `great`: the great stele of the plaza. Returns {"root", "face": material}.
static func stele(great: bool, read: bool) -> Dictionary:
	var root := Node3D.new()
	var w := 4.2 if great else 1.3
	var h := 5.2 if great else 2.3
	var t := 1.2 if great else 0.4
	box(root, Vector3(w + 0.8, 0.35, t + 0.8), mat("dark"), Vector3(0, 0.17, 0))
	box(root, Vector3(w, h, t), mat("dark"), Vector3(0, 0.35 + h * 0.5, 0))
	box(root, Vector3(w + 0.2, 0.18, t + 0.2), mat("gold"), Vector3(0, 0.35 + h, 0))
	solid(root, Vector3(w, h + 0.35, t), Vector3(0, (h + 0.35) * 0.5, 0))
	MeshBaker.bake(root)
	var face := StandardMaterial3D.new()
	face.albedo_color = Color(0.55, 0.65, 0.8)
	face.emission_enabled = true
	face.emission = Color(0.7, 0.85, 1.0)
	face.emission_energy_multiplier = 1.2 if read else 0.05
	for side in [1.0, -1.0]:
		for i in (7 if great else 4):
			var y := 0.35 + h * (0.2 + 0.6 * float(i) / (6.0 if great else 3.0))
			var line := box(root, Vector3(w * (0.5 + 0.3 * ((i * 7) % 3) / 2.0), 0.05, 0.02), face, Vector3(0, y, side * (t * 0.5 + 0.01)))
			line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return {"root": root, "face": face}

## The seal stand of an altar: a round stone foot, a gold ring over it and a floating disc of
## light. `taken`: the seal was already received (the ring glows gold). Returns {"root", "disc", "ring"}.
static func seal_stand(taken: bool) -> Dictionary:
	var root := Node3D.new()
	cyl(root, 1.4, 1.7, 0.4, mat("dark"), Vector3(0, 0.2, 0), 16)
	cyl(root, 0.5, 0.65, 1.1, mat("wall"), Vector3(0, 0.95, 0), 12)
	solid(root, Vector3(1.2, 1.5, 1.2), Vector3(0, 0.75, 0))
	MeshBaker.bake(root)
	var ring := _ring(root, 0.55, 0.7, mat("seal_on") if taken else mat("seal_off"), Vector3(0, 1.75, 0), Vector3(PI * 0.5, 0, 0))
	var disc := cyl(root, 0.42, 0.42, 0.06, mat("glow"), Vector3(0, 1.75, 0), 16, Vector3(PI * 0.5, 0, 0))
	disc.visible = not taken
	return {"root": root, "disc": disc, "ring": ring}

## The four-socket door in the middle of the plaza: a round slab on a low dais with four rings set
## in it (lit one by one as seals are placed). Returns {"root", "slab", "rings": [4], "stairs"}.
static func door4() -> Dictionary:
	var root := Node3D.new()
	cyl(root, 6.0, 6.6, 0.5, mat("dark"), Vector3(0, 0.25, 0), 24)
	solid(root, Vector3(9.0, 0.5, 9.0), Vector3(0, 0.25, 0))
	for k in 8: # gold inlay around the edge
		var a := TAU * k / 8.0
		box(root, Vector3(1.4, 0.06, 0.25), mat("gold"), Vector3(cos(a) * 5.4, 0.52, sin(a) * 5.4), Vector3(0, -a + PI * 0.5, 0))
	MeshBaker.bake(root)
	var slab := Node3D.new()
	slab.position = Vector3(0, 0.5, 0)
	root.add_child(slab)
	cyl(slab, 3.6, 3.6, 0.3, mat("wall"), Vector3(0, 0.15, 0), 24)
	var rings := []
	for k in 4:
		var a := TAU * k / 4.0 + PI * 0.25
		rings.append(_ring(slab, 0.45, 0.62, mat("seal_off"), Vector3(cos(a) * 2.2, 0.32, sin(a) * 2.2)))
	cyl(slab, 0.8, 0.8, 0.08, mat("weave"), Vector3(0, 0.33, 0), 16)
	var stairs := Node3D.new() # seen through the open door: steps going down into the dark
	stairs.visible = false
	root.add_child(stairs)
	cyl(stairs, 3.4, 3.4, 0.1, mat("black"), Vector3(0, 0.45, 0), 24)
	for k in 5:
		box(stairs, Vector3(3.0, 0.3, 0.7), mat("wall"), Vector3(0, 0.25 - k * 0.35, -1.6 + k * 0.75))
	return {"root": root, "slab": slab, "rings": rings, "stairs": stairs}

## The valve at the bottom of the basin: a bronze wheel on a stone post. Returns {"root", "wheel"}.
static func valve() -> Dictionary:
	var root := Node3D.new()
	box(root, Vector3(0.8, 1.2, 0.8), mat("dark"), Vector3(0, 0.6, 0))
	solid(root, Vector3(0.8, 1.2, 0.8), Vector3(0, 0.6, 0))
	MeshBaker.bake(root)
	var wheel := Node3D.new()
	wheel.position = Vector3(0, 1.35, 0)
	root.add_child(wheel)
	_ring(wheel, 0.5, 0.62, mat("gold"), Vector3.ZERO)
	for k in 4:
		box(wheel, Vector3(1.0, 0.06, 0.06), mat("gold"), Vector3.ZERO, Vector3(0, TAU * k / 8.0, 0))
	return {"root": root, "wheel": wheel}

## A lever on a stone foot (the pier's). Returns {"root", "arm"}.
static func lever() -> Dictionary:
	var root := Node3D.new()
	box(root, Vector3(0.7, 0.7, 0.5), mat("dark"), Vector3(0, 0.35, 0))
	MeshBaker.bake(root)
	var arm := Node3D.new()
	arm.position = Vector3(0, 0.7, 0)
	arm.rotation.x = -0.6
	root.add_child(arm)
	cyl(arm, 0.05, 0.06, 1.1, mat("gold"), Vector3(0, 0.55, 0), 8)
	ball(arm, 0.12, mat("glow"), Vector3(0, 1.1, 0))
	return {"root": root, "arm": arm}

## The naming stone at the pillar's foot: a low round stone with a palm-shaped hollow that glows.
static func naming_stone() -> Node3D:
	var root := Node3D.new()
	cyl(root, 0.9, 1.1, 0.9, mat("dark"), Vector3(0, 0.45, 0), 14)
	solid(root, Vector3(1.6, 0.9, 1.6), Vector3(0, 0.45, 0))
	MeshBaker.bake(root)
	ball(root, 0.35, mat("glow"), Vector3(0, 0.92, 0), Vector3(1.0, 0.25, 1.3))
	return root

## A sealed door in a wall: stone leaves with gold lines and a glowing seal (dims when open).
## Returns {"root", "leaves": [2], "seal"}.
static func sealed_door(w: float, h: float) -> Dictionary:
	var root := Node3D.new()
	var leaves := []
	for sx in [-1.0, 1.0]:
		var leaf := Node3D.new()
		leaf.position = Vector3(sx * w * 0.25, 0, 0)
		root.add_child(leaf)
		box(leaf, Vector3(w * 0.5, h, 0.4), mat("dark"), Vector3(0, h * 0.5, 0))
		box(leaf, Vector3(0.08, h * 0.8, 0.05), mat("gold"), Vector3(-sx * (w * 0.25 - 0.08), h * 0.5, -0.22))
		solid(leaf, Vector3(w * 0.5, h, 0.4), Vector3(0, h * 0.5, 0))
		leaves.append(leaf)
	var seal := _ring(root, 0.45, 0.6, mat("weave"), Vector3(0, h * 0.55, -0.25), Vector3(PI * 0.5, 0, 0))
	return {"root": root, "leaves": leaves, "seal": seal}

## The gate of 忘れ路の地下: a low arch of dark stone at the end of the dry canal, gold thread
## lines over a dark doorway. Returns {"root", "door" (local spot of the interaction)}.
static func dungeon_gate() -> Dictionary:
	var root := Node3D.new()
	for sx in [-1.0, 1.0]:
		box(root, Vector3(1.0, 4.4, 1.4), mat("dark"), Vector3(sx * 2.2, 2.2, 0))
		solid(root, Vector3(1.0, 4.4, 1.4), Vector3(sx * 2.2, 2.2, 0))
	box(root, Vector3(5.4, 1.0, 1.6), mat("dark"), Vector3(0, 4.9, 0))
	box(root, Vector3(5.6, 0.16, 1.7), mat("gold"), Vector3(0, 5.45, 0))
	box(root, Vector3(3.4, 4.0, 0.2), mat("black"), Vector3(0, 2.0, 0.55))
	MeshBaker.bake(root)
	for i in 5: # threads of light across the doorway
		var t := box(root, Vector3(3.3, 0.03, 0.03), mat("thread"), Vector3(0, 0.8 + i * 0.7, 0.4), Vector3(0, 0, (0.18 if i % 2 == 0 else -0.18)))
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return {"root": root, "door": Vector3(0, 1.0, -1.2)}

## The great bonfire of the plaza: a stone bowl with embers and flames (the flames flicker).
## Returns {"root", "flames": [nodes]}.
static func bonfire() -> Dictionary:
	var root := Node3D.new()
	cyl(root, 1.7, 1.2, 1.0, mat("dark"), Vector3(0, 0.5, 0), 14)
	cyl(root, 1.85, 1.85, 0.15, mat("gold"), Vector3(0, 1.0, 0), 14)
	solid(root, Vector3(3.0, 1.0, 3.0), Vector3(0, 0.5, 0))
	MeshBaker.bake(root)
	cyl(root, 1.5, 1.5, 0.12, mat("ember"), Vector3(0, 1.02, 0), 14)
	var flames := []
	var outer := StandardMaterial3D.new() # soft orange tongues, added onto what is behind
	outer.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outer.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outer.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	outer.albedo_color = Color(1.0, 0.45, 0.12, 0.8)
	outer.cull_mode = BaseMaterial3D.CULL_DISABLED
	var inner := StandardMaterial3D.new() # a bright yellow heart
	inner.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	inner.albedo_color = Color(1.0, 0.9, 0.55)
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		var h := 1.5 - (i % 3) * 0.3
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 0.38 - (i % 2) * 0.08
		cm.height = h
		cm.radial_segments = 8
		var at := Vector3(cos(a) * 0.5, 1.05 + h * 0.5, sin(a) * 0.5)
		var f := SkyParts._put(root, cm, outer, at)
		f.rotation = Vector3(sin(a) * 0.18, 0, -cos(a) * 0.18) # leaning out a little
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flames.append(f)
	var core := CylinderMesh.new()
	core.top_radius = 0.0
	core.bottom_radius = 0.42
	core.height = 1.2
	core.radial_segments = 8
	var c := SkyParts._put(root, core, inner, Vector3(0, 1.65, 0))
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flames.append(c)
	return {"root": root, "flames": flames}

## A thread lamp of 忘れ路の地下 (the floor's puzzle, like the sky dungeon's wind stones): a stone
## post holding an unlit spool. Returns {"root", "spool", "light"}.
static func thread_lamp() -> Dictionary:
	var root := Node3D.new()
	box(root, Vector3(1.4, 0.3, 1.4), mat("dark"), Vector3(0, 0.15, 0))
	cyl(root, 0.22, 0.3, 2.2, mat("wall"), Vector3(0, 1.4, 0), 10)
	solid(root, Vector3(0.6, 2.5, 0.6), Vector3(0, 1.25, 0))
	MeshBaker.bake(root)
	var spool := cyl(root, 0.42, 0.42, 0.5, mat("thread_off"), Vector3(0, 2.75, 0), 12)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.82, 0.5)
	light.light_energy = 0.0
	light.omni_range = 9.0
	light.shadow_enabled = false
	light.position = Vector3(0, 3.0, 0)
	root.add_child(light)
	return {"root": root, "spool": spool, "light": light}

static func light_lamp(d: Dictionary) -> void:
	(d["spool"] as MeshInstance3D).material_override = mat("thread")
	(d["light"] as OmniLight3D).light_energy = 2.2

## The visible mark of a city find. Returns {"root", "spin": [[node, speed]]}.
static func find(id: StringName) -> Dictionary:
	var root := Node3D.new()
	var spin := []
	match id:
		&"city_namebloom": # little white flowers between the stones
			for i in 9:
				var a := TAU * i / 9.0 + i * 0.4
				var r := 0.4 + float(i % 3) * 0.35
				var at := Vector3(cos(a) * r, 0, sin(a) * r)
				cyl(root, 0.015, 0.02, 0.35, mat("stem"), at + Vector3(0, 0.17, 0), 5)
				ball(root, 0.09, mat("flower"), at + Vector3(0, 0.38, 0), Vector3(1.2, 0.5, 1.2))
			box(root, Vector3(1.6, 0.12, 1.2), mat("dark"), Vector3(0.3, 0.06, -0.2), Vector3(0, 0.4, 0))
		&"city_playground": # small stone rings worn by running feet
			for i in 5:
				var a := TAU * i / 5.0
				_ring(root, 0.45, 0.6, mat("wall"), Vector3(cos(a) * 2.2, 0.08, sin(a) * 2.2))
			cyl(root, 0.3, 0.35, 0.6, mat("dark"), Vector3(0, 0.3, 0), 10)
			solid(root, Vector3(0.6, 0.6, 0.6), Vector3(0, 0.3, 0))
		&"city_workshop": # shelves of thread and needles
			box(root, Vector3(3.0, 2.4, 0.8), mat("wood"), Vector3(0, 1.2, 0))
			solid(root, Vector3(3.0, 2.4, 0.8), Vector3(0, 1.2, 0))
			for y in [0.6, 1.3, 2.0]:
				box(root, Vector3(3.1, 0.08, 0.9), mat("dark"), Vector3(0, y, -0.05))
				for k in 4:
					cyl(root, 0.14, 0.14, 0.3, mat("thread"), Vector3(-1.1 + k * 0.7, y + 0.2, -0.2), 8, Vector3(0, 0, PI * 0.5))
			box(root, Vector3(1.4, 0.9, 1.0), mat("wood"), Vector3(0, 0.45, -1.6))
			solid(root, Vector3(1.4, 0.9, 1.0), Vector3(0, 0.45, -1.6))
			cyl(root, 0.02, 0.02, 0.8, mat("gold"), Vector3(0.2, 0.95, -1.6), 4, Vector3(0, 0, 1.2))
		&"city_windmill": # a tower stub with broken sails
			cyl(root, 1.5, 1.9, 6.0, mat("wall"), Vector3(0, 3.0, 0), 12)
			solid(root, Vector3(3.0, 6.0, 3.0), Vector3(0, 3.0, 0))
			var cap := PrismMesh.new()
			cap.size = Vector3(3.4, 1.4, 3.4)
			SkyParts._put(root, cap, mat("roof"), Vector3(0, 6.7, 0))
			var hub := Node3D.new()
			hub.position = Vector3(0, 5.2, -1.7)
			root.add_child(hub)
			ball(hub, 0.3, mat("gold"), Vector3.ZERO)
			for k in 2: # two short broken sails
				box(hub, Vector3(0.3, 2.2 - k * 0.8, 0.08), mat("wood"), Vector3(0, 1.1 - k * 0.4, 0).rotated(Vector3.FORWARD, k * 2.4), Vector3(0, 0, k * 2.4))
			spin.append([hub, 0.15])
		&"city_dry_canal": # the shadow of a boat on the dry bed
			var sh := box(root, Vector3(2.0, 0.02, 7.0), mat("shadow"), Vector3(0, 0.03, 0))
			sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for sz in [-1.0, 1.0]:
				var tip := box(root, Vector3(1.2, 0.02, 1.2), mat("shadow"), Vector3(0, 0.03, sz * 3.6), Vector3(0, PI * 0.25, 0))
				tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			box(root, Vector3(0.3, 0.5, 2.0), mat("wood"), Vector3(0.8, 0.25, 4.6), Vector3(0, 0.3, 0.2))
		&"city_watchpost": # a small hut, its wall scored with tally marks, a lamp by the door
			box(root, Vector3(3.2, 2.6, 2.6), mat("wall"), Vector3(0, 1.3, 0))
			solid(root, Vector3(3.2, 2.6, 2.6), Vector3(0, 1.3, 0))
			var roof := PrismMesh.new()
			roof.size = Vector3(3.6, 1.0, 3.0)
			SkyParts._put(root, roof, mat("roof"), Vector3(0, 3.1, 0))
			for k in 9:
				box(root, Vector3(0.04, 0.5, 0.02), mat("black"), Vector3(-1.2 + k * 0.22, 1.5, -1.31), Vector3(0, 0, 0.1 if k % 5 == 4 else 0.0))
			cyl(root, 0.05, 0.05, 1.6, mat("dark"), Vector3(1.9, 0.8, -1.0), 6)
			ball(root, 0.18, mat("fire"), Vector3(1.9, 1.7, -1.0))
	MeshBaker.bake(root)
	return {"root": root, "spin": spin}
