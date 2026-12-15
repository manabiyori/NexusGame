class_name HistoryPieces
extends RefCounted
## What the opened routes put on the ground: signposts, a bridge, rest huts, the small lab and the
## "under construction" stakes. Boxes and posts only, with the building pieces' materials.
## No lights, no shadows; hidden beyond 200 m.

const VIS_END := 200.0

static var _glow: StandardMaterial3D

static func _glow_mat() -> StandardMaterial3D:
	if _glow == null:
		_glow = StandardMaterial3D.new()
		_glow.albedo_color = Color(0.75, 0.95, 0.45)
		_glow.emission_enabled = true
		_glow.emission = Color(0.7, 1.0, 0.35)
		_glow.emission_energy_multiplier = 1.6
	return _glow

static func _box(root: Node3D, size: Vector3, m, pos: Vector3, body: StaticBody3D = null, rot := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m if m is Material else BuildPieces.mat(m)
	mi.position = pos
	mi.rotation_degrees = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = VIS_END
	root.add_child(mi)
	if body:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		cs.position = pos
		cs.rotation_degrees = rot
		body.add_child(cs)
	return mi

static func _solid(body: StaticBody3D, size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = pos
	body.add_child(cs)

static func _body(root: Node3D) -> StaticBody3D:
	var b := StaticBody3D.new()
	root.add_child(b)
	return b

## A 1.6 m post with a board (0.7 x 0.25 m) pointing along local +X. No collision.
static func signpost(glow := false) -> Node3D:
	var root := Node3D.new()
	_box(root, Vector3(0.14, 2.2, 0.14), &"plank_dark", Vector3(0, 0.5, 0)) # 0.6 m in the ground
	_box(root, Vector3(0.7, 0.25, 0.06), &"plank", Vector3(0.3, 1.4, 0))
	_box(root, Vector3(0.14, 0.14, 0.06), &"plank", Vector3(0.68, 1.4, 0), null, Vector3(0, 0, 45))
	_box(root, Vector3(0.22, 0.06, 0.22), &"plank_dark", Vector3(0, 1.62, 0))
	if glow:
		_box(root, Vector3(0.74, 0.04, 0.07), _glow_mat(), Vector3(0.3, 1.54, 0))
		_box(root, Vector3(0.74, 0.04, 0.07), _glow_mat(), Vector3(0.3, 1.26, 0))
	return root

## A 3 m wide plank bridge along local +X from x=0 (height 0) to x=length (height `rise`),
## with hand rails. The deck has collision.
static func bridge(length: float, rise: float) -> Node3D:
	var root := Node3D.new()
	var tilt := Node3D.new()
	tilt.rotation.z = atan2(rise, length)
	root.add_child(tilt)
	var span := sqrt(length * length + rise * rise)
	var body := _body(tilt)
	_box(tilt, Vector3(span, 0.2, 3.0), &"plank", Vector3(span * 0.5, 0.2, 0), body)
	for side in [-1.0, 1.0]:
		_box(tilt, Vector3(span, 0.1, 0.1), &"plank_dark", Vector3(span * 0.5, 1.15, side * 1.45))
		_box(tilt, Vector3(span, 0.2, 0.16), &"plank_dark", Vector3(span * 0.5, 0.15, side * 1.45))
		_solid(body, Vector3(span, 1.4, 0.1), Vector3(span * 0.5, 0.9, side * 1.5)) # the rail keeps feet on the deck
		var n := maxi(2, ceili(span / 2.5))
		for i in n + 1:
			var x := span * i / float(n)
			_box(tilt, Vector3(0.12, 1.1, 0.12), &"plank_dark", Vector3(x, 0.7, side * 1.45))
	return root

## A 3 x 3 m arbour: four posts, a roof and a bench. Origin at the ground in the middle.
static func rest_hut() -> Node3D:
	var root := Node3D.new()
	var body := _body(root)
	for x in [-1.35, 1.35]:
		for z in [-1.35, 1.35]:
			_box(root, Vector3(0.18, 3.6, 0.18), &"plank_dark", Vector3(x, 1.0, z), body)
	_box(root, Vector3(3.6, 0.16, 1.95), &"plank_dark", Vector3(0, 2.95, -0.85), null, Vector3(-18, 0, 0))
	_box(root, Vector3(3.6, 0.16, 1.95), &"plank_dark", Vector3(0, 2.95, 0.85), null, Vector3(18, 0, 0))
	_box(root, Vector3(3.5, 0.12, 0.12), &"plank", Vector3(0, 3.25, 0))
	_box(root, Vector3(2.2, 0.08, 0.5), &"plank", Vector3(0, 0.48, -0.9), body)
	for x in [-0.95, 0.95]:
		_box(root, Vector3(0.1, 1.0, 0.4), &"plank_dark", Vector3(x, 0.0, -0.9))
	_box(root, Vector3(3.0, 0.12, 3.0), &"plank", Vector3(0, -0.02, 0))
	return root

## A 4 x 3 m stone hut with a door gap and a notice board by the door (local +Z is the front).
## Origin at the ground in the middle.
static func lab() -> Node3D:
	var root := Node3D.new()
	var body := _body(root)
	_box(root, Vector3(4.4, 1.2, 3.4), &"stone", Vector3(0, -0.4, 0), body) # plinth, half in the ground
	var y := 0.2
	_box(root, Vector3(4.0, 2.4, 0.3), &"stone", Vector3(0, y + 1.2, -1.35), body)
	_box(root, Vector3(0.3, 2.4, 3.0), &"stone", Vector3(-1.85, y + 1.2, 0), body)
	_box(root, Vector3(0.3, 2.4, 3.0), &"stone", Vector3(1.85, y + 1.2, 0), body)
	_box(root, Vector3(1.4, 2.4, 0.3), &"stone", Vector3(-1.3, y + 1.2, 1.35), body)
	_box(root, Vector3(1.4, 2.4, 0.3), &"stone", Vector3(1.3, y + 1.2, 1.35), body)
	_box(root, Vector3(1.2, 0.5, 0.3), &"stone", Vector3(0, y + 2.15, 1.35), body)
	_box(root, Vector3(4.6, 0.18, 2.1), &"plank_dark", Vector3(0, y + 2.85, -0.8), null, Vector3(-22, 0, 0))
	_box(root, Vector3(4.6, 0.18, 2.1), &"plank_dark", Vector3(0, y + 2.85, 0.8), null, Vector3(22, 0, 0))
	_box(root, Vector3(4.4, 0.14, 0.14), &"plank", Vector3(0, y + 3.25, 0))
	_box(root, Vector3(1.6, 0.1, 0.7), &"plank", Vector3(0, y + 0.85, -0.8)) # desk
	_box(root, Vector3(0.12, 0.85, 0.6), &"plank_dark", Vector3(-0.7, y + 0.42, -0.8))
	_box(root, Vector3(0.12, 0.85, 0.6), &"plank_dark", Vector3(0.7, y + 0.42, -0.8))
	_box(root, Vector3(0.1, 1.8, 0.1), &"plank_dark", Vector3(2.55, 0.9, 1.8))
	_box(root, Vector3(0.1, 1.8, 0.1), &"plank_dark", Vector3(3.45, 0.9, 1.8))
	_box(root, Vector3(1.1, 0.75, 0.06), &"plank", Vector3(3.0, 1.45, 1.8))
	for i in 3:
		_box(root, Vector3(0.28, 0.2, 0.02), &"linen", Vector3(2.7 + i * 0.3, 1.5 + (i % 2) * 0.12, 1.84))
	return root

## Four stakes and a crate: something is being built here.
static func stakes() -> Node3D:
	var root := Node3D.new()
	for x in [-1.5, 1.5]:
		for z in [-1.5, 1.5]:
			_box(root, Vector3(0.1, 1.1, 0.1), &"plank_dark", Vector3(x, 0.4, z))
	_box(root, Vector3(3.0, 0.03, 0.03), &"linen", Vector3(0, 0.8, -1.5))
	_box(root, Vector3(3.0, 0.03, 0.03), &"linen", Vector3(0, 0.8, 1.5))
	_box(root, Vector3(0.03, 0.03, 3.0), &"linen", Vector3(-1.5, 0.8, 0))
	_box(root, Vector3(0.03, 0.03, 3.0), &"linen", Vector3(1.5, 0.8, 0))
	_box(root, Vector3(0.8, 0.6, 0.6), &"plank", Vector3(0.4, 0.25, 0.3), null, Vector3(0, 20, 0))
	_box(root, Vector3(1.6, 0.12, 0.25), &"plank", Vector3(-0.4, 0.05, -0.6), null, Vector3(0, -10, 0))
	return root

## The record office in the village: a roofed notice board (local +Z is the front).
static func record_board() -> Node3D:
	var root := Node3D.new()
	var body := _body(root)
	for x in [-0.9, 0.9]:
		_box(root, Vector3(0.14, 2.6, 0.14), &"plank_dark", Vector3(x, 1.0, 0), body)
	_box(root, Vector3(1.8, 1.1, 0.08), &"plank", Vector3(0, 1.5, 0))
	_box(root, Vector3(2.2, 0.1, 0.7), &"plank_dark", Vector3(0, 2.35, 0.05), null, Vector3(12, 0, 0))
	for i in 4:
		_box(root, Vector3(0.34, 0.26, 0.02), &"linen", Vector3(-0.6 + i * 0.4, 1.55 + (i % 2) * 0.16, 0.05))
	return root
