class_name BossVisuals
extends RefCounted
## The four guardians, built from simple shapes like the other monsters but much larger.
## Returns {root, parts: {...}, tint: [materials]}; Boss animates the parts.

static func build(id: StringName) -> Dictionary:
	match id:
		&"storm_horn":
			return _storm_horn()
		&"bog_maw":
			return _bog_maw()
		&"crystal_warden":
			return _crystal_warden()
		&"cloud_crane":
			return _cloud_crane()
		&"canopy_wyrm":
			return _canopy_wyrm()
		&"nameless_warden":
			return _nameless_warden()
		&"thread_binder":
			return _thread_binder()
		&"abyss_whorl":
			return _abyss_whorl()
		&"tide_ray":
			return _tide_ray()
	return _root_beast()

static func _mat(c: Color, rough := 0.85, emit := Color(0, 0, 0), e := 0.0) -> StandardMaterial3D:
	return MonsterVisuals._mat(c, rough, emit, e)

static func _mesh(p: Node3D, mesh: Mesh, mat: Material, pos: Vector3, scale := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	return MonsterVisuals._mesh(p, mesh, mat, pos, scale, rot)

static func _sph(r: float, segs := 18) -> SphereMesh:
	return MonsterVisuals._sphere(r, segs)

static func _cyl(top: float, bottom: float, h: float, segs := 10) -> CylinderMesh:
	return MonsterVisuals._cyl(top, bottom, h, segs)

static func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n

static func _legs(root: Node3D, mat: Material, at: Array, top: float, bottom: float, h: float) -> Array:
	var out := []
	for p in at:
		var leg := _pivot(root, p)
		_mesh(leg, _cyl(top, bottom, h), mat, Vector3(0, -h * 0.5, 0))
		_mesh(leg, _sph(bottom * 1.3, 10), mat, Vector3(0, -h + 0.05, 0), Vector3(1, 0.5, 1.2))
		out.append(leg)
	return out

static func _eye_glow(parent: Node3D, pos: Vector3, sep: float, r: float, c: Color) -> void:
	var eye := _mat(Color(0.02, 0.02, 0.02), 0.2, c, 3.0)
	for sx in [-1.0, 1.0]:
		_mesh(parent, _sph(r, 10), eye, pos + Vector3(sx * sep, 0, 0))

## 根喰いの古獣 — a hulking boar-bear grown over with roots and moss.
static func _root_beast() -> Dictionary:
	var root := Node3D.new()
	var body := _pivot(root, Vector3.ZERO)
	var bark := _mat(Color(0.3, 0.21, 0.14), 0.95)
	var bark_dark := _mat(Color(0.2, 0.14, 0.09), 0.95)
	var moss := _mat(Color(0.26, 0.46, 0.17), 0.95)
	var bone := _mat(Color(0.88, 0.82, 0.66), 0.45)
	var glow := _mat(Color(0.3, 0.6, 0.2), 0.6, Color(0.4, 1.0, 0.3), 1.6)
	_mesh(body, _sph(1.0), bark, Vector3(0, 2.0, 0.2), Vector3(2.0, 1.6, 2.8))
	_mesh(body, _sph(1.0), bark_dark, Vector3(0, 1.6, 0.4), Vector3(1.8, 1.2, 2.4))
	for i in 9: # mossy hump
		var a := TAU * i / 9.0
		_mesh(body, _sph(0.55, 10), moss, Vector3(cos(a) * 0.9, 3.25 + sin(a * 3.0) * 0.12, 0.3 + sin(a) * 1.3))
	for i in 6: # roots arching out of the back
		var x := -0.9 + i * 0.36
		var seg := _pivot(body, Vector3(x, 3.1, -0.4 + i * 0.35))
		seg.rotation_degrees = Vector3(-35 + i * 12, 0, x * 25)
		_mesh(seg, _cyl(0.05, 0.16, 1.6, 7), bark_dark, Vector3(0, 0.8, 0))
		_mesh(seg, _sph(0.12, 8), glow, Vector3(0, 1.6, 0))
	for i in 5: # dangling root tendrils under the belly
		_mesh(body, _cyl(0.04, 0.09, 1.0, 6), bark_dark, Vector3(-0.8 + i * 0.4, 0.9, 0.2 + (i % 2) * 0.8))
	var head := _pivot(body, Vector3(0, 2.0, -2.4))
	_mesh(head, _sph(0.9), bark, Vector3(0, 0, -0.2), Vector3(1.1, 0.9, 1.2))
	_mesh(head, _cyl(0.4, 0.5, 0.7), bark_dark, Vector3(0, -0.25, -1.1), Vector3.ONE, Vector3(90, 0, 0))
	for sx in [-1.0, 1.0]:
		var tusk := _pivot(head, Vector3(sx * 0.45, -0.4, -1.2))
		tusk.rotation_degrees = Vector3(-55, 0, sx * 25)
		_mesh(tusk, _cyl(0.0, 0.14, 1.1, 8), bone, Vector3(0, 0.55, 0))
		_mesh(head, _sph(0.25, 8), moss, Vector3(sx * 0.7, 0.6, 0.1), Vector3(1, 0.6, 1))
	_eye_glow(head, Vector3(0, 0.25, -0.95), 0.42, 0.12, Color(0.5, 1.0, 0.35))
	var legs := _legs(root, bark_dark, [Vector3(-1.2, 1.6, -1.4), Vector3(1.2, 1.6, -1.4), Vector3(-1.2, 1.6, 1.6), Vector3(1.2, 1.6, 1.6)], 0.42, 0.34, 1.6)
	return {"root": root, "parts": {"body": body, "head": head, "legs": legs}, "tint": [bark, bark_dark, moss]}

## 嵐角の大獣 — a pale, shaggy horned beast whose horns crackle with storm light.
static func _storm_horn() -> Dictionary:
	var root := Node3D.new()
	var body := _pivot(root, Vector3.ZERO)
	var fur := _mat(Color(0.7, 0.72, 0.76), 0.95)
	var mane := _mat(Color(0.32, 0.34, 0.42), 0.95)
	var hoof := _mat(Color(0.15, 0.14, 0.16), 0.6)
	var horn := _mat(Color(0.82, 0.86, 0.95), 0.35, Color(0.4, 0.7, 1.0), 1.4)
	_mesh(body, _sph(1.0), fur, Vector3(0, 2.5, 0.3), Vector3(1.6, 1.4, 2.6))
	_mesh(body, _sph(1.0), mane, Vector3(0, 2.9, -1.2), Vector3(1.6, 1.5, 1.3))
	for i in 7:
		_mesh(body, _sph(0.4, 10), mane, Vector3(-0.9 + i * 0.3, 3.7 - absf(i - 3) * 0.08, -1.3), Vector3(0.8, 1.2, 0.8))
	var tail := _pivot(body, Vector3(0, 2.7, 2.8))
	tail.rotation_degrees.x = 40
	_mesh(tail, _cyl(0.05, 0.14, 1.3, 6), mane, Vector3(0, -0.6, 0))
	var head := _pivot(body, Vector3(0, 3.0, -2.3))
	_mesh(head, _sph(0.7), fur, Vector3(0, 0, -0.3), Vector3(0.95, 0.9, 1.4))
	_mesh(head, _cyl(0.3, 0.42, 0.6), mane, Vector3(0, -0.2, -1.1), Vector3.ONE, Vector3(90, 0, 0))
	for sx in [-1.0, 1.0]: # sweeping horns in three bends
		var h1 := _pivot(head, Vector3(sx * 0.45, 0.45, -0.1))
		h1.rotation_degrees = Vector3(-20, 0, sx * -55)
		_mesh(h1, _cyl(0.16, 0.22, 1.0, 8), horn, Vector3(0, 0.5, 0))
		var h2 := _pivot(h1, Vector3(0, 1.0, 0))
		h2.rotation_degrees = Vector3(-35, 0, sx * 45)
		_mesh(h2, _cyl(0.1, 0.16, 1.0, 8), horn, Vector3(0, 0.5, 0))
		var h3 := _pivot(h2, Vector3(0, 1.0, 0))
		h3.rotation_degrees = Vector3(-30, 0, sx * 40)
		_mesh(h3, _cyl(0.0, 0.1, 0.9, 8), horn, Vector3(0, 0.45, 0))
	_eye_glow(head, Vector3(0, 0.2, -0.85), 0.36, 0.1, Color(0.5, 0.8, 1.0))
	var legs := _legs(root, hoof, [Vector3(-0.8, 2.0, -1.3), Vector3(0.8, 2.0, -1.3), Vector3(-0.8, 2.0, 1.7), Vector3(0.8, 2.0, 1.7)], 0.26, 0.2, 2.0)
	var light := OmniLight3D.new()
	light.light_color = Color(0.5, 0.75, 1.0)
	light.light_energy = 1.2
	light.omni_range = 7.0
	light.position = Vector3(0, 1.5, 0)
	head.add_child(light)
	return {"root": root, "parts": {"body": body, "head": head, "legs": legs, "tail": tail, "light": light}, "tint": [fur, mane]}

## 沼の大顎 — a squat swamp giant that is mostly mouth.
static func _bog_maw() -> Dictionary:
	var root := Node3D.new()
	var body := _pivot(root, Vector3.ZERO)
	var skin := _mat(Color(0.24, 0.36, 0.3), 0.7)
	var belly := _mat(Color(0.55, 0.58, 0.42), 0.8)
	var wart := _mat(Color(0.34, 0.46, 0.26), 0.9)
	var tooth := _mat(Color(0.92, 0.9, 0.8), 0.4)
	var mouth := _mat(Color(0.45, 0.1, 0.12), 0.6, Color(0.3, 0.02, 0.05), 0.6)
	_mesh(body, _sph(1.0), skin, Vector3(0, 1.3, 0.6), Vector3(2.1, 1.1, 2.4))
	_mesh(body, _sph(1.0), belly, Vector3(0, 0.95, 0.5), Vector3(1.9, 0.7, 2.2))
	for i in 14:
		var a := TAU * i / 14.0
		_mesh(body, _sph(0.2 + 0.08 * (i % 3), 8), wart, Vector3(cos(a) * 1.3, 2.15 + sin(a * 2.0) * 0.1, 0.8 + sin(a) * 1.6))
	var head := _pivot(body, Vector3(0, 1.4, -1.4))
	_mesh(head, _sph(1.0), skin, Vector3(0, 0.25, -0.7), Vector3(1.8, 0.6, 1.5))
	for sx in [-1.0, 1.0]:
		_mesh(head, _sph(0.38, 12), skin, Vector3(sx * 0.95, 0.75, -0.3))
	_eye_glow(head, Vector3(0, 0.95, -0.5), 0.95, 0.2, Color(1.0, 0.85, 0.2))
	_mesh(head, _sph(1.0), mouth, Vector3(0, -0.05, -0.8), Vector3(1.6, 0.25, 1.3))
	for i in 9:
		var x := -1.2 + i * 0.3
		_mesh(head, _cyl(0.0, 0.09, 0.32, 6), tooth, Vector3(x, -0.12, -1.75 + absf(x) * 0.35), Vector3.ONE, Vector3(180, 0, 0))
	var jaw := _pivot(body, Vector3(0, 1.05, -1.4))
	_mesh(jaw, _sph(1.0), belly, Vector3(0, -0.2, -0.75), Vector3(1.7, 0.4, 1.45))
	for i in 8:
		var x := -1.05 + i * 0.3
		_mesh(jaw, _cyl(0.0, 0.09, 0.3, 6), tooth, Vector3(x, 0.12, -1.7 + absf(x) * 0.35))
	var legs := _legs(root, skin, [Vector3(-1.6, 1.0, -0.6), Vector3(1.6, 1.0, -0.6), Vector3(-1.6, 1.0, 1.9), Vector3(1.6, 1.0, 1.9)], 0.38, 0.3, 1.0)
	for l in legs:
		(l as Node3D).rotation_degrees.z = 25.0 * signf((l as Node3D).position.x)
	return {"root": root, "parts": {"body": body, "head": head, "jaw": jaw, "legs": legs}, "tint": [skin, wart, belly]}

## 晶翼の守り手 — a floating stone warden with wings of living crystal.
static func _crystal_warden() -> Dictionary:
	var root := Node3D.new()
	var body := _pivot(root, Vector3(0, 1.4, 0))
	var stone := _mat(Color(0.36, 0.34, 0.42), 0.8)
	var trim := _mat(Color(0.75, 0.66, 0.45), 0.4)
	var crystal := _mat(Color(0.8, 0.6, 1.0, 0.85), 0.1, Color(0.7, 0.4, 1.0), 2.2)
	crystal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mesh(body, _cyl(0.9, 0.5, 1.8, 8), stone, Vector3(0, 1.2, 0))
	_mesh(body, _cyl(1.0, 1.0, 0.2, 8), trim, Vector3(0, 2.1, 0))
	_mesh(body, _cyl(0.0, 0.5, 1.0, 8), stone, Vector3(0, -0.2, 0), Vector3.ONE, Vector3(180, 0, 0))
	var core := _mesh(body, _sph(0.38, 14), crystal, Vector3(0, 1.3, -0.75))
	var head := _pivot(body, Vector3(0, 2.75, 0))
	_mesh(head, _sph(0.55, 14), stone, Vector3.ZERO, Vector3(1, 1.15, 1))
	_mesh(head, _cyl(0.62, 0.62, 0.12, 10), trim, Vector3(0, 0.25, 0))
	for i in 5: # crown of crystal
		var a := -0.6 + i * 0.3
		_mesh(head, _cyl(0.0, 0.1, 0.7 - absf(i - 2) * 0.12, 6), crystal, Vector3(sin(a) * 0.45, 0.65, -cos(a) * 0.3), Vector3.ONE, Vector3(-10, 0, -a * 30))
	_eye_glow(head, Vector3(0, 0.05, -0.5), 0.2, 0.08, Color(0.9, 0.6, 1.0))
	var wings := []
	for sx in [-1.0, 1.0]:
		var w := _pivot(body, Vector3(sx * 0.8, 2.0, 0.3))
		for k in 4:
			var shard := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.22, 2.6 - k * 0.4, 0.06)
			shard.mesh = b
			shard.material_override = crystal
			shard.position = Vector3(sx * (0.9 + k * 0.45), 0.4 - k * 0.25, 0.2 * k)
			shard.rotation_degrees.z = sx * (-60 + k * 22)
			w.add_child(shard)
		wings.append(w)
	var orbit := _pivot(root, Vector3(0, 2.6, 0))
	for i in 6:
		var a := TAU * i / 6.0
		_mesh(orbit, _cyl(0.0, 0.16, 0.6, 6), crystal, Vector3(cos(a) * 2.6, sin(a * 2.0) * 0.4, sin(a) * 2.6))
	var light := OmniLight3D.new()
	light.light_color = Color(0.8, 0.55, 1.0)
	light.light_energy = 2.0
	light.omni_range = 9.0
	light.position = Vector3(0, 1.3, -1.0)
	body.add_child(light)
	return {"root": root, "parts": {"body": body, "head": head, "wings": wings, "orbit": orbit, "core": core, "light": light}, "tint": [stone, trim]}

## 雲居の大鶴 — a great white crane of the cloud islands, floating, with a crown of sky crystal.
static func _cloud_crane() -> Dictionary:
	var root := Node3D.new()
	var body := _pivot(root, Vector3(0, 1.0, 0))
	var white := _mat(Color(0.9, 0.93, 0.98), 0.7)
	var grey := _mat(Color(0.55, 0.62, 0.72), 0.75)
	var beak := _mat(Color(0.95, 0.82, 0.45), 0.4)
	var crystal := _mat(Color(0.65, 0.88, 1.0, 0.9), 0.1, Color(0.45, 0.8, 1.0), 2.4)
	crystal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var edge := _mat(Color(0.8, 0.92, 1.0), 0.5, Color(0.5, 0.8, 1.0), 1.2)
	_mesh(body, _sph(1.0), white, Vector3(0, 1.6, 0.2), Vector3(1.2, 1.1, 2.2))
	_mesh(body, _sph(0.7, 14), grey, Vector3(0, 1.3, 1.6), Vector3(0.9, 0.6, 1.2)) # tail
	for i in 3: # tail plumes
		_mesh(body, BoxMesh.new(), grey, Vector3((i - 1) * 0.35, 1.5, 2.5 + absf(i - 1) * -0.1), Vector3(0.3, 0.06, 1.6), Vector3(-15, (i - 1) * 18, 0))
	# the long neck: three bent pieces
	var neck_at := [Vector3(0, 2.3, -1.4), Vector3(0, 3.1, -1.7), Vector3(0, 3.8, -1.6)]
	var neck_rot := [Vector3(-35, 0, 0), Vector3(-10, 0, 0), Vector3(20, 0, 0)]
	for i in 3:
		_mesh(body, _cyl(0.2 - i * 0.03, 0.26 - i * 0.03, 0.95, 10), white, neck_at[i], Vector3.ONE, neck_rot[i])
	var head := _pivot(body, Vector3(0, 4.25, -1.75))
	_mesh(head, _sph(0.32, 14), white, Vector3.ZERO, Vector3(0.9, 0.9, 1.2))
	_mesh(head, _cyl(0.0, 0.1, 1.1, 8), beak, Vector3(0, -0.05, -0.85), Vector3.ONE, Vector3(-90, 0, 0))
	_eye_glow(head, Vector3(0, 0.08, -0.22), 0.2, 0.05, Color(0.5, 0.85, 1.0))
	for i in 5: # crown of sky crystal
		var a := -0.8 + i * 0.4
		_mesh(head, _cyl(0.0, 0.07, 0.55 - absf(i - 2) * 0.08, 6), crystal, Vector3(sin(a) * 0.2, 0.38, 0.1 + cos(a) * 0.12), Vector3.ONE, Vector3(-25, 0, -a * 35))
	var wings := []
	for sx in [-1.0, 1.0]:
		var w := _pivot(body, Vector3(sx * 0.9, 2.0, -0.2))
		for k in 5:
			var ln := 3.4 - k * 0.35
			var feather := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(ln, 0.08, 0.55)
			feather.mesh = b
			feather.material_override = edge if k == 0 else white
			feather.position = Vector3(sx * ln * 0.5, -k * 0.04, -0.3 + k * 0.42)
			feather.rotation_degrees = Vector3(0, sx * (-8 + k * 9), sx * -6)
			w.add_child(feather)
		wings.append(w)
	var light := OmniLight3D.new()
	light.light_color = Color(0.65, 0.88, 1.0)
	light.light_energy = 1.6
	light.omni_range = 9.0
	light.shadow_enabled = false
	light.position = Vector3(0, 4.6, -1.7)
	body.add_child(light)
	return {"root": root, "parts": {"body": body, "head": head, "wings": wings, "light": light}, "tint": [white, grey]}

## 天蓋の石竜 — an old wyrm of the sky city, its hide grown into pale stone plates, drifting on
## a bed of cloud with wings of stone ribs and torn sky-cloth; a crystal glows in its throat.
static func _canopy_wyrm() -> Dictionary:
	var root := Node3D.new()
	var body := _pivot(root, Vector3(0, 1.2, 0))
	var stone := _mat(Color(0.7, 0.73, 0.8), 0.85)
	var plate := _mat(Color(0.5, 0.55, 0.64), 0.8)
	var cloth := _mat(Color(0.82, 0.9, 1.0), 0.9)
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var crystal := _mat(Color(0.6, 0.88, 1.0, 0.9), 0.1, Color(0.45, 0.82, 1.0), 2.6)
	crystal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var cloud := _mat(Color(0.96, 0.97, 1.0, 0.7), 1.0)
	cloud.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# the long body: segments from the chest back to the tail
	var seg_at := [Vector3(0, 1.6, -0.8), Vector3(0, 1.55, 0.6), Vector3(0, 1.35, 1.9), Vector3(0, 1.1, 3.0), Vector3(0, 0.9, 3.9)]
	var seg_r := [1.05, 0.95, 0.75, 0.55, 0.38]
	var tail := []
	for i in seg_at.size():
		var seg := _pivot(body, seg_at[i])
		_mesh(seg, _sph(seg_r[i], 14), stone, Vector3.ZERO, Vector3(1.0, 0.85, 1.2))
		_mesh(seg, BoxMesh.new(), plate, Vector3(0, seg_r[i] * 0.8, 0), Vector3(seg_r[i] * 0.9, 0.25, seg_r[i] * 1.1), Vector3(12, 0, 0))
		if i >= 2:
			tail.append(seg)
	_mesh(body, _cyl(0.0, 0.3, 1.2, 6), crystal, Vector3(0, 0.95, 4.7), Vector3.ONE, Vector3(90, 0, 0)) # tail spike
	_mesh(body, _sph(0.42, 12), crystal, Vector3(0, 1.4, -1.65)) # the throat crystal
	# neck and head
	_mesh(body, _cyl(0.5, 0.7, 1.4, 10), stone, Vector3(0, 2.3, -1.7), Vector3.ONE, Vector3(-40, 0, 0))
	var head := _pivot(body, Vector3(0, 2.9, -2.35))
	_mesh(head, _sph(0.62, 14), stone, Vector3.ZERO, Vector3(0.9, 0.75, 1.25))
	_mesh(head, BoxMesh.new(), plate, Vector3(0, -0.22, -0.75), Vector3(0.7, 0.32, 0.9)) # the snout
	for sx in [-1.0, 1.0]:
		_mesh(head, _cyl(0.0, 0.13, 1.2, 6), plate, Vector3(sx * 0.35, 0.55, 0.35), Vector3.ONE, Vector3(-55, 0, sx * -20))
		_mesh(head, _cyl(0.0, 0.08, 0.6, 6), crystal, Vector3(sx * 0.5, 0.25, 0.55), Vector3.ONE, Vector3(-70, 0, sx * -45))
	_eye_glow(head, Vector3(0, 0.12, -0.55), 0.3, 0.09, Color(0.5, 0.9, 1.0))
	# wings: three stone ribs each with torn cloth between
	var wings := []
	for sx in [-1.0, 1.0]:
		var w := _pivot(body, Vector3(sx * 0.9, 2.2, -0.3))
		for k in 3:
			var rib := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(3.6 - k * 0.6, 0.16, 0.16)
			rib.mesh = b
			rib.material_override = plate
			rib.position = Vector3(sx * (1.8 - k * 0.3), 0.2 - k * 0.15, -0.2 + k * 0.75)
			rib.rotation_degrees = Vector3(0, sx * (-10 + k * 14), sx * 8)
			w.add_child(rib)
			var sail := MeshInstance3D.new()
			var q := BoxMesh.new()
			q.size = Vector3(3.2 - k * 0.6, 0.04, 0.7)
			sail.mesh = q
			sail.material_override = cloth
			sail.position = rib.position + Vector3(0, -0.05, 0.38)
			sail.rotation_degrees = rib.rotation_degrees
			w.add_child(sail)
		wings.append(w)
	# a bed of cloud under it
	var bed := _pivot(root, Vector3(0, 0.3, 1.2))
	for k in 6:
		var a := TAU * k / 6.0
		var puff := _mesh(bed, _sph(0.9, 10), cloud, Vector3(cos(a) * 1.4, 0, sin(a) * 2.2), Vector3(1.3, 0.45, 1.3))
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := OmniLight3D.new()
	light.light_color = Color(0.6, 0.86, 1.0)
	light.light_energy = 1.8
	light.omni_range = 9.0
	light.shadow_enabled = false
	light.position = Vector3(0, 1.4, -2.2)
	body.add_child(light)
	return {"root": root, "parts": {"body": body, "head": head, "wings": wings, "tail": tail, "bed": bed, "light": light}, "tint": [stone, plate]}

## 名なしの守衛 — a hollow giant like an empty suit of armour: two stone legs, a block of a chest
## lined with thin glowing threads (the weave), no head but a white faceless mask floating over it
## under a hood, long arms ending in gold rings, and four gold rings circling it.
static func _nameless_warden() -> Dictionary:
	var root := Node3D.new()
	var body := _pivot(root, Vector3.ZERO)
	var stone := _mat(Color(0.52, 0.52, 0.58), 0.85)
	var stone_dark := _mat(Color(0.38, 0.4, 0.48), 0.9)
	var gold := _mat(Color(0.85, 0.7, 0.4), 0.3)
	gold.metallic = 0.7
	var weave := _mat(Color(0.7, 0.85, 1.0), 0.4, Color(0.7, 0.85, 1.0), 1.6)
	var mask := _mat(Color(0.96, 0.96, 1.0), 0.3, Color(0.8, 0.88, 1.0), 0.6)
	var legs := _legs(root, stone_dark, [Vector3(-0.55, 2.0, 0), Vector3(0.55, 2.0, 0)], 0.32, 0.38, 2.0)
	_mesh(body, BoxMesh.new(), stone, Vector3(0, 2.95, 0), Vector3(2.0, 1.9, 1.2))
	_mesh(body, BoxMesh.new(), stone_dark, Vector3(0, 2.05, 0), Vector3(1.6, 0.4, 1.0)) # the waist
	for sx in [-1.0, 1.0]: # shoulder plates
		_mesh(body, BoxMesh.new(), stone_dark, Vector3(sx * 1.15, 3.75, 0), Vector3(0.8, 0.3, 1.2), Vector3(0, 0, sx * -12))
	for i in 4: # the weave: glowing threads over the chest
		_mesh(body, BoxMesh.new(), weave, Vector3(-0.6 + i * 0.4, 2.95, -0.61), Vector3(0.04, 1.6, 0.02), Vector3(0, 0, 18 if i % 2 == 0 else -18))
	_mesh(body, BoxMesh.new(), weave, Vector3(0, 3.5, -0.61), Vector3(1.7, 0.04, 0.02))
	_mesh(body, BoxMesh.new(), weave, Vector3(0, 2.4, -0.61), Vector3(1.7, 0.04, 0.02))
	var head := _pivot(body, Vector3(0, 4.55, -0.1))
	_mesh(head, _sph(0.42, 14), mask, Vector3.ZERO, Vector3(0.85, 1.1, 0.6))
	var hood := PrismMesh.new()
	hood.size = Vector3(1.2, 0.9, 1.0)
	_mesh(head, hood, stone_dark, Vector3(0, 0.45, 0.15))
	for sx in [-1.0, 1.0]: # no face: only two thin dark slits
		_mesh(head, BoxMesh.new(), _mat(Color(0.05, 0.05, 0.1)), Vector3(sx * 0.14, 0.06, -0.25), Vector3(0.18, 0.025, 0.04))
	var arms := []
	for sx in [-1.0, 1.0]:
		var arm := _pivot(body, Vector3(sx * 1.25, 3.6, 0))
		_mesh(arm, _cyl(0.22, 0.26, 2.6, 10), stone, Vector3(0, -1.3, 0))
		var ring := TorusMesh.new()
		ring.inner_radius = 0.28
		ring.outer_radius = 0.42
		ring.rings = 16
		ring.ring_segments = 8
		_mesh(arm, ring, gold, Vector3(0, -2.55, 0))
		arms.append(arm)
	var orbit := _pivot(root, Vector3(0, 3.0, 0))
	for i in 4:
		var a := TAU * i / 4.0
		var tm := TorusMesh.new()
		tm.inner_radius = 0.35
		tm.outer_radius = 0.48
		tm.rings = 16
		tm.ring_segments = 8
		_mesh(orbit, tm, gold, Vector3(cos(a) * 2.6, 0.35 * sin(a * 2.0), sin(a) * 2.6), Vector3.ONE, Vector3(90, rad_to_deg(-a), 0))
	var light := OmniLight3D.new()
	light.light_color = Color(0.75, 0.85, 1.0)
	light.light_energy = 1.6
	light.omni_range = 10.0
	light.shadow_enabled = false
	light.position = Vector3(0, 4.4, -0.6)
	body.add_child(light)
	return {"root": root, "parts": {"body": body, "head": head, "arms": arms, "orbit": orbit, "legs": legs, "light": light, "weave": weave},
		"tint": [stone, stone_dark]}

## 千糸の綴じ手 — the keeper of the weavers' undercroft: a round brass-bound body on six jointed
## stone legs, a great spool turning on its back with threads of light running to the legs, and a
## crown of needles over a face of three glowing eyes.
static func _thread_binder() -> Dictionary:
	var root := Node3D.new()
	var body := _pivot(root, Vector3(0, 0.2, 0))
	var stone := _mat(Color(0.46, 0.44, 0.52), 0.85)
	var brass := _mat(Color(0.82, 0.64, 0.32), 0.3)
	brass.metallic = 0.7
	var thread := _mat(Color(1.0, 0.9, 0.6), 0.4, Color(1.0, 0.82, 0.45), 1.8)
	_mesh(body, _sph(1.2, 16), stone, Vector3(0, 2.0, 0.2), Vector3(1.2, 0.85, 1.35))
	_mesh(body, _cyl(1.5, 1.5, 0.18, 20), brass, Vector3(0, 1.95, 0.2)) # the brass band
	var head := _pivot(body, Vector3(0, 2.05, -1.35))
	_mesh(head, _sph(0.6, 14), stone, Vector3.ZERO, Vector3(1.0, 0.8, 0.9))
	for i in 3:
		_mesh(head, _sph(0.1, 8), _mat(Color(0.2, 0.1, 0.02), 0.3, Color(1.0, 0.75, 0.3), 3.0), Vector3((i - 1) * 0.22, 0.12 - absf(i - 1) * 0.06, -0.5))
	for i in 5: # the crown of needles
		_mesh(head, _cyl(0.0, 0.05, 0.9, 6), brass, Vector3((i - 2) * 0.18, 0.7, 0.1), Vector3.ONE, Vector3(-15, 0, (i - 2) * -12))
	var spool := _pivot(body, Vector3(0, 3.1, 0.5))
	_mesh(spool, _cyl(0.75, 0.75, 1.6, 14), thread, Vector3.ZERO, Vector3.ONE, Vector3(0, 0, 90))
	for sx in [-1.0, 1.0]:
		_mesh(spool, _cyl(1.0, 1.0, 0.12, 16), brass, Vector3(sx * 0.85, 0, 0), Vector3.ONE, Vector3(0, 0, 90))
	var legs := []
	for k in 6:
		var side := -1.0 if k < 3 else 1.0
		var z := -0.8 + (k % 3) * 0.9
		var leg := _pivot(root, Vector3(side * 1.1, 2.0, z))
		leg.rotation.z = side * -0.6
		_mesh(leg, _cyl(0.12, 0.18, 1.7, 8), stone, Vector3(side * 0.6, -0.1, 0), Vector3.ONE, Vector3(0, 0, side * 70))
		_mesh(leg, _cyl(0.05, 0.14, 2.0, 8), brass, Vector3(side * 1.35, -1.0, 0), Vector3.ONE, Vector3(0, 0, side * -25))
		_mesh(leg, BoxMesh.new(), thread, Vector3(side * 0.7, 0.55, 0), Vector3(1.4, 0.03, 0.03), Vector3(0, 0, side * 30))
		legs.append(leg)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.82, 0.5)
	light.light_energy = 1.8
	light.omni_range = 9.0
	light.shadow_enabled = false
	light.position = Vector3(0, 3.0, 0)
	body.add_child(light)
	return {"root": root, "parts": {"body": body, "head": head, "legs": legs, "spool": spool, "light": light}, "tint": [stone]}

## 深淵の渦殻 — a huge spiral shell of six pearly whorls, a soft body spilling from its mouth, two
## eye stalks and eight long jointed tentacles; a blue core glows in the shell's mouth.
static func _abyss_whorl() -> Dictionary:
	var root := Node3D.new()
	var body := _pivot(root, Vector3.ZERO)
	var pearl := _mat(Color(0.75, 0.65, 0.7), 0.25)
	pearl.metallic = 0.3
	var soft := _mat(Color(0.35, 0.4, 0.55), 0.6)
	var core_m := _mat(Color(0.3, 0.6, 0.8), 0.2, Color(0.5, 0.9, 1.0), 2.4)
	var shell := _pivot(body, Vector3(0, 2.0, 0.7))
	for i in 6:
		var a := i * 1.2
		var r := lerpf(2.0, 0.7, i / 5.0)
		var spread := lerpf(0.9, 0.25, i / 5.0)
		_mesh(shell, _sph(r, 20), pearl, Vector3(cos(a) * spread, i * 0.42, sin(a) * spread * 0.8 + 0.15 * i), Vector3(1.0, 0.82, 1.0))
	# ridges of the spiral
	for i in 10:
		var a2 := i * 0.62
		_mesh(shell, _cyl(0.06, 0.06, 1.2, 6), soft, Vector3(cos(a2) * 1.6, 0.4 + i * 0.16, sin(a2) * 1.3), Vector3.ONE, Vector3(0, -rad_to_deg(a2), 80))
	_mesh(body, _sph(1.2, 18), soft, Vector3(0, 0.9, -1.2), Vector3(1.4, 0.7, 1.3)) # the soft body
	var core := _mesh(body, _sph(0.55, 14), core_m, Vector3(0, 1.4, -0.9))
	var head := _pivot(body, Vector3(0, 1.6, -2.0))
	_mesh(head, _sph(0.6, 14), soft, Vector3.ZERO, Vector3(1.2, 0.8, 1.0))
	for sx in [-1.0, 1.0]:
		_mesh(head, _cyl(0.08, 0.12, 1.2, 8), soft, Vector3(sx * 0.4, 0.6, 0), Vector3.ONE, Vector3(-15, 0, sx * -20))
		_eye_glow(head, Vector3(sx * 0.6, 1.2, -0.15), 0.0, 0.16, Color(0.6, 0.95, 1.0))
	var legs := []
	for i in 8:
		var a3 := PI + lerpf(-1.4, 1.4, i / 7.0)
		var leg := _pivot(body, Vector3(sin(a3) * 1.3, 0.55, -1.2 + cos(a3) * 1.0))
		leg.rotation.y = a3
		var seg := leg
		for k in 3:
			var ln := 1.0 - k * 0.2
			_mesh(seg, _cyl(0.16 - k * 0.04, 0.2 - k * 0.04, ln, 8), soft, Vector3(0, -0.1, ln * 0.5), Vector3.ONE, Vector3(90, 0, 0))
			var nxt := _pivot(seg, Vector3(0, -0.1, ln))
			nxt.rotation.x = 0.25
			seg = nxt
		_mesh(seg, _sph(0.1, 8), core_m, Vector3(0, -0.1, 0.05))
		legs.append(leg)
	var light := OmniLight3D.new()
	light.light_color = Color(0.5, 0.9, 1.0)
	light.light_energy = 2.0
	light.omni_range = 12.0
	light.shadow_enabled = false
	light.position = Vector3(0, 2.0, -1.4)
	body.add_child(light)
	return {"root": root, "parts": {"body": body, "head": head, "legs": legs, "core": core_m, "shell": shell, "light": light}, "tint": [pearl, soft]}

## 潮翼の大鱏 — a great ray of the drowned tower: a wide flat body with wing fins that beat slowly,
## pale glowing spots along its back, a long whip of a tail ending in a blue light.
static func _tide_ray() -> Dictionary:
	var root := Node3D.new()
	var body := _pivot(root, Vector3(0, 1.4, 0))
	var hide := _mat(Color(0.22, 0.32, 0.42), 0.55)
	var belly := _mat(Color(0.78, 0.86, 0.9), 0.6)
	var spot := _mat(Color(0.5, 0.9, 1.0), 0.3, Color(0.5, 0.9, 1.0), 2.0)
	_mesh(body, _sph(1.2, 20), hide, Vector3.ZERO, Vector3(1.3, 0.38, 1.7))
	_mesh(body, _sph(1.15, 18), belly, Vector3(0, -0.08, 0), Vector3(1.25, 0.3, 1.6))
	var head := _pivot(body, Vector3(0, 0.05, -1.8))
	for sx in [-1.0, 1.0]: # the horn-like head fins
		_mesh(head, _sph(0.35, 10), hide, Vector3(sx * 0.55, 0.0, -0.2), Vector3(0.5, 0.35, 1.3), Vector3(0, sx * 18, 0))
	_eye_glow(head, Vector3(0, 0.25, 0.2), 0.45, 0.09, Color(0.6, 0.95, 1.0))
	var wings := []
	for sx in [-1.0, 1.0]:
		var w := _pivot(body, Vector3(sx * 1.2, 0, 0))
		_mesh(w, _sph(1.0, 16), hide, Vector3(sx * 1.3, 0, 0.1), Vector3(1.6, 0.16, 1.15))
		_mesh(w, _sph(0.9, 14), belly, Vector3(sx * 1.2, -0.06, 0.1), Vector3(1.5, 0.12, 1.0))
		for k in 3:
			_mesh(w, _sph(0.09, 8), spot, Vector3(sx * (0.6 + k * 0.6), 0.14, -0.1 + k * 0.15))
		wings.append(w)
	for k in 4:
		_mesh(body, _sph(0.11, 8), spot, Vector3((k % 2 - 0.5) * 0.5, 0.42, -0.6 + k * 0.4))
	var tail := _pivot(body, Vector3(0, 0, 1.9))
	_mesh(tail, _cyl(0.04, 0.14, 3.2, 8), hide, Vector3(0, 0, 1.6), Vector3.ONE, Vector3(90, 0, 0))
	_mesh(tail, _sph(0.2, 10), spot, Vector3(0, 0, 3.25))
	var light := OmniLight3D.new()
	light.light_color = Color(0.5, 0.88, 1.0)
	light.light_energy = 1.6
	light.omni_range = 10.0
	light.shadow_enabled = false
	light.position = Vector3(0, 1.0, 0)
	body.add_child(light)
	return {"root": root, "parts": {"body": body, "head": head, "wing_l": wings[0], "wing_r": wings[1], "tail": tail, "spot": spot, "light": light},
		"tint": [hide, belly]}
