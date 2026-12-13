class_name DungeonProps
extends RefCounted
## Small built-from-shapes props for dungeons: treasure chests and glowing portals.

static func _m(c: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

static func _box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

static func chest(big: bool, opened: bool) -> Node3D:
	var root := Node3D.new()
	var s := 1.35 if big else 1.0
	var wood := BuildPieces.mat(&"plank_dark")
	var trim := _m(Color(0.85, 0.68, 0.3) if big else Color(0.35, 0.35, 0.38), 0.35, 0.85)
	_box(root, Vector3(1.1, 0.6, 0.7) * s, wood, Vector3(0, 0.3 * s, 0))
	for x in [-0.45, 0.45]:
		_box(root, Vector3(0.08, 0.62, 0.72) * s, trim, Vector3(x * s, 0.31 * s, 0))
	var lid := Node3D.new()
	lid.name = "Lid"
	lid.position = Vector3(0, 0.6 * s, -0.35 * s)
	root.add_child(lid)
	_box(lid, Vector3(1.1, 0.25, 0.7) * s, wood, Vector3(0, 0.125 * s, 0.35 * s))
	_box(lid, Vector3(0.2, 0.18, 0.06) * s, trim, Vector3(0, 0.0, 0.71 * s))
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.1, 0.85, 0.7) * s
	cs.shape = bs
	cs.position.y = 0.42 * s
	body.add_child(cs)
	root.add_child(body)
	if opened:
		lid.rotation.x = -1.7
	else:
		var glow := OmniLight3D.new()
		glow.name = "Glow"
		glow.light_color = Color(1.0, 0.8, 0.4)
		glow.light_energy = 0.8 if big else 0.4
		glow.omni_range = 3.0
		glow.position = Vector3(0, 1.0 * s, 0.6)
		root.add_child(glow)
	return root

static func open_chest(chest: Node3D) -> void:
	var lid: Node3D = chest.get_node_or_null("Lid")
	if lid:
		chest.create_tween().tween_property(lid, "rotation:x", -1.7, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var g := chest.get_node_or_null("Glow")
	if g:
		g.queue_free()

static func portal(col: Color) -> Node3D:
	var root := Node3D.new()
	var stone := BuildPieces.mat(&"stone")
	for x in [-1.3, 1.3]:
		_box(root, Vector3(0.6, 3.6, 0.6), stone, Vector3(x, 1.8, 0))
	_box(root, Vector3(3.2, 0.6, 0.7), stone, Vector3(0, 3.7, 0))
	var veil := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 3.3)
	veil.mesh = q
	var vm := StandardMaterial3D.new()
	vm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vm.albedo_color = Color(col, 0.55)
	vm.cull_mode = BaseMaterial3D.CULL_DISABLED
	vm.emission_enabled = true
	vm.emission = col
	veil.material_override = vm
	veil.position = Vector3(0, 1.75, 0)
	root.add_child(veil)
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 1.2
	l.omni_range = 7.0
	l.position = Vector3(0, 2.0, 0.8)
	root.add_child(l)
	var body := StaticBody3D.new()
	for x in [-1.3, 1.3]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.6, 3.6, 0.6)
		cs.shape = bs
		cs.position = Vector3(x, 1.8, 0)
		body.add_child(cs)
	root.add_child(body)
	return root
