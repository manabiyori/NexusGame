class_name BuildSystem
extends Node3D
## Holds every built piece, and runs build mode (B): aim, ghost preview, place (click / RB),
## rotate (Q), remove (X, refunds), choose the piece (wheel / 1-9,0 / LB).

signal base_changed(pos: Vector3) ## Vector3.INF when the campfire is removed
signal chest_opened
signal bed_used
signal campfire_used
signal mode_changed(on: bool)

const REACH := 24.0 ## m from the camera
const FALLBACK_AHEAD := 4.5 ## m in front of the player when the aim finds nothing close
const MAX_FROM_PLAYER := 9.0

var gen: TerrainGen
var player: Player
var pieces: Array = [] ## {"type", "pos", "rot"}
var storage := ItemStore.new()
var active := false
var selected := 0
var rot := 0
var _nodes := {} ## piece Dictionary (by instance key) -> Node3D
var _ghost: Node3D
var _ghost_type: StringName = &""
var _ghost_ok_mat: StandardMaterial3D
var _ghost_bad_mat: StandardMaterial3D
var _aim: Dictionary = {} ## {"ok": bool, "pos", "rot", "reason": String, "target": piece or null}
var _t := 0.0

func setup(p_gen: TerrainGen, p_player: Player) -> void:
	gen = p_gen
	player = p_player
	_ghost_ok_mat = _ghost_mat(Color(0.45, 1.0, 0.6, 0.45))
	_ghost_bad_mat = _ghost_mat(Color(1.0, 0.35, 0.3, 0.45))

static func _ghost_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.no_depth_test = false
	return m

func selected_type() -> StringName:
	return BuildCatalog.ORDER[selected]

func base_pos() -> Vector3:
	for pc in pieces:
		if pc["type"] == &"campfire":
			return pc["pos"]
	return Vector3.INF

# --- pieces -------------------------------------------------------------------

func load_pieces(list: Array) -> void:
	for pc in list:
		_add(pc)

func _add(pc: Dictionary) -> void:
	pieces.append(pc)
	var node := BuildPieces.make(pc["type"])
	add_child(node)
	node.global_position = pc["pos"]
	node.rotation.y = pc["rot"] * PI * 0.5
	var body := node.get_node_or_null("Body")
	if body:
		body.set_meta("piece", pc)
	_nodes[_key(pc)] = node
	match pc["type"]:
		&"chest":
			_use(node, "収納箱を開ける", func(): chest_opened.emit())
		&"bed":
			_use(node, "眠る", func(): bed_used.emit())
		&"campfire":
			_use(node, "焚き火で休む", func(): campfire_used.emit())
			base_changed.emit(pc["pos"])

static func _key(pc: Dictionary) -> String:
	return "%s@%.2f,%.2f,%.2f/%d" % [pc["type"], pc["pos"].x, pc["pos"].y, pc["pos"].z, pc["rot"]]

func _use(node: Node3D, action: String, cb: Callable) -> void:
	var i := Interactable.make(action, 2.2, cb)
	node.add_child(i)

func remove_piece(pc: Dictionary) -> void:
	var i := pieces.find(pc)
	if i < 0:
		return
	pieces.remove_at(i)
	var node: Node3D = _nodes.get(_key(pc))
	_nodes.erase(_key(pc))
	if node:
		node.queue_free()
	if pc["type"] == &"campfire":
		base_changed.emit(Vector3.INF)

# --- build mode ---------------------------------------------------------------

func set_active(on: bool) -> void:
	if active == on:
		return
	if on and player.in_dungeon:
		return # no building underground
	active = on
	player.building = on
	if not on and _ghost:
		_ghost.queue_free()
		_ghost = null
		_ghost_type = &""
	mode_changed.emit(on)

func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			select(selected - 1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			select(selected + 1)
	elif event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode
		if k >= KEY_1 and k <= KEY_9:
			select(k - KEY_1)
		elif k == KEY_0:
			select(9)
		elif k == KEY_MINUS:
			select(10)
		elif k == KEY_EQUAL:
			select(11)

func select(i: int) -> void:
	selected = posmod(i, BuildCatalog.ORDER.size())

func _physics_process(delta: float) -> void:
	_t += delta
	for n in _nodes.values():
		for l in n.get_children():
			if l is OmniLight3D and l.has_meta("flicker"):
				l.light_energy = l.get_meta("base_e") * (0.85 + 0.15 * sin(_t * 11.0 + l.get_instance_id()) * sin(_t * 7.3))
	if player == null:
		return
	var can := player.input_enabled and not UiState.any_open() and not player.combat.stats.is_dead()
	if Input.is_action_just_pressed("build") and can:
		set_active(not active)
	if not active:
		return
	if not can:
		if _ghost:
			_ghost.visible = false
		return
	if Input.is_action_just_pressed("rotate_piece"):
		rot = (rot + 1) % 4
	if Input.is_action_just_pressed("quick_heal"):
		select(selected + 1)
	_update_aim()
	if Input.is_action_just_pressed("attack") and _aim.get("ok", false):
		var pc := {"type": selected_type(), "pos": _aim["pos"], "rot": _aim["rot"]}
		BuildCatalog.pay(player.combat.inv, pc["type"], player.combat.studies)
		_add(pc)
		player.combat.studies.on_piece_placed(pc["type"], pieces.size())
		Burst.spawn(self, pc["pos"] + Vector3.UP * 0.5, Color(0.9, 0.8, 0.6), 18)
	elif Input.is_action_just_pressed("remove_piece") and _aim.get("target") != null:
		var tgt: Dictionary = _aim["target"]
		BuildCatalog.refund(player.combat.inv, tgt["type"], player.combat.studies)
		remove_piece(tgt)

func _update_aim() -> void:
	var cam := get_viewport().get_camera_3d()
	var t := selected_type()
	_aim = {"ok": false, "reason": "", "target": null}
	if cam == null:
		return
	var from := cam.global_position
	var dir := -cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * REACH, 1)
	q.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var pp := player.global_position
	if hit.is_empty() or Vector2(hit["position"].x - pp.x, hit["position"].z - pp.z).length() > MAX_FROM_PLAYER:
		# Looking at the sky or far away: build on the ground a few steps ahead instead.
		var fwd := Vector3(dir.x, 0, dir.z).normalized()
		var g := pp + fwd * FALLBACK_AHEAD
		hit = {"position": Vector3(g.x, gen.height_at(g.x, g.z), g.z), "normal": Vector3.UP, "collider": null}
	var col: Object = hit["collider"]
	if col and col.has_meta("piece"):
		_aim["target"] = col.get_meta("piece")
	var s := BuildGrid.snap(t, hit["position"], hit["normal"], pieces, gen.height_at, rot)
	var pos: Vector3 = s["pos"]
	var ok := true
	if not BuildCatalog.can_afford(player.combat.inv, t, player.combat.studies):
		ok = false
		_aim["reason"] = "材料が足りない（%s）" % BuildCatalog.cost_text(t, player.combat.studies)
	elif BuildGrid.occupied(t, pos, s["rot"], pieces):
		ok = false
		_aim["reason"] = "もう置いてある"
	elif t == &"campfire" and base_pos() != Vector3.INF:
		ok = false
		_aim["reason"] = "拠点の焚き火はひとつだけ（Xで今の焚き火を片付けられる）"
	elif Vector2(pos.x - player.global_position.x, pos.z - player.global_position.z).length() > MAX_FROM_PLAYER:
		ok = false
		_aim["reason"] = "遠すぎる"
	elif MonsterSpawner.in_safe_zone(pos, [[Village.CENTER, Village.CLEAR_RADIUS]]):
		ok = false
		_aim["reason"] = "里の中には建てられない"
	_aim["ok"] = ok
	_aim["pos"] = pos
	_aim["rot"] = s["rot"]
	_show_ghost(t, true, pos, s["rot"], ok)

func aim_info() -> Dictionary:
	return _aim

func _show_ghost(t: StringName, visible_: bool, pos: Vector3, r: int, ok: bool) -> void:
	if _ghost_type != t:
		if _ghost:
			_ghost.queue_free()
		_ghost = BuildPieces.make(t, false)
		for n in _ghost.find_children("*", "", true, false):
			if n is OmniLight3D or n is GPUParticles3D:
				n.queue_free()
		add_child(_ghost)
		_ghost_type = t
	_ghost.visible = visible_
	if not visible_:
		return
	_ghost.global_position = pos
	_ghost.rotation.y = r * PI * 0.5
	for mi in _ghost.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = _ghost_ok_mat if ok else _ghost_bad_mat
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func to_data() -> Dictionary:
	return {"pieces": BuildGrid.to_data(pieces), "storage": storage.to_dict()}

func from_data(d: Variant) -> void:
	if not d is Dictionary:
		return
	storage.from_dict(d.get("storage", {}))
	load_pieces(BuildGrid.from_data(d.get("pieces", [])))
