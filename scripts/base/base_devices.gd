class_name BaseDevices
extends Node3D
## The base devices at play (4-3): the creatures in the pens, calming a weakened monster, the
## observation tower (climb, reveal, far sight), the transfer and marker stones, and opening the
## pen / desk / transfer screens. The numbers live in BaseState; this node wires them to the world.

signal toast(text: String)
signal save_requested

const TAME_REACH := 3.0 ## m to a weakened monster
const TAME_SHOW := 0.6 ## HP share below which the calm prompt appears (with its reason)
const XFER_CONFIRM := 4.0 ## s to press X again before taking the transfer stone down

var state := BaseState.new()
var service := PenService.new(state)
var build: BuildSystem
var player: Player
var gen: TerrainGen
var hud: CombatHud
var compass: Compass
var rig: Node3D ## the camera rig, moved along with the player on a warp
## Set by the world: in a dungeon?; clear the map at (pos, r); undiscovered things [{pos}] for the
## tower; open screens; anything open that should stop a transfer.
var in_dungeon: Callable
var reveal: Callable
var tower_targets: Callable
var open_pen: Callable
var open_lab: Callable
var open_transfer: Callable
## The tower the player stands on ({} when not on one).
var on_tower: Dictionary = {}
var _creatures := {} ## id -> PenCreature
var _tame_point: Interactable
var _heart: Label3D
var _taming := false
var _scan := 0.0
var _xfer_confirm := -100.0
var _status: Label
var _status_layer: CanvasLayer
var _tower_hint_t := 0.0
var _tower_count := 0

func setup(p_build: BuildSystem, p_player: Player, p_gen: TerrainGen, p_hud: CombatHud) -> void:
	build = p_build
	player = p_player
	gen = p_gen
	hud = p_hud
	state.studies = player.combat.studies
	build.device_used.connect(_on_device_used)
	build.devices_changed.connect(_on_devices_changed)
	build.remove_guard = _remove_guard
	build.can_build = func(): return on_tower.is_empty()
	state.changed.connect(_refresh_creatures)
	_tame_point = Interactable.make("なだめる", TAME_REACH, _on_tame)
	add_child(_tame_point)
	_heart = Label3D.new()
	_heart.text = "♥"
	_heart.font = UiFont.get_font()
	_heart.font_size = 96
	_heart.pixel_size = 0.006
	_heart.outline_size = 12
	_heart.modulate = Color(1.0, 0.45, 0.6)
	_heart.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_heart.no_depth_test = true
	_heart.visible = false
	add_child(_heart)
	_status_layer = CanvasLayer.new()
	_status_layer.layer = 5
	add_child(_status_layer)
	_status = GameMenu.label("", 18, Color(0.75, 0.92, 1.0))
	_status.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_status.add_theme_constant_override("outline_size", 6)
	_status.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_status.offset_top = 64
	_status.offset_left = -300
	_status.offset_right = 300
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.visible = false
	_status_layer.add_child(_status)

# --- static rules (tests) -------------------------------------------------------------

## The undiscovered `targets` ([{"pos"}]) within `r` of any standing tower.
static func in_tower_range(targets: Array, towers: Array, r: float) -> Array:
	return targets.filter(func(t):
		for tw in towers:
			if Vector2(t["pos"].x - tw.x, t["pos"].z - tw.z).length() <= r:
				return true
		return false)

static func monster_near(at: Vector3, monsters: Array) -> bool:
	for m in monsters:
		if Vector2(m.x - at.x, m.z - at.z).length() < BaseData.XFER_MONSTER:
			return true
	return false

static func return_block(has_stone: bool) -> String:
	return "" if has_stone else "戻る先の転送石がない"

## Pen huts, the desk and the transfer stone work only while the base campfire stands.
static func use_block(t: StringName, has_base: bool) -> String:
	if t in [&"pen_hut", &"study_desk", &"transfer_stone"] and not has_base:
		return "拠点の焚き火がない"
	return ""

static func chest_in_reach(at: Vector3, chests: Array) -> bool:
	for c in chests:
		if Vector2(c.x - at.x, c.z - at.z).length() <= BuildSystem.CHEST_REACH:
			return true
	return false

# --- saving ------------------------------------------------------------------------------

func load_state(d) -> void:
	state.from_dict(d)
	state.cap_per_pen = player.combat.studies.pen_capacity_per_hut()
	_on_devices_changed()

func huts() -> Array:
	return build.of_type(&"pen_hut").map(func(pc): return pc["pos"])

func towers() -> Array:
	return build.of_type(&"obs_tower").map(func(pc): return pc["pos"])

## Where to save the player: the tower's foot when on top.
func save_pos(at: Vector3) -> Vector3:
	return _tower_foot(on_tower) if not on_tower.is_empty() else at

# --- every frame ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if player == null:
		return
	state.cap_per_pen = player.combat.studies.pen_capacity_per_hut()
	state.advance(delta)
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.1
		_update_tame()
		_update_creature_view()
	_update_tower(delta)

func _update_creature_view() -> void:
	var p := player.global_position
	for c in _creatures.values():
		var near: bool = c.global_position.distance_to(p) < BaseData.PEN_VIEW
		c.visible = near
		c.set_physics_process(near)
		if near != c.pat.is_in_group("interactable"):
			if near:
				c.pat.add_to_group("interactable")
			else:
				c.pat.remove_from_group("interactable")

# --- the pens ------------------------------------------------------------------------------

func _on_devices_changed() -> void:
	state.sync_pens(huts())
	_name_markers()

func _refresh_creatures() -> void:
	var want := {}
	for p in state.pens:
		for c in p["creatures"]:
			want[c["id"]] = [c, p["at"]]
	for id in _creatures.keys():
		var node: PenCreature = _creatures[id]
		if not want.has(id) or not node.pen_center.is_equal_approx(want[id][1]):
			node.queue_free()
			_creatures.erase(id)
	var eye := player.combat.studies.unlocked(&"rare_eye")
	for id in want:
		var rec: Dictionary = want[id][0]
		if not _creatures.has(id):
			var node := PenCreature.create(rec, want[id][1], gen, pet)
			add_child(node)
			_creatures[id] = node
		var label := BaseData.creature_name(rec) + (" ★" if (eye and rec["rare"]) or BaseData.is_nushi(rec) else "")
		_creatures[id].set_label(label)

## なでる
func pet(id: int) -> void:
	var g := state.pet(id)
	var node: PenCreature = _creatures.get(id)
	if node:
		node.hearts()
	player.play_oneshot("Interact", 0.6)
	var c := state.find(id)
	if c.is_empty():
		return
	var nm := BaseData.species_name(c["sp"])
	if g > 0.0:
		toast.emit("%sをなでた（なつき度 %d）" % [nm, int(c["bond"])])
	elif g == 0.0:
		toast.emit("%sはうれしそうだ（今日はもう十分なついた）" % nm)

func pen_index(pc: Dictionary) -> int:
	return state.pen_at(pc["pos"])

# --- calming a monster ----------------------------------------------------------------------

func _update_tame() -> void:
	var st := player.combat.studies
	var best: Monster = null
	if st.unlocked(&"pen_hut") and not _taming and on_tower.is_empty():
		var best_d := TAME_REACH
		for m in get_tree().get_nodes_in_group("monster"):
			if not (m is Monster) or not m.alive() or not m.spec.tameable:
				continue
			var d: float = m.global_position.distance_to(player.global_position)
			if d < best_d and float(m.hp) / m.spec.hp <= TAME_SHOW:
				best = m
				best_d = d
	var on := best != null
	if on != _tame_point.is_in_group("interactable"):
		if on:
			_tame_point.add_to_group("interactable")
		else:
			_tame_point.remove_from_group("interactable")
	if not on:
		_heart.visible = false
		_tame_point.set_meta("target", null)
		return
	_tame_point.global_position = best.global_position
	_tame_point.set_meta("target", best)
	var why := _tame_why(best)
	_tame_point.action = "なだめる（%s×%d）" % [ItemDB.get_item(BaseData.favorite(best.spec.id)).name, BaseData.TAME_COST] if why == "" else why
	_heart.visible = why == ""
	_heart.global_position = best.global_position + Vector3.UP * (best._vis["height"] + 1.0)

func _tame_why(m: Monster) -> String:
	return BaseData.tame_block({"boss": false, "hp_ratio": float(m.hp) / m.spec.hp,
		"have": player.combat.inv.count(BaseData.favorite(m.spec.id)), "free": state.free_slots(), "sp": m.spec.id})

func _on_tame() -> void:
	var m = _tame_point.get_meta("target", null)
	if m == null or not is_instance_valid(m) or not m.alive() or _taming:
		return
	var why := _tame_why(m)
	if why != "":
		toast.emit(why)
		return
	_taming = true
	_heart.visible = false
	m.set_physics_process(false) # holds still while it sniffs the food
	player.play_oneshot("Interact", BaseData.TAME_TIME)
	await get_tree().create_timer(BaseData.TAME_TIME).timeout
	_taming = false
	if not is_instance_valid(m) or not m.alive():
		return
	m.set_physics_process(true)
	var st := player.combat.studies
	var hp_ratio: float = float(m.hp) / m.spec.hp
	var first: bool = not m.spec.id in state.firsts["tame"]
	# 4-4: the wild one's looks come along; used to people is easier, a 主 harder
	var bonus: float = EcoData.TAME_M * m.spec.m + (EcoData.NUSHI_TAME if m.spec.nushi else 0.0)
	var rec := state.try_tame(m.spec.id, m.spec.tier, st.species_stars(m.spec.id), hp_ratio, player.combat.inv, EcoRules.traits(m.spec), bonus)
	var nm := EcoData.form_name(m.spec.id, m.spec.form) if m.spec.region >= 0 else BaseData.species_name(m.spec.id)
	if rec.is_empty():
		toast.emit("そっぽを向かれた…")
		save_requested.emit()
		return
	Burst.spawn(get_parent(), m.global_position + Vector3.UP * 0.8, Color(1.0, 0.5, 0.65), 26)
	m.tamed_away()
	toast.emit("%sがなついた（飼育小屋へ）" % nm)
	if first:
		toast.emit("%sの飼い方がわかった" % nm)
	save_requested.emit()

# --- device use -------------------------------------------------------------------------------

func _on_device_used(t: StringName, pc: Dictionary, top: bool) -> void:
	var why := use_block(t, build.base_pos() != Vector3.INF)
	if why != "":
		toast.emit(why)
		return
	match t:
		&"pen_hut":
			if open_pen.is_valid():
				open_pen.call(pen_index(pc))
		&"study_desk":
			if open_lab.is_valid():
				open_lab.call()
		&"transfer_stone":
			if open_transfer.is_valid():
				open_transfer.call()
		&"marker_stone":
			var stones := build.of_type(&"transfer_stone")
			var rb := return_block(not stones.is_empty())
			if rb != "":
				toast.emit(rb)
			else:
				transfer_to(stones[0]["pos"], "転送石")
		&"obs_tower":
			if top:
				descend()
			else:
				climb(pc)

## Where a transfer lands next to a stone.
func landing(at: Vector3) -> Vector3:
	var p := at + BaseData.XFER_OFFSET
	return Vector3(p.x, maxf(gen.height_at(p.x, p.z), at.y) + 0.3, p.z)

func transfer_block() -> String:
	var ms := get_tree().get_nodes_in_group("monster").filter(func(m): return m is Monster and m.alive()).map(func(m): return m.global_position)
	return BaseData.transfer_block({"in_dungeon": in_dungeon.is_valid() and in_dungeon.call(), "in_realm": player.realm != &"",
		"monster_near": monster_near(player.global_position, ms), "cool": state.xfer_cool,
		"busy": player.combat.stats.is_dead() or not on_tower.is_empty()})

## Goes to `at` (a stone, or the village when `village`). Returns "" or why not.
func transfer_to(at: Vector3, name: String, village := false) -> String:
	var why := transfer_block()
	if why != "":
		toast.emit(why)
		return why
	state.xfer_cool = BaseData.XFER_COOL
	var dest := landing(at) if not village else Vector3(at.x, gen.height_at(at.x, at.z) + 0.3, at.z)
	Burst.spawn(get_parent(), player.global_position + Vector3.UP, Color(0.5, 0.9, 1.0), 30)
	hud.quick_fade(func():
		player.place_at(dest)
		_move_rig()
		Burst.spawn(get_parent(), dest + Vector3.UP, Color(0.5, 0.9, 1.0), 30)
		toast.emit("%sへ移った" % name)
		save_requested.emit(), 0.5)
	return ""

## For the transfer screen: [[name, pos, village?], ...]
func destinations() -> Array:
	var out := []
	for pc in build.of_type(&"marker_stone"):
		out.append(["標の石 %s" % marker_name(pc), pc["pos"], false])
	out.append(["風見の里", Village.CENTER + Vector3(0, 0, 6), true])
	return out

# --- marker names ---------------------------------------------------------------------------

var marker_names := {} ## tower_key(pos) -> "A"

func marker_name(pc: Dictionary) -> String:
	return marker_names.get(BaseState.tower_key(pc["pos"]), "?")

func _name_markers() -> void:
	var live := {}
	for pc in build.of_type(&"marker_stone"):
		live[BaseState.tower_key(pc["pos"])] = pc
	for k in marker_names.keys():
		if not live.has(k):
			marker_names.erase(k)
	for k in live:
		if not marker_names.has(k):
			marker_names[k] = BaseData.marker_letter(marker_names.values())
		var node := build.node_of(live[k])
		if node and node.get_node_or_null("Name") == null:
			var l := Label3D.new()
			l.name = "Name"
			l.font = UiFont.get_font()
			l.font_size = 52
			l.pixel_size = 0.006
			l.outline_size = 10
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.modulate = Color(0.7, 0.95, 1.0)
			l.position.y = 2.4
			node.add_child(l)
		if node:
			(node.get_node("Name") as Label3D).text = "標の石 %s" % marker_names[k]

# --- taking devices down -------------------------------------------------------------------------

func _remove_guard(pc: Dictionary) -> String:
	match pc["type"]:
		&"pen_hut":
			var why := state.remove_block(pc["pos"])
			if why != "":
				return why
			state.remove_pen(pc["pos"], player.combat.inv)
		&"obs_tower":
			if not on_tower.is_empty():
				return "塔の上にいる間は片付けられない"
		&"transfer_stone":
			if not build.of_type(&"marker_stone").is_empty() and _now() - _xfer_confirm > XFER_CONFIRM:
				_xfer_confirm = _now()
				return "標の石に行ったまま戻れなくなります。片付けるなら、もう一度 X"
	return ""

static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

# --- the observation tower -----------------------------------------------------------------------

func _tower_foot(pc: Dictionary) -> Vector3:
	var off := Vector3(0, 0, 2.8).rotated(Vector3.UP, BuildGrid.angle_of(pc) * PI / 12.0)
	var p: Vector3 = pc["pos"] + off
	return Vector3(p.x, maxf(gen.height_at(p.x, p.z), pc["pos"].y) + 0.3, p.z)

func climb(pc: Dictionary) -> void:
	if build.active:
		build.set_active(false)
	hud.quick_fade(func():
		on_tower = pc
		player.place_at(pc["pos"] + Vector3(0, BuildSystem.TOWER_TOP + 0.3, 0))
		_move_rig()
		if state.first_climb(pc["pos"]):
			if reveal.is_valid():
				reveal.call(pc["pos"], BaseData.TOWER_REVEAL)
			toast.emit("見晴らし：地図が広がった")
			save_requested.emit(), 0.4)

func descend() -> void:
	var pc := on_tower
	if pc.is_empty():
		return
	hud.quick_fade(func():
		on_tower = {}
		player.place_at(_tower_foot(pc))
		_move_rig(), 0.4)

func _move_rig() -> void:
	if rig:
		rig.global_position = player.global_position

## Things the tower shows: the undiscovered ones within range of the tower stood on.
func tower_view() -> Array:
	if on_tower.is_empty() or not tower_targets.is_valid():
		return []
	return in_tower_range(tower_targets.call(), [on_tower["pos"]], player.combat.studies.tower_range())

## Map marks while towers stand: undiscovered things within range of any tower.
func tower_marks() -> Array:
	if not tower_targets.is_valid():
		return []
	return in_tower_range(tower_targets.call(), towers(), player.combat.studies.tower_range())

func _update_tower(delta: float) -> void:
	if not on_tower.is_empty():
		var top: Vector3 = on_tower["pos"] + Vector3(0, BuildSystem.TOWER_TOP, 0)
		if player.global_position.distance_to(top) > 5.0 or not build.pieces.has(on_tower):
			on_tower = {}
	if compass:
		compass.extra_hints = [] if on_tower.is_empty() else tower_view().map(func(t): return t["pos"])
	_tower_hint_t -= delta
	if _tower_hint_t <= 0.0:
		_tower_hint_t = 0.5
		_tower_count = tower_view().size() if not on_tower.is_empty() else 0
	_status.visible = not on_tower.is_empty()
	if _status.visible:
		_status.text = "観測中：%dm 以内の未発見 %d か所（コンパスに光る）　［E］おりる" % [int(player.combat.studies.tower_range()), _tower_count]
