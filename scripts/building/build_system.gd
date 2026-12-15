class_name BuildSystem
extends Node3D
## Holds every built piece, and runs build mode (B): aim, ghost preview, place (click / RB),
## rotate (Q), remove (X, refunds), choose the piece (wheel / R through all, 1-9,0 inside the
## group, N next group). 4-3: building sets, the base devices, 自由置き (V, Z/C), 400 pieces at most.

signal base_changed(pos: Vector3) ## Vector3.INF when the campfire is removed
signal chest_opened
signal bed_used
signal campfire_used
signal mode_changed(on: bool)
signal markers_changed ## a 標の石 was placed or removed (its ward)
signal devices_changed ## a base device (pen hut, tower, stones, desk) was placed or removed
signal device_used(type: StringName, pc: Dictionary, top: bool) ## E on a device (`top`: on the tower)
signal notice(text: String)

const REACH := 24.0 ## m from the camera
const FALLBACK_AHEAD := 4.5 ## m in front of the player when the aim finds nothing close
const MAX_FROM_PLAYER := 9.0
const MAX_PIECES := 400
const CHEST_REACH := 20.0 ## 整った収納: chests this close lend their contents as materials
const ROTATE_REPEAT := 0.15 ## s between 15° turns while Q is held (自由置き)
const MARKER_MIN := 60.0 ## m between the transfer stone and a marker stone
const MARKER_RISE := 2.5 ## m: a marker stone goes no higher above the player's feet
const TOWER_TOP := 9.0 ## m: the lookout floor of the observation tower
const DEVICES := [&"pen_hut", &"obs_tower", &"transfer_stone", &"marker_stone", &"study_desk"]

var gen: TerrainGen
var player: Player
var pieces: Array = [] ## {"type", "pos", "rot", "a"}
var storage := ItemStore.new()
var active := false
var selected := 0
var rot := 0 ## grid mode: 0..3
var angle := 0 ## 自由置き: 0..23 (15° steps)
var free := false ## 自由置き on (kept while the game runs, not saved)
var lift := 0.0 ## 自由置き: added height (m)
## Optional hooks set by the world: why a piece may not be removed now ("" = fine), and whether
## building is allowed at all now (false on top of a tower).
var remove_guard: Callable
var can_build: Callable
var _nodes := {} ## piece Dictionary (by instance key) -> Node3D
var _flickers: Array = [] ## fire lights of placed pieces (was a walk over every piece each tick)
var _ghost: Node3D
var _ghost_type: String = ""
var _ghost_ok_mat: StandardMaterial3D
var _ghost_bad_mat: StandardMaterial3D
var _aim: Dictionary = {} ## {"ok": bool, "pos", "rot", "a", "reason": String, "target": piece or null, "parts": Array}
var _t := 0.0
var _rot_hold := 0.0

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

func category() -> int:
	return BuildCatalog.category_of(selected_type())

func studies() -> Studies:
	return player.combat.studies if player else null

func base_pos() -> Vector3:
	for pc in pieces:
		if pc["type"] == &"campfire":
			return pc["pos"]
	return Vector3.INF

func of_type(t: StringName) -> Array:
	return pieces.filter(func(pc): return pc["type"] == t)

func count_of(t: StringName) -> int:
	return of_type(t).size()

func marker_positions() -> Array:
	return of_type(&"marker_stone").map(func(pc): return pc["pos"])

## 整った収納: the chests' contents when standing within CHEST_REACH of one (else null).
func material_store() -> ItemStore:
	if player == null or not studies().unlocked(&"storage_list"):
		return null
	return storage if near_chest(player.global_position) else null

func near_chest(at: Vector3) -> bool:
	for pc in of_type(&"chest"):
		if Vector2(pc["pos"].x - at.x, pc["pos"].z - at.z).length() <= CHEST_REACH:
			return true
	return false

static func over_limit(count: int, adding: int) -> bool:
	return count + adding > MAX_PIECES

## Rules a base device needs that the grid does not know ("" = may go here).
## ctx: {"base": Vector3, "base_r": float, "pieces": Array, "player_y": float, "height_fn": Callable}
static func device_reason(t: StringName, pos: Vector3, ctx: Dictionary) -> String:
	var d: Dictionary = BuildCatalog.DATA.get(t, {})
	if d.has("in_base"):
		var base: Vector3 = ctx.get("base", Vector3.INF)
		if base == Vector3.INF:
			return "先に拠点の焚き火を置く"
		var margin: float = d["in_base"]
		if Vector2(pos.x - base.x, pos.z - base.z).length() > float(ctx.get("base_r", 32.0)) - margin:
			return "拠点の魔物よけの内側（端から %dm 以上中）に置く" % int(margin) if margin > 0.0 else "拠点の魔物よけの内側に置く"
	if t in [&"obs_tower", &"marker_stone"] and pos.y < TerrainGen.WATER_LEVEL:
		return "水の中には置けない"
	if t == &"marker_stone":
		for pc in ctx.get("pieces", []):
			if pc["type"] == &"transfer_stone" and Vector2(pc["pos"].x - pos.x, pc["pos"].z - pos.z).length() < MARKER_MIN:
				return "転送石から %dm 以上離す" % int(MARKER_MIN)
		if absf(pos.y - float(ctx.get("player_y", pos.y))) > MARKER_RISE:
			return "足元との高さの差が大きすぎる"
	var hf = ctx.get("height_fn")
	if hf is Callable and hf.is_valid() and not BuildGrid.slope_ok(t, pos, hf):
		return "傾きが大きすぎる"
	return ""

# --- pieces -------------------------------------------------------------------

func load_pieces(list: Array) -> void:
	for pc in list:
		_add(pc)

func _add(pc: Dictionary) -> void:
	if not pc.has("a"):
		pc["a"] = int(pc.get("rot", 0)) * 6
	pieces.append(pc)
	var node := BuildPieces.make(pc["type"])
	BuildPieces.bake(node, pc["type"])
	for l in node.get_children():
		if l is OmniLight3D and l.has_meta("flicker"):
			_flickers.append(l)
	add_child(node)
	node.global_position = pc["pos"]
	node.rotation.y = pc["a"] * PI / 12.0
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
		&"pen_hut":
			var i := Interactable.make("飼育小屋を見る", 2.4, func(): device_used.emit(&"pen_hut", pc, false))
			i.position = BuildPieces.PEN_SIGN # by the sign at the gate
			node.add_child(i)
		&"obs_tower":
			_use(node, "のぼる", func(): device_used.emit(&"obs_tower", pc, false), 3.2)
			var top := Interactable.make("おりる", 3.0, func(): device_used.emit(&"obs_tower", pc, true))
			top.position = Vector3(0, TOWER_TOP, 0)
			node.add_child(top)
		&"transfer_stone":
			_use(node, "転送石を使う", func(): device_used.emit(&"transfer_stone", pc, false))
		&"marker_stone":
			_use(node, "転送石へ戻る", func(): device_used.emit(&"marker_stone", pc, false))
		&"study_desk":
			_use(node, "研究台を使う", func(): device_used.emit(&"study_desk", pc, false))
	if pc["type"] == &"marker_stone":
		markers_changed.emit()
	if pc["type"] in DEVICES:
		devices_changed.emit()

static func _key(pc: Dictionary) -> String:
	return "%s@%.2f,%.2f,%.2f/%d" % [pc["type"], pc["pos"].x, pc["pos"].y, pc["pos"].z, BuildGrid.angle_of(pc)]

func node_of(pc: Dictionary) -> Node3D:
	return _nodes.get(_key(pc))

func _use(node: Node3D, action: String, cb: Callable, r := 2.2) -> void:
	var i := Interactable.make(action, r, cb)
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
	if pc["type"] == &"marker_stone":
		markers_changed.emit()
	if pc["type"] in DEVICES:
		devices_changed.emit()

# --- build mode ---------------------------------------------------------------

func set_active(on: bool) -> void:
	if active == on:
		return
	if on and (player.in_dungeon or (can_build.is_valid() and not can_build.call())):
		return # no building underground or on a tower
	active = on
	player.building = on
	if not on and _ghost:
		_ghost.queue_free()
		_ghost = null
		_ghost_type = ""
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
			select_in_category(k - KEY_1)
		elif k == KEY_0:
			select_in_category(9)

func select(i: int) -> void:
	selected = posmod(i, BuildCatalog.ORDER.size())

## The n-th piece of the current group (nothing when the group is shorter).
func select_in_category(n: int) -> void:
	var types: Array = BuildCatalog.CATEGORIES[category()]["types"]
	if n >= 0 and n < types.size():
		selected = BuildCatalog.ORDER.find(types[n])

func next_category() -> void:
	var c := (category() + 1) % BuildCatalog.CATEGORIES.size()
	selected = BuildCatalog.ORDER.find(BuildCatalog.CATEGORIES[c]["types"][0])

## V: grid ⇄ free placement (建築 free_place). Switching resets the lift.
func toggle_free() -> void:
	if not studies().unlocked(&"free_place"):
		notice.emit("自由置きは、%s「自由な造り」で使えるようになる" % StudyData.need_text(&"free_place").replace(" で解放", ""))
		return
	free = not free
	lift = 0.0
	if free:
		angle = rot * 6
	else:
		rot = angle / 6
		angle = rot * 6

func _physics_process(delta: float) -> void:
	_t += delta
	if not _flickers.is_empty():
		_flickers = _flickers.filter(func(l): return is_instance_valid(l))
		for l in _flickers:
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
	_keys(delta)
	_update_aim()
	if Input.is_action_just_pressed("attack") and _aim.get("ok", false):
		_place()
	elif Input.is_action_just_pressed("remove_piece") and _aim.get("target") != null:
		_remove(_aim["target"])

## Keys that only work in build mode: Q, R, N, V, Z, C.
func _keys(delta: float) -> void:
	var piece_free := free and BuildCatalog.kind_of(selected_type()) == &"object"
	if Input.is_action_just_pressed("rotate_piece"):
		_turn()
		_rot_hold = 0.0
	elif Input.is_action_pressed("rotate_piece") and piece_free:
		_rot_hold += delta
		if _rot_hold >= 0.35: # held: keep turning every 0.15 s
			_rot_hold -= ROTATE_REPEAT
			_turn()
	if Input.is_action_just_pressed("quick_heal"):
		select(selected + 1)
	if Input.is_action_just_pressed("build_category"):
		next_category()
	if Input.is_action_just_pressed("build_free"):
		toggle_free()
	if free and Input.is_action_just_pressed("build_down"):
		lift = BuildGrid.step_lift(lift, -1)
	if free and Input.is_action_just_pressed("build_up"):
		lift = BuildGrid.step_lift(lift, 1)

func _turn() -> void:
	if free:
		angle = BuildGrid.next_angle(angle, true)
		rot = angle / 6
	else:
		rot = (rot + 1) % 4
		angle = rot * 6

func _place() -> void:
	var t := selected_type()
	var st := studies()
	var placed: Array = _aim["parts"] if BuildCatalog.is_set(t) else [{"type": t, "pos": _aim["pos"], "rot": _aim["rot"], "a": _aim["a"]}]
	BuildCatalog.pay(player.combat.inv, t, st, material_store())
	for pc in placed:
		_add(pc)
		st.on_piece_placed(pc["type"], pieces.size())
	Burst.spawn(self, _aim["pos"] + Vector3.UP * 0.5, Color(0.9, 0.8, 0.6), 18 if placed.size() == 1 else 40)
	if t in DEVICES or BuildCatalog.is_set(t):
		notice.emit("%sを置いた" % BuildCatalog.name_of(t).replace("（セット）", ""))

func _remove(tgt: Dictionary) -> void:
	if remove_guard.is_valid():
		var why: String = remove_guard.call(tgt)
		if why != "":
			notice.emit(why)
			return
	BuildCatalog.refund(player.combat.inv, tgt["type"], studies())
	remove_piece(tgt)

## For the bar: {"on", "lift", "deg"}.
func free_info() -> Dictionary:
	return {"on": free, "lift": lift, "deg": angle * 15}

func _update_aim() -> void:
	var cam := get_viewport().get_camera_3d()
	var t := selected_type()
	_aim = {"ok": false, "reason": "", "target": null, "parts": []}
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
	var s := BuildGrid.snap(t, hit["position"], hit["normal"], pieces, gen.height_at, rot, {"free": free, "a": angle, "lift": lift})
	var pos: Vector3 = s["pos"]
	var parts: Array = BuildGrid.set_parts(t, pos, rot) if BuildCatalog.is_set(t) else []
	_aim["parts"] = parts
	var reason := _reason(t, pos, s["rot"], parts)
	_aim["reason"] = reason
	_aim["ok"] = reason == ""
	_aim["pos"] = pos
	_aim["rot"] = s["rot"]
	_aim["a"] = s["a"]
	_show_ghost(t, pos, s["a"], _aim["ok"], parts)

## Why `t` cannot go at `pos` ("" = it can), in the order the player can fix things.
func _reason(t: StringName, pos: Vector3, r: int, parts: Array) -> String:
	var st := studies()
	var pp := player.global_position
	var why := BuildCatalog.locked_reason(t, st)
	if why != "":
		return why
	var lim := BuildCatalog.limit(t, st)
	if lim >= 0 and count_of(t) >= lim:
		return "拠点の焚き火はひとつだけ（Xで今の焚き火を片付けられる）" if t == &"campfire" else "%sは %d つまで" % [BuildCatalog.name_of(t), lim]
	if over_limit(pieces.size(), maxi(parts.size(), 1)):
		return "部品が多すぎる（%d個まで）" % MAX_PIECES
	if not BuildCatalog.can_afford(player.combat.inv, t, st, material_store()):
		return "材料が足りない"
	if not parts.is_empty():
		why = BuildGrid.set_blocked(parts, pieces)
	elif BuildGrid.occupied(t, pos, r, pieces, free):
		why = "もう置いてある"
	if why != "":
		return why
	var spots: Array = parts.map(func(p): return p["pos"]) if not parts.is_empty() else [pos]
	var big_r := BuildCatalog.footprint(t) if BuildCatalog.is_big(t) else 0.0
	for sp in spots:
		if Vector2(sp.x - pp.x, sp.z - pp.z).length() > MAX_FROM_PLAYER + (4.5 if not parts.is_empty() else big_r):
			return "遠すぎる"
		if MonsterSpawner.in_safe_zone(sp, [[Village.CENTER, Village.CLEAR_RADIUS + big_r]]):
			return "里の中には建てられない"
	if t in DEVICES:
		return device_reason(t, pos, {"base": base_pos(), "base_r": st.base_safe_radius(), "pieces": pieces,
			"player_y": pp.y, "height_fn": gen.height_at})
	return ""

func aim_info() -> Dictionary:
	return _aim

func _show_ghost(t: StringName, pos: Vector3, a: int, ok: bool, parts: Array) -> void:
	var gkey := "%s/%d" % [t, rot] if not parts.is_empty() else String(t)
	if _ghost_type != gkey:
		if _ghost:
			_ghost.queue_free()
		if parts.is_empty():
			_ghost = BuildPieces.make(t, false)
		else:
			_ghost = Node3D.new()
			for p in parts:
				var n := BuildPieces.make(p["type"], false)
				n.position = p["pos"] - pos
				n.rotation.y = p["a"] * PI / 12.0
				_ghost.add_child(n)
		for n in _ghost.find_children("*", "", true, false):
			if n is OmniLight3D or n is GPUParticles3D or n is Label3D:
				n.queue_free()
		add_child(_ghost)
		_ghost_type = gkey
	_ghost.visible = true
	_ghost.global_position = pos
	_ghost.rotation.y = 0.0 if not parts.is_empty() else a * PI / 12.0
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
