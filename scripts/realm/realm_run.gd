class_name RealmRun
extends Node3D
## The far realms (4-5〜4-7), shared part: their entrances on the map, going in and out (built far
## from the map in the same scene, like the dungeons), falling, shrines, chests, finds, the
## guardian and its mark, saving (Discovery.extra["realms"] through RealmProgress).
## 4-5 builds the floating land (SkyRealm); 4-6 / 4-7 add their builders in `_build_inside`.

signal entered(site: Dictionary)
signal left(site: Dictionary)
signal boss_defeated(kind: StringName)
signal mark_gained(kind: StringName)
signal find_made(id: StringName)
signal fragment_found(id: StringName)

var world: Node3D
var gen: TerrainGen
var player: Player
var sites: Array = [] ## all three planned; entrances only for RealmData.ENABLED
var progress := RealmProgress.new()
var current: Dictionary = {}
var kind := &""
var sky: SkyRealm
var city: CityRealm
var deep: DeepRealm
var breath := Breath.new() ## 深海領域: the breath gauge (full again on every way in)
var _deep_hurt_t := 0.0
var _last_dome := &""
var name_menu: NameMenu
var spawner: RealmSpawner
var boss: Boss
var hud: RealmHud
var _entrances := {}
var _return_pos := Vector3.ZERO
var _content: Node3D
var _check_t := 0.0
var _rest_t := {} ## shrine id -> time left before another rest
var _chests := {} ## island id -> chest node
var _boss_ring: Dictionary
var _last_zone := &""
var _fall_cool := 0.0
## Seconds no monster hit lands after a warp, a shrine journey or the start, and after a fall back.
const ARRIVE_GRACE := 2.5
const FALL_GRACE := 1.5
var _was_lift := false
var _suspended := false ## inside 風鳴りの空殿: the realm waits, hidden
var _last_area := &"" ## the part of 天原 last stood on
var _gate: Node3D ## 風鳴りの空殿's gate in the old city
var _no_monsters := OS.get_cmdline_user_args().has("--no-monsters")

## p_sites: 前もって RealmSites.plan した結果（null ならここで計算する）
func setup(p_world: Node3D, p_gen: TerrainGen, p_player: Player, walk: Walkability, avoid: Array, dungeon_sites: Array, p_sites = null, pacer: Pacer = null) -> void:
	world = p_world
	gen = p_gen
	player = p_player
	sites = p_sites if p_sites is Array else RealmSites.plan(gen, walk, avoid, dungeon_sites)
	if OS.is_debug_build():
		print("[realms] ", ", ".join(sites.map(func(s): return "%s(%d,%.1f,%d)" % [s["id"], s["pos"].x, s["pos"].y, s["pos"].z])))
	for s in sites:
		if not s["kind"] in RealmData.ENABLED:
			continue
		var e := DungeonEntrance.new()
		e.name = "RealmGate_" + String(s["kind"])
		add_child(e)
		e.build(s, gen, _try_enter.bind(s))
		_entrances[s["kind"]] = e
		if pacer and pacer.due():
			await pacer.wait()
	hud = RealmHud.new()
	hud.name = "RealmHud"
	add_child(hud)

func in_realm() -> bool:
	return not current.is_empty()

func state(k: StringName) -> Dictionary:
	return progress.state(k)

## The planned site of realm `k` ({} when none).
func site(k: StringName) -> Dictionary:
	for s in sites:
		if s["kind"] == k:
			return s
	return {}

func enabled_sites() -> Array:
	return sites.filter(func(s): return s["kind"] in RealmData.ENABLED)

func left_count() -> int:
	var n := 0
	for k in RealmData.ENABLED:
		if int(state(k)["boss_kills"]) <= 0:
			n += 1
	return n

## Map markers for entrances found: [pos, name, color].
func map_places() -> Array:
	var out := []
	for s in enabled_sites():
		if state(s["kind"])["found"]:
			out.append([s["pos"], "%s（%s）" % [s["gate"], s["name"]], RealmData.MAP_COLORS[s["kind"]]])
	return out

## Overworld position to stand at after leaving (also what is saved while inside).
func outside_pos() -> Vector3:
	return _return_pos

func to_data() -> Dictionary:
	return progress.to_data()

func from_data(d) -> void:
	progress.from_data(d)

func _process(delta: float) -> void:
	if in_realm():
		_tick_inside(delta)
		return
	_check_t += delta
	if _check_t < 0.5 or player == null or player.combat == null:
		return
	_check_t = 0.0
	var r := player.combat.studies.dungeon_found_radius()
	for s in enabled_sites():
		if not state(s["kind"])["found"] and Vector2(player.global_position.x - s["pos"].x, player.global_position.z - s["pos"].z).length() < r:
			mark_found(s["id"])

## The entrance was found (walking near it, the far-seeing tube, the elder): on the map, 探索 +10.
func mark_found(id: StringName, quiet := false) -> void:
	var k := RealmData.kind_of(id)
	if k == &"" or state(k)["found"]:
		return
	state(k)["found"] = true
	player.combat.studies.on_dungeon_found()
	if not quiet:
		_toast("%sの向こうで、風が呼んでいる（地図に記した）" % RealmData.GATE_NAMES[k] if k == &"sky" else "%s を見つけた（地図に記した）" % RealmData.GATE_NAMES[k])

func _try_enter(s: Dictionary) -> void:
	var ok := RealmRules.can_enter(s["kind"], player.combat.powers, player.combat.studies)
	if not ok["ok"]:
		_toast(ok["reason"])
		return
	enter(s)

func enter(s: Dictionary) -> void:
	if in_realm() or s.is_empty():
		return
	var e: DungeonEntrance = _entrances.get(s["kind"])
	_return_pos = e.return_point() if e else player.global_position
	world.combat_hud.show_fade(s["name"], RealmData.GATE_NAMES[s["kind"]] + "をくぐる", func(): _go_in(s), 0.9)

func _go_in(s: Dictionary) -> void:
	current = s
	kind = s["kind"]
	var st := state(kind)
	st["found"] = true
	var first: bool = not st["entered"]
	st["entered"] = true
	player.combat.studies.on_realm_entered(kind)
	player.in_dungeon = true
	player.realm = kind
	world.monsters.process_mode = Node.PROCESS_MODE_DISABLED
	world.monsters.visible = false
	world.env.set_realm(kind)
	_build_inside()
	_place_at_start()
	hud.show_realm(self)
	if first:
		var b: Array = RealmData.ENTER_BANNER[kind]
		world.combat_hud.banner(b[0], b[1], RealmData.MAP_COLORS[kind], 6.0)
		History.add_milestone("realm_enter", String(kind))
	entered.emit(s)
	world.save_game()

func _build_inside() -> void:
	_content = Node3D.new()
	_content.name = "RealmContent"
	add_child(_content)
	_chests.clear()
	match kind:
		&"sky":
			_build_sky()
		&"city":
			_build_city()
		&"deep":
			_build_deep()

func _origin() -> Vector3:
	return RealmData.origin(kind)

# --- 忘却都市 --------------------------------------------------------------------------------------

func _build_city() -> void:
	city = CityRealm.new()
	city.name = "CityRealm"
	_content.add_child(city)
	city.build(_origin(), self)
	spawner = RealmSpawner.new()
	spawner.name = "RealmMonsters"
	_content.add_child(spawner)
	spawner.setup(player, [] if _no_monsters else city.spawn_groups())
	spawner.group_cleared.connect(_on_group_cleared)
	boss = Boss.create(&"realm_city", _origin() + CityLayout.BOSS_AT + Vector3(0, 0.3, 0), player)
	_content.add_child(boss)
	var to_entry: Vector3 = CityLayout.HALL_ENTRY - CityLayout.BOSS_AT
	boss.rotation.y = atan2(-to_entry.x, -to_entry.z)
	boss.awakened.connect(func(b: Boss):
		world.combat_hud.show_boss(b)
		world.combat_hud.banner(b.display_name(), "柱の間の守りが、名を呼ぶ者を拒んでいる", RealmData.MAP_COLORS[&"city"], 1.6))
	boss.enraged.connect(func(b): _toast("%sが怒り狂った！" % b.display_name()))
	boss.killed.connect(_on_boss_killed)
	city.show_naming_if_due()

## A chest at `local` in `parent` (both in realm space). Returns it; hidden ones are shown later.
func add_chest(id: StringName, parent: Node3D, local: Vector3, big: bool) -> Node3D:
	var opened: bool = id in state(kind)["chests"]
	var chest := DungeonProps.chest(big, opened)
	for l in chest.find_children("*", "OmniLight3D", true, false):
		(l as OmniLight3D).distance_fade_enabled = true
		(l as OmniLight3D).distance_fade_begin = 40.0
		(l as OmniLight3D).distance_fade_length = 10.0
	chest.position = local - Vector3(0, 0.05, 0)
	chest.rotation.y = float(hash(id) % 100) * 0.06 - 3.0
	parent.add_child(chest)
	_chests[id] = chest
	if not opened:
		chest.add_child(Interactable.make("宝箱を開ける", 2.4, func(): _open_chest(chest, id, big)))
	return chest

## Moves the hero to `local` (realm space), facing `yaw`.
func place(local: Vector3, yaw: float) -> void:
	player.place_at(_origin() + local)
	player.combat.arrive_grace(ARRIVE_GRACE)
	player.face(yaw)
	var rig := world.get_node("CameraRig")
	rig.global_position = player.global_position
	rig.yaw = yaw
	if city:
		city.update(player.global_position, 0.0)
	if deep:
		deep.update(player.global_position, 0.0)
	if spawner:
		spawner.update(player.global_position)

## 6-9: the naming menu (one name, never changed; 「あとで」 leaves it open).
func open_name_menu() -> void:
	if progress.named != "":
		return
	if name_menu == null:
		name_menu = NameMenu.new()
		name_menu.name = "NameMenu"
		world.add_child(name_menu)
		name_menu.chosen.connect(_on_named)
	name_menu.open()

func _on_named(id: String) -> void:
	if id != "" and progress.named == "" and StringName(id) in RealmProgress.NAMES:
		progress.named = id
		var nm := NameMenu.city_name(id)
		world.combat_hud.banner("この都の名は「%s」" % nm, "柱がふたたび回りはじめた。忘れられた都に、名が戻った", RealmData.MAP_COLORS[&"city"], 6.0)
		History.add_milestone("realm_name", id)
		world.save_game()
	if city:
		city.on_named(id if progress.named == id else "")

# --- 深海領域 ----------------------------------------------------------------------------------------

func _build_deep() -> void:
	deep = DeepRealm.new()
	deep.name = "DeepRealm"
	_content.add_child(deep)
	deep.build(_origin(), self)
	breath = Breath.new()
	breath.set_armor(player.combat.inv.armor)
	breath.fill()
	var st := state(&"deep")
	for c in DeepLayout.CHESTS:
		var at := DeepLayout.chest_at(c)
		add_chest(c["id"], deep._section_of(at.x), at, c.get("big", false))
	if _chests.has(&"boss") and not &"boss" in st["chests"]: # the deepest chest shows when the guardian falls
		_chests[&"boss"].visible = false
	for fid in DeepLayout.find_ids():
		var n := DeepParts.find(fid)
		var at2 := DeepLayout.find_at(fid)
		n.position = at2
		n.rotation.y = float(hash(fid) % 628) / 100.0
		deep._section_of(at2.x).add_child(n)
		if fid in st["finds"]:
			continue
		var inter := Interactable.make("調べる", 3.4, func(): _examine(fid))
		inter.position = Vector3(0, 1.2, 0)
		n.add_child(inter)
	spawner = RealmSpawner.new()
	spawner.name = "RealmMonsters"
	spawner.max_alive = DeepLayout.MAX_SWIMMERS + 2
	var top := _origin().y + DeepLayout.SURFACE
	var domes := deep.keep_out()
	spawner.prepare = func(m: Monster):
		m.water_top = top
		m.keep_out = domes
	_content.add_child(spawner)
	spawner.setup(player, [] if _no_monsters else deep.spawn_groups())
	boss = Boss.create(&"realm_deep", _origin() + DeepLayout.BOSS_AT + Vector3(0, 0.3, 0), player)
	_content.add_child(boss)
	var to_door: Vector3 = DeepLayout.DOOR - DeepLayout.BOSS_AT
	boss.rotation.y = atan2(-to_door.x, -to_door.z)
	boss.awakened.connect(func(b: Boss):
		world.combat_hud.show_boss(b)
		world.combat_hud.banner(b.display_name(), "記憶の間の底で、渦を巻く殻が目を覚ました", RealmData.MAP_COLORS[&"deep"], 1.6))
	boss.enraged.connect(func(b): _toast("%sが怒り狂った！" % b.display_name()))
	boss.killed.connect(_on_boss_killed)
	_last_dome = &""

## [E] at the water valve: 考古学 Lv9 reads it; more bubble pillars rise along the way.
func _deep_valve() -> void:
	if not player.combat.studies.unlocked(&"ancient_devices"):
		_toast("読めない古い文字（考古学 Lv9）")
		return
	if progress.add_to(&"deep", "devices", &"valve"):
		if deep:
			deep.valve_turned()
		player.combat.studies.add_xp(&"archaeo", 30.0)
		player.play_oneshot("Interact", 0.8)
		world.combat_hud.banner("水の弁が開いた", "道に沿って、泡の柱が増えた", RealmData.MAP_COLORS[&"deep"], 5.0)
		world.save_game()

## Every frame in the deep: water or air, the breath, the currents, the parts' names, hints.
func _deep_tick(p: Vector3, delta: float) -> void:
	var lp := p - _origin()
	var dome := DeepLayout.dome_at(lp)
	var top := _origin().y + DeepLayout.SURFACE
	player.sea_surface = INF if dome != &"" else top
	player.sea_neutral = dome == &""
	deep.update(p, delta)
	var zone := DeepLayout.zone_at(lp)
	var pillar := DeepLayout.in_pillar(lp, deep.pillars)
	breath.set_armor(player.combat.inv.armor)
	var st := player.combat.stats
	var was_out := breath.out
	var dmg := breath.tick(delta, zone, pillar, dome != &"", st.hp, st.max_hp())
	if dmg > 0 and not st.is_dead():
		st.hp -= dmg
		st.changed.emit()
	if breath.out and not was_out:
		_toast("息が苦しい……泡の柱へ")
	player.swim_mult = breath.speed_mult()
	player.sea_push = DeepLayout.current_push(lp) if player.swimming else Vector3.ZERO
	hud.set_depth(-lp.y)
	hud.set_breath(breath.ratio(), USE_DRAINS.has(zone) and dome == &"" and not pillar)
	if dome != _last_dome:
		_last_dome = dome
		if dome == &"hall":
			hud.announce(DeepLayout.zone_name(&"H"))
	var named := zone if dome != &"hall" else &"H"
	if named != _last_zone:
		_last_zone = named
		hud.announce(DeepLayout.zone_name(named))
	# hints (once each)
	if zone == &"B" and progress.first(&"deep_breath"):
		_toast("青の回廊では息が減っていく。泡の柱に入ると息が戻る")
	if pillar and progress.first(&"deep_pillar"):
		_toast("泡の柱：中にいるあいだ、息が戻る")
	if player.sea_push != Vector3.ZERO and progress.first(&"deep_current"):
		_toast("潮の流れ：流れに乗ると速く進める。逆らうと押し戻される")
	if zone == &"C" and progress.first(&"deep_dark"):
		_toast("闇の底：灯の珊瑚の光をたどろう。息は早く減る")
	if lp.distance_to(DeepLayout.DOOR) < 16.0 and not deep.door_open and progress.first(&"deep_door"):
		_toast("鍵穴のない丸い扉。押してみよう")
	if lp.distance_to(DeepLayout.TOWER) < 18.0 and progress.first(&"deep_dungeon"):
		_toast("沈んだ塔の根元に門がある：%s" % DungeonSites.DEEP_NAME)
	# the kill plane (never below the floor of the valley)
	if lp.y < -110.0 and _fall_cool <= 0.0:
		_fall_cool = 0.5
		place(_deep_start_at(state(&"deep")["start"]), 0.0)

const USE_DRAINS := {&"B": true, &"C": true}

## Where the hero stands at shrine `id`: inside its dome, a step toward the way on.
func _deep_start_at(id: StringName) -> Vector3:
	var s := DeepLayout.shrine(id)
	if s.is_empty():
		s = DeepLayout.shrine(&"dome_a")
	var dir := deep._way_on(s["id"]) if deep else Vector3.RIGHT
	return (s["at"] as Vector3) + dir * 3.0 + Vector3(0, 0.4, 0)

## The point `h` m over the sea floor under `lp` (realm space).
static func _deep_above(lp: Vector3, h: float) -> Vector3:
	return Vector3(lp.x, DeepLayout.floor_y(lp.x, lp.z) + h, lp.z)

## Dev: 深海領域 — A / B / C (a part's way in), dome_b, valve, door, boss (inside 記憶の間), gate.
func _deep_warp(id: StringName) -> void:
	var spots := {
		&"A": [_deep_above(Vector3(40, 0, 5), 5.0), -PI * 0.5], &"B": [_deep_above(Vector3(125, 0, 15), 5.0), -PI * 0.75],
		&"C": [_deep_above(Vector3(212, 0, 136), 6.0), -PI * 0.8], &"dome_a": [_deep_start_at(&"dome_a"), -PI * 0.5],
		&"dome_b": [_deep_start_at(&"dome_b"), -PI * 0.8],
		&"valve": [_deep_above(DeepLayout.VALVE + Vector3(-3, 0, -2), 2.0), -PI * 0.75],
		&"door": [_deep_above(DeepLayout.DOOR + Vector3(-6, 0, -5), 1.5), -PI * 0.8],
		&"boss": [DeepLayout.HALL + Vector3(-18, 0.6, -12), -PI * 0.8],
		&"gate": [deep.tower_gate + Vector3(0, 1.0, 0), PI * 0.5] if deep else [Vector3.ZERO, 0.0],
		&"clock": [_deep_above(DeepLayout.find_at(&"deep_waterclock") + Vector3(-3, 0, -2), 1.5), -PI * 0.75],
	}
	if spots.has(id):
		var at: Vector3 = spots[id][0]
		var to := DeepLayout.HALL if id == &"boss" else (DeepLayout.DOOR if id == &"door" else Vector3.INF)
		if id == &"gate": # face the tower: with its back to it the camera ended up in the wall
			to = DeepLayout.TOWER
		var yaw: float = spots[id][1]
		if to != Vector3.INF:
			var d := to - at
			yaw = atan2(-d.x, -d.z)
		place(at, yaw)
		breath.fill()

# --- the floating land -----------------------------------------------------------------------------

func _build_sky() -> void:
	sky = SkyRealm.new()
	sky.name = "SkyRealm"
	_content.add_child(sky)
	sky.build(_origin())
	var st := state(&"sky")
	var groups := []
	for i in SkyLayout.ISLANDS + SkyLayout.PADS:
		var id: StringName = i["id"]
		var root: Node3D = sky.islands[id]
		if i.get("shrine", false):
			_sky_shrine(id, root)
		if i.get("chest", false):
			_chest(id, root, id == &"boss")
		if i.has("find"):
			_sky_find(i, root)
		if i.get("device", false):
			_sky_device(root)
		if i.get("boss", false):
			_sky_boss(root)
		var spots := []
		for sp in SkyLayout.monster_spots(i):
			spots.append({"sp": sp["sp"], "guard": sp["guard"], "at": _origin() + sp["at"], "fence": sp["fence"]})
		groups.append([id, _origin() + i["at"], spots, SkyLayout.tier(id)])
	_build_land(groups)
	spawner = RealmSpawner.new()
	spawner.name = "RealmMonsters"
	_content.add_child(spawner)
	spawner.setup(player, [] if _no_monsters else groups) # --no-monsters: none in the realm either
	spawner.group_cleared.connect(_on_group_cleared)
	if not st["chests"].has(&"s7") and _chests.has(&"s7"): # the guardian's chest shows when it falls
		_chests[&"s7"].visible = false

func _sky_shrine(id: StringName, root: Node3D) -> void:
	var sh := SkyParts.shrine()
	sh["root"].position = Vector3(0, SkyRealm.DOME, 0)
	root.add_child(sh["root"])
	sky.add_spin(sh["vane"], 1.3)
	var rest := Interactable.make("休む（風の祠）", 3.2, func(): _rest(id))
	rest.position = Vector3(0, 1.0, 0)
	sh["root"].add_child(rest)
	var gate := SkyParts.exit_gate()
	var dir := _start_dir(id)
	gate.position = Vector3(-dir.x, 0, -dir.z) * 6.5 + Vector3(0, SkyRealm.DOME * 0.5, 0)
	if SkyLayout.island(id).get("pad", false): # on the rim of 天原: beside the shrine, not over the edge
		gate.position = _pad_local(id, Vector3(dir.z, 0, -dir.x) * 6.0)
	gate.rotation.y = atan2(dir.x, dir.z)
	root.add_child(gate)
	var out := Interactable.make("外へ出る", 2.6, func(): leave())
	out.position = Vector3(0, 1.0, 0.6)
	gate.add_child(out)
	if &"s9" in state(&"sky")["devices"]:
		var hop := Interactable.make("ほかの祠へ", 2.4, func(): _next_shrine(id))
		hop.position = Vector3(dir.z, 0, -dir.x) * 4.5 + Vector3(0, 1.0, 0)
		if SkyLayout.island(id).get("pad", false):
			hop.position = _pad_local(id, Vector3(-dir.z, 0, dir.x) * 4.5) + Vector3(0, 1.0, 0)
		root.add_child(hop)
		var mark := SkyParts.cyl(root, 0.5, 0.6, 0.25, SkyParts.mat("glow"), hop.position - Vector3(0, 0.85, 0), 10)
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## The way on from a shrine (toward the next island), flat.
func _start_dir(id: StringName) -> Vector3:
	if SkyLayout.island(id).get("pad", false): # into the land
		var c: Vector3 = SkyLand.CENTRE - SkyLayout.island(id)["at"]
		return Vector3(c.x, 0, c.z).normalized()
	var next: StringName = {&"a1": &"a2", &"b1": &"b2", &"c1": &"c2"}.get(id, &"a2")
	var d: Vector3 = SkyLayout.island(next)["at"] - SkyLayout.island(id)["at"]
	d.y = 0.0
	return d.normalized()

func _place_at_start() -> void:
	match kind:
		&"sky":
			var start: StringName = state(&"sky")["start"]
			var d := _start_dir(start)
			var at := sky.top(start) + d * 8.5 + Vector3(0, 0.4, 0) # camera clear of the shrine
			if SkyLayout.island(start).get("pad", false):
				at = _on_land(at) + Vector3(0, 0.5, 0)
			player.place_at(at)
			player.combat.arrive_grace(ARRIVE_GRACE)
			player.face(atan2(-d.x, -d.z))
			var rig := world.get_node("CameraRig")
			rig.global_position = player.global_position
			rig.yaw = atan2(-d.x, -d.z)
			sky.update(player.global_position, 0.0)
			if spawner:
				spawner.update(player.global_position)
		&"city":
			place(CityLayout.START, 0.0)
		&"deep":
			var sid: StringName = state(&"deep")["start"]
			var d2 := deep._way_on(sid)
			place(_deep_start_at(sid), atan2(-d2.x, -d2.z))
			breath.fill()

func _rest(id: StringName) -> void:
	var st := state(kind)
	if float(_rest_t.get(id, 0.0)) > 0.0:
		_toast("%sがまだ戻らない（あと %d 秒）" % [{&"sky": "祠の風", &"deep": "祠の泡"}.get(kind, "篝火の火"), ceili(_rest_t[id])])
	else:
		_rest_t[id] = RealmData.SHRINE_COOL
		player.combat.stats.heal(player.combat.stats.max_hp())
		player.play_oneshot("Interact", 0.8)
		Burst.spawn(world, player.global_position + Vector3.UP, Color(0.75, 0.92, 1.0), 26)
		var msg := {&"sky": "風の祠：休んだ（HP 全回復）。次はここから始まる", &"deep": "泡の祠：息が整った（HP 全回復）。次はここから始まる"}
		_toast(msg.get(kind, "篝火：休んだ（HP 全回復）"))
	if kind == &"deep":
		breath.fill()
	st["start"] = id
	if kind == &"sky" or kind == &"deep":
		progress.add_to(kind, "shrines", id)
	world.save_game()

func _next_shrine(from: StringName) -> void:
	var list: Array = SkyLayout.shrines().filter(func(s): return s in state(&"sky")["shrines"] or s == &"a1")
	if list.size() < 2:
		_toast("ほかに休んだ祠がない")
		return
	var to: StringName = list[(list.find(from) + 1) % list.size()]
	world.combat_hud.show_fade("", "", func():
		state(&"sky")["start"] = to
		_place_at_start()
		_toast("風に運ばれた：%s" % SkyLayout.zone_name(to)), 0.6)

func _sky_find(i: Dictionary, root: Node3D) -> void:
	var fid: StringName = i["find"]
	var f := SkyParts.find(fid)
	var n: Node3D = f["root"]
	var ang := float(hash(fid) % 628) / 100.0
	var frac := 0.92 if fid in [&"sky_inverse_falls", &"sky_stepstones"] else 0.3
	n.position = sky.spot(i["id"], frac, ang) - sky.islands[i["id"]].global_position
	n.rotation.y = -ang + PI * 0.5
	root.add_child(n)
	for s in f["spin"]:
		sky.add_spin(s[0], s[1])
	for b in f["bob"]:
		sky.add_bob(b)
	for r in f["rise"]:
		sky.add_rise(r[0], r[1])
	if fid in state(&"sky")["finds"]:
		return
	var inter := Interactable.make("調べる", 3.0, func(): _examine(fid))
	inter.position = Vector3(0, 1.0, 0)
	n.add_child(inter)

func _examine(fid: StringName) -> void:
	if not progress.add_to(kind, "finds", fid):
		return
	var f := RealmFinds.find(fid)
	var def := DiscoveryDef.new()
	def.id = fid
	def.display_name = f["name"]
	def.category = f["category"]
	def.description = f["desc"]
	world.get_node("Discoveries").popup.show_discovery(def, state(kind)["finds"].size(), RealmFinds.of_kind(kind).size())
	var c := player.combat
	var r := c.studies.on_discovery(fid, f["category"], false)
	if r["coins"] > 0:
		c.inv.coins += r["coins"]
		c.inv.changed.emit()
		_toast("遺物の目利き：古い晶貨を %d 見つけた" % r["coins"])
	_drop_interact("調べる", fid)
	var frag := Studies.fragment_for_realm(fid)
	if frag != &"":
		fragment_found.emit(frag)
	find_made.emit(fid)
	world.save_game()

func _drop_interact(action: String, _id: StringName) -> void:
	var best: Node = null
	var best_d := INF
	for n in get_tree().get_nodes_in_group("interactable"):
		if n is Interactable and n.action == action and is_ancestor_of(n):
			var d: float = (n as Node3D).global_position.distance_to(player.global_position)
			if d < best_d:
				best_d = d
				best = n
	if best:
		best.queue_free()

func _sky_device(root: Node3D) -> void:
	var on: bool = &"s9" in state(&"sky")["devices"]
	var d := SkyParts.device(on)
	var n: Node3D = d["root"]
	n.position = sky.spot(&"s9", 0.45, PI * 1.25) - root.global_position
	root.add_child(n)
	if on:
		return
	var inter := Interactable.make("動かす（古い風の柱）", 2.6, func():
		if not player.combat.studies.unlocked(&"ancient_devices"):
			_toast("読めない古い文字（考古学 Lv9）")
			return
		if progress.add_to(&"sky", "devices", &"s9"):
			d["beam"].visible = true
			player.combat.studies.add_xp(&"archaeo", 30.0)
			world.combat_hud.banner("風の柱が動き出した", "祠で［E］「ほかの祠へ」：休んだ祠のあいだを風に運ばれる", Color(0.7, 0.92, 1.0), 5.0)
			_drop_interact("動かす（古い風の柱）", &"s9")
			world.save_game())
	inter.position = Vector3(0, 1.2, 0)
	n.add_child(inter)

func _sky_boss(root: Node3D) -> void:
	_boss_ring = SkyParts.boss_ring(progress.has_mark(&"sky"))
	_boss_ring["root"].position = Vector3(0, SkyRealm.DOME * 0.2, 0)
	root.add_child(_boss_ring["root"])
	boss = Boss.create(&"realm_sky", sky.top(&"boss") + Vector3(0, 0.3, 0), player)
	_content.add_child(boss)
	boss.rotation.y = PI
	boss.awakened.connect(func(b: Boss):
		world.combat_hud.show_boss(b)
		world.combat_hud.banner(b.display_name(), "雲居の頂の主が目を覚ました", Color(0.8, 0.94, 1.0), 1.6))
	boss.enraged.connect(func(b): _toast("%sが怒り狂った！" % b.display_name()))
	boss.killed.connect(_on_boss_killed)
	if _chests.has(&"boss") and not &"boss" in state(&"sky")["chests"]:
		_chests[&"boss"].visible = false

## First win: the blade, the mark 「空の灯」 and the lantern. Every win: xp and coins (the boss gives).
func _on_boss_killed(b: Node) -> void:
	var st := state(kind)
	st["boss_kills"] = int(st["boss_kills"]) + 1
	st["cleared"] = true
	if _chests.has(&"boss"):
		_chests[&"boss"].visible = true
	var c: PlayerCombat = player.combat
	var d: Dictionary = (b as Boss).data
	if kind == &"city":
		_city_boss_killed(c, d)
	elif progress.add_mark(kind):
		c.studies.on_boss_first(current["id"])
		c.inv.add(d["gear"])
		if not _boss_ring.is_empty():
			SkyParts.light_lamp(_boss_ring)
		var gear_name := ItemDB.get_item(d["gear"]).name
		if kind == &"deep":
			world.combat_hud.banner("水底の記憶を持ち帰った", "深淵の渦殻が抱えていた殻が、静かに開いた\n%s を手に入れた" % gear_name, RealmData.MAP_COLORS[&"deep"], 6.0)
		else:
			world.combat_hud.banner("空の灯をともした", "雲居の大鶴が守っていた灯が、ふたたび空に灯った\n%s を手に入れた" % gear_name, Color(0.8, 0.94, 1.0), 6.0)
		History.add_milestone("realm_boss", String(kind))
		mark_gained.emit(kind)
		_marks_banner()
	else:
		_toast("%sを再び倒した" % b.display_name())
	boss_defeated.emit(kind)
	world.save_game()

## 都の守衛: the first fall gives the blade and the robe, the mark 「都の名」 and the chronicle; the
## pillar slows to a stop until the city is named.
func _city_boss_killed(c: PlayerCombat, d: Dictionary) -> void:
	if city:
		city.on_boss_killed()
	if progress.add_mark(kind):
		c.studies.on_boss_first(current["id"])
		c.inv.add(d["gear"])
		if d.get("gear2", &"") != &"":
			c.inv.add(d["gear2"])
		world.combat_hud.banner("都の柱が、止まった", "名なしの守衛が倒れた\n%s と %s を手に入れた" % [ItemDB.get_item(d["gear"]).name, ItemDB.get_item(d["gear2"]).name], RealmData.MAP_COLORS[&"city"], 6.0)
		History.add_milestone("realm_boss", String(kind))
		mark_gained.emit(kind)
		_marks_banner()
	else:
		_toast("名なしの守衛を再び倒した")

## All three marks held (the first time): the banner, 7 s after the guardian's own.
func _marks_banner() -> void:
	if progress.marks.size() == RealmProgress.MARKS.size() and progress.first(&"marks_banner"):
		get_tree().create_timer(7.0).timeout.connect(func():
			world.combat_hud.banner("三つの印がそろった", "風見の柱のまわりに、三つの灯が回りはじめた\n長老に話してみよう", Color(1.0, 0.9, 0.6), 5.5)
			History.add_milestone("realm_marks", ""))

func _on_group_cleared(island: StringName) -> void:
	if city:
		city.on_group_cleared(island)
		return
	var camp_chest := SkyLand.CHESTS.filter(func(c): return c.get("camp", &"") == island)
	if not camp_chest.is_empty() and _chests.has(camp_chest[0]["id"]) and not _chests[camp_chest[0]["id"]].visible:
		_chests[camp_chest[0]["id"]].visible = true
		_toast("キャンプの主を倒した！ 宝箱が現れた")
	if island == &"s7" and _chests.has(&"s7") and not _chests[&"s7"].visible:
		_chests[&"s7"].visible = true
		_toast("主を倒した！ 宝箱が現れた")

# --- chests ------------------------------------------------------------------------------------------

func _chest(id: StringName, root: Node3D, big: bool) -> void:
	var opened: bool = id in state(kind)["chests"]
	var chest := DungeonProps.chest(big, opened)
	for l in chest.find_children("*", "OmniLight3D", true, false):
		(l as OmniLight3D).distance_fade_enabled = true
		(l as OmniLight3D).distance_fade_begin = 40.0
		(l as OmniLight3D).distance_fade_length = 10.0
	# the deepest chest stands before the altar, behind where the guardian sleeps
	var at := sky.spot(id, 0.62, PI * 0.5) if big else sky.spot(id, 0.45, float(hash(id) % 628) / 100.0 + PI)
	chest.position = at - root.global_position - Vector3(0, 0.05, 0)
	chest.rotation.y = randf() * 0.6 - 0.3
	root.add_child(chest)
	_chests[id] = chest
	if not opened:
		chest.add_child(Interactable.make("宝箱を開ける", 2.4, func(): _open_chest(chest, id, big)))

func _open_chest(chest: Node3D, id: StringName, big: bool) -> void:
	if not chest.visible or not progress.add_to(kind, "chests", id):
		return
	DungeonProps.open_chest(chest)
	for n in chest.get_children():
		if n is Interactable:
			n.queue_free()
	var c: PlayerCombat = player.combat
	var tier := SkyLayout.tier(id) if kind == &"sky" else 5
	if kind == &"city":
		tier = CityLayout.tier(CityLayout.area_at(CityLayout.chest(id).get("at", Vector3.ZERO)))
	elif kind == &"deep":
		tier = DeepLayout.tier(DeepLayout.zone_at(DeepLayout.chest_at(DeepLayout.chest(id))) if id != &"boss" else &"H")
	var owned := func(g): return c.inv.count(g) > 0 or c.inv.weapon == g or c.inv.armor == g
	var loot := RealmLoot.roll(kind, big, tier, hash(String(kind) + String(id)) + int(state(kind)["boss_kills"]), owned)
	if kind == &"city" and id in CityLayout.ARCHIVE_CHESTS:
		loot = RealmLoot.archive(id, owned)
	loot["coins"] = roundi(loot["coins"] * c.studies.chest_coin_mult())
	c.studies.on_chest(big)
	c.inv.coins += loot["coins"]
	for it in loot["items"]:
		c.inv.add(it)
	c.inv.changed.emit()
	var names: Array[String] = []
	for it in loot["items"]:
		names.append(ItemDB.get_item(it).name)
	_toast("宝箱：%d 晶貨%s" % [loot["coins"], ("　" + "、".join(names)) if not names.is_empty() else ""])
	Burst.spawn(world, chest.global_position + Vector3.UP, Color(1.0, 0.85, 0.4), 30)
	if kind == &"city" and id == &"a3":
		fragment_found.emit(Studies.fragment_for_realm(&"city_archive"))
	elif big:
		var frag := Studies.fragment_for_realm(current["id"])
		if frag != &"":
			fragment_found.emit(frag)
	world.save_game()

# --- every frame inside ----------------------------------------------------------------------------

func _tick_inside(delta: float) -> void:
	if _suspended:
		return
	for id in _rest_t:
		_rest_t[id] = maxf(float(_rest_t[id]) - delta, 0.0)
	var p := player.global_position
	if sky:
		sky.update(p, delta)
		var lift := sky.lift_at(p)
		player.wind_lift = lift
		if lift > 0.0 and not _was_lift and progress.first(&"wind_hint"):
			_toast("上昇気流：入ると高く昇れる。上で［Space］を押し続けて滑空")
		_was_lift = lift > 0.0
		if not player.is_on_floor():
			var k := sky.ring_at(p + Vector3.UP * 0.9)
			if k >= 0 and player.glide_boost_t < SkyLayout.RING_BOOST - 0.3:
				player.glide_boost_t = SkyLayout.RING_BOOST
				Burst.spawn(world, sky.rings[k]["at"], Color(0.7, 0.95, 1.0), 24)
		var sp := Powers.has_power(player, &"cloud_step")
		if sp != sky.step_power:
			sky.set_step_power(sp)
		_land_tick(p)
		var isl := sky.island_at(p)
		if isl != &"" and isl != _last_zone and player.is_on_floor():
			progress.add_to(kind, "isles", isl)
			var before := SkyLayout.zone_name(_last_zone) if _last_zone != &"" else ""
			_last_zone = isl
			if SkyLayout.zone_name(isl) != before:
				hud.announce(SkyLayout.zone_name(isl))
	_fall_cool -= delta
	if city:
		_city_tick(p, delta)
		return
	if deep:
		_deep_tick(p, delta)
		return
	if p.y < _origin().y - RealmData.FALL_DEPTH and _fall_cool <= 0.0 and not player.combat.stats.is_dead():
		fall_back()
	hud.set_height(p.y - (_origin().y - 35.0))

func _city_tick(p: Vector3, delta: float) -> void:
	city.update(p, delta)
	var lift := city.lift_at(p)
	player.wind_lift = lift
	if lift > 0.0 and not _was_lift and progress.first(&"wind_hint"):
		_toast("上昇気流：入ると高く昇れる。上で［Space］を押し続けて滑空")
	_was_lift = lift > 0.0
	var lp := p - _origin()
	if lp.y < CityLayout.FALL_Y and _fall_cool <= 0.0 and not player.combat.stats.is_dead():
		_city_fall()
	if player.is_on_floor():
		var area := CityLayout.area_at(lp)
		if area != &"" and area != _last_area:
			_last_area = area
			hud.announce(CityLayout.area(area)["name"])
	hud.set_city(city)
	if lp.distance_to(CityLayout.DUNGEON_GATE) < 14.0 and progress.first(&"city_dungeon"):
		_toast("干上がった水路の先に、%sへの門がある" % DungeonSites.CITY_NAME)
	var c1: Rect2 = CityLayout.CORRIDORS[0]["rect"]
	if Vector2(lp.x - c1.get_center().x, lp.z - c1.get_center().y).length() < 16.0 and progress.first(&"city_turret"):
		_toast("回廊の壁から矢が飛ぶ。床が光る間をはかって走り抜けよう")
	if CityLayout.BASIN.has_point(Vector2(lp.x, lp.z)) and progress.first(&"city_water"):
		_toast("水盤の底に弁が見える。水を抜く手立てがあるはずだ")

## Fell into 忘却の淵: back on solid ground nearby (the last safe spot, kept on a part), HP −8%.
func _city_fall() -> void:
	_fall_cool = 0.5
	var st := player.combat.stats
	st.hp = maxi(1, st.hp - maxi(1, roundi(st.max_hp() * RealmData.FALL_HP)))
	st.changed.emit()
	var back := player.safety.last_safe - _origin()
	if back.y < CityLayout.FALL_Y + 4.0 or back.length() > 400.0:
		back = CityLayout.START
	back = _city_pad(back)
	player.place_at(_origin() + back + Vector3.UP * 0.6)
	player.combat.arrive_grace(FALL_GRACE)
	player.wind_lift = 0.0
	world.get_node("CameraRig").global_position = player.global_position
	Burst.spawn(world, player.global_position + Vector3.UP * 0.5, Color(0.8, 0.78, 0.95), 30)
	_toast("忘却の淵に落ちた")

## The point `lp` pulled onto the nearest solid floor (a part's pad, 2 m in from its edge).
func _city_pad(lp: Vector3) -> Vector3:
	var best := CityLayout.START
	var bd := INF
	for pad in CityLayout.pads():
		var c: Vector3 = pad["at"]
		var h: Vector2 = pad["half"] - Vector2(2.0, 2.0)
		var q := Vector3(clampf(lp.x, c.x - h.x, c.x + h.x), c.y, clampf(lp.z, c.z - h.y, c.z + h.y))
		var d := q.distance_to(lp)
		if d < bd:
			bd = d
			best = q
	return best

## Fell off an island into the clouds: back on the last ground stood on, HP −8% (never below 1).
func fall_back() -> void:
	_fall_cool = 0.5
	var st := player.combat.stats
	var loss := maxi(1, roundi(st.max_hp() * RealmData.FALL_HP))
	st.hp = maxi(1, st.hp - loss)
	st.changed.emit()
	var back := player.safety.last_safe
	if back.y < _origin().y - 20.0 or back.distance_to(_origin()) > 2000.0:
		back = sky.top(state(kind)["start"]) if sky else _origin()
	elif sky:
		back = _safe_on_island(back)
	player.place_at(back + Vector3.UP * 0.6)
	player.combat.arrive_grace(FALL_GRACE)
	player.wind_lift = 0.0
	world.get_node("CameraRig").global_position = player.global_position
	Burst.spawn(world, player.global_position + Vector3.UP * 0.5, Color(0.95, 0.97, 1.0), 30)
	_toast("雲に落ちた")

## The last safe spot is often the very edge: pull it in onto the island it was on (or the
## nearest one), at most 65% of the way out, so the hero does not drop again at once.
func _safe_on_island(p: Vector3) -> Vector3:
	var best := &""
	var best_d := INF
	for i in SkyLayout.ISLANDS:
		var c: Vector3 = _origin() + i["at"]
		var d := Vector2(p.x - c.x, p.z - c.z).length() - float(i["r"]) + absf(p.y - c.y) * 0.5
		if d < best_d:
			best_d = d
			best = i["id"]
	var lp := p - _origin()
	if SkyLand.contains(lp.x, lp.z, -6.0) and absf(lp.y - SkyLand.height(lp.x, lp.z)) < 12.0:
		return _origin() + _inside_land(lp)
	var isl := SkyLayout.island(best)
	var v: Vector3 = p - (_origin() + isl["at"])
	var frac := clampf(Vector2(v.x, v.z).length() / float(isl["r"]), 0.0, 0.65)
	return sky.spot(best, frac, atan2(v.z, v.x))

## Back to the entrance (the exit gate, a return feather, falling in battle).
func leave(instant := false) -> void:
	if not in_realm():
		return
	var s := current
	var out := func():
		_teardown()
		player.place_at(_return_pos)
		world.get_node("CameraRig").global_position = player.global_position
		left.emit(s)
		world.save_game()
	if instant:
		out.call()
	else:
		world.combat_hud.show_fade("外へ", "", out, 0.6)

func _teardown() -> void:
	current = {}
	kind = &""
	boss = null
	_suspended = false
	_last_area = &""
	_gate = null
	sky = null
	city = null
	deep = null
	_last_dome = &""
	spawner = null
	_boss_ring = {}
	_chests.clear()
	_last_zone = &""
	world.combat_hud.hide_boss()
	if _content:
		_content.queue_free()
		_content = null
	player.in_dungeon = false
	player.realm = &""
	player.wind_lift = 0.0
	player.glide_boost_t = 0.0
	player.sea_surface = INF
	player.sea_neutral = false
	player.sea_push = Vector3.ZERO
	player.swim_mult = 1.0
	player.input_enabled = true
	world.env.set_realm(&"")
	world.monsters.process_mode = Node.PROCESS_MODE_INHERIT
	world.monsters.visible = true
	hud.hide_realm()

# --- dev -------------------------------------------------------------------------------------------

## Dev: stand on island `id` (sky: a5, b1, c1, boss ...).
func warp(id: StringName) -> void:
	if kind == &"city":
		_city_warp(id)
		return
	if kind == &"deep":
		_deep_warp(id)
		return
	if kind != &"sky":
		return
	var look := Vector3.INF
	var to := Vector3.INF
	match id:
		SkyLand.ID: # the middle of 天原, looking toward the old city
			to = _origin() + SkyLand.ground_l(Vector2(-6, -12)) + Vector3(0, 0.5, 0)
			look = _origin() + SkyLand.ground_l(SkyLand.AREAS[3]["at"])
		&"gate": # before 風鳴りの空殿's gate
			to = _gate.to_global(Vector3(0, 0.6, 9.0))
			look = _gate.global_position + Vector3(0, 3.0, 0)
		&"float": # under the floating stone
			var fc := SkyLand.chest(&"m_float")
			to = _origin() + SkyLand.ground_l(fc["at"] + Vector2(6, 6)) + Vector3(0, 0.5, 0)
			look = _origin() + SkyLand.chest_at(fc)
		_:
			if SkyLayout.island(id).is_empty():
				var a := SkyLand.AREAS.filter(func(x): return x["id"] == id)
				if a.is_empty():
					return
				to = _origin() + SkyLand.ground_l(a[0]["at"] + Vector2(0, -14)) + Vector3(0, 0.5, 0)
				look = _origin() + SkyLand.ground_l(a[0]["at"])
	if to == Vector3.INF:
		to = sky.top(id) + Vector3(0, 0.5, 0)
		var ia := SkyLayout.island(id)
		if ia.get("pad", false):
			to = _on_land(to) + Vector3(0, 0.5, 0)
			look = _origin() + SkyLand.CENTRE
		elif id != &"boss": # islands with monsters: set down at the edge, clear of their ring
			var off: Vector3 = SkyLayout.arrive_at(ia) - ia["at"]
			if off.length() > 0.1:
				to = sky.spot(id, off.length() / float(ia["r"]), atan2(off.z, off.x)) + Vector3(0, 0.5, 0)
				look = sky.top(id)
	if look != Vector3.INF:
		var dl := look - to
		player.place_at(to)
		player.combat.arrive_grace(ARRIVE_GRACE)
		player.face(atan2(-dl.x, -dl.z))
		var rg := world.get_node("CameraRig")
		rg.global_position = player.global_position
		rg.yaw = atan2(-dl.x, -dl.z)
		sky.update(player.global_position, 0.0)
		spawner.update(player.global_position)
		return
	if id == &"boss":
		to = sky.spot(&"boss", 0.6, -PI * 0.5) + Vector3(0, 0.5, 0)
	player.place_at(to)
	player.combat.arrive_grace(ARRIVE_GRACE)
	var rig := world.get_node("CameraRig")
	rig.global_position = player.global_position
	if id == &"boss": # look across the hall at the ring and the guardian
		var d := sky.top(&"boss") - to
		player.face(atan2(-d.x, -d.z))
		rig.yaw = atan2(-d.x, -d.z)
	sky.update(player.global_position, 0.0)
	spawner.update(player.global_position)

## Dev: 忘却都市 — P (the plaza), R / W / S / K (a quarter's way in), a stele's id, boss (the hall),
## core, archive, gate (忘れ路の地下), basin, door (the four-socket door).
func _city_warp(id: StringName) -> void:
	var spots := {
		&"P": [CityLayout.START, 0.0], &"R": [Vector3(0, 2.5, -70), 0.0], &"W": [Vector3(70, 0.5, 2), -PI * 0.5],
		&"S": [Vector3(0, -0.5, 70), PI], &"K": [Vector3(-70, 0.5, 2), PI * 0.5],
		&"boss": [CityLayout.HALL_ENTRY + Vector3(0, 0.5, 0), 0.0], &"core": [CityLayout.CORE_CHEST + Vector3(0, 0.5, 3), 0.0],
		&"archive": [CityLayout.ARCHIVE_DOOR + Vector3(0, 0.5, 3), 0.0], &"gate": [CityLayout.DUNGEON_GATE + Vector3(0, 0.5, -7), PI],
		&"basin": [Vector3(0, -0.5, 80), PI], &"door": [CityLayout.DOOR4 + Vector3(0, 0.5, 5), 0.0],
	}
	if spots.has(id):
		place(spots[id][0], spots[id][1])
		return
	var st := CityLayout.stele(id)
	if not st.is_empty():
		place(st["at"] + Vector3(0, 0.5, 0), st["yaw"])

## Dev (--realm-done): every find, chest and shrine marked, the mark given.
func dev_done() -> void:
	for k in RealmData.ENABLED:
		var st := state(k)
		st["found"] = true
		st["entered"] = true
		if k == &"sky":
			for id in SkyLayout.finds():
				progress.add_to(k, "finds", id)
			for id in SkyLayout.shrines():
				progress.add_to(k, "shrines", id)
		if k == &"city":
			for id in CityLayout.stele_ids():
				progress.add_to(k, "steles", id)
			for id in CityLayout.SEALS:
				progress.add_to(k, "seals", id)
			for id in CityLayout.find_ids():
				progress.add_to(k, "finds", id)
		if k == &"deep":
			for id in DeepLayout.find_ids():
				progress.add_to(k, "finds", id)
			for id in DeepLayout.shrines():
				progress.add_to(k, "shrines", id)
		progress.add_mark(k)
		st["boss_kills"] = maxi(1, int(st["boss_kills"]))
		st["cleared"] = true

func _toast(t: String) -> void:
	world.combat_hud.toast(t)
# --- 天原, the great land ---------------------------------------------------------------------------

## What stands on 天原: its chests (one on the floating stone), finds, monster camps (added to
## `groups`) and the gate of 風鳴りの空殿.
func _build_land(groups: Array) -> void:
	var land := sky.land
	for c in SkyLand.CHESTS:
		_land_chest(c)
	for f in SkyLand.FINDS:
		_land_find(f)
	for c in SkyLand.CAMPS:
		var cv := SkyParts.camp(hash(c["id"]))
		cv.position = SkyLand.ground_l(c["at"])
		land.add_child(cv)
		var spots := []
		for s in SkyLand.camp_spots(c):
			spots.append({"sp": s["sp"], "guard": s["guard"], "at": _origin() + s["at"], "fence": s["fence"]})
		groups.append([c["id"], _origin() + SkyLand.ground_l(c["at"]), spots, SkyLayout.tier(SkyLand.ID)])
	var g := SkyParts.sky_gate()
	_gate = g["root"]
	_gate.name = "SkyDungeonGate"
	_gate.position = SkyLand.ground_l(SkyLand.GATE) - Vector3(0, 0.1, 0)
	_gate.rotation.y = SkyLand.GATE_YAW
	land.add_child(_gate)
	var out_local: Vector3 = g["out"]
	var inter := Interactable.make("入る：" + DungeonSites.SKY_NAME, 3.2, func():
		world.dungeons.enter_sky(_gate.to_global(out_local) + Vector3(0, 0.3, 0)))
	inter.position = g["door"]
	_gate.add_child(inter)

## A chest on 天原 (m_float stands on the floating stone; m_ruins shows once its camp falls).
func _land_chest(c: Dictionary) -> void:
	var id: StringName = c["id"]
	var opened: bool = id in state(kind)["chests"]
	var at := SkyLand.chest_at(c)
	if c.get("lift", 0.0) > 0.0:
		var stone := SkyParts.float_stone()
		stone.position = at
		sky.land.add_child(stone)
	var chest := DungeonProps.chest(false, opened)
	for l in chest.find_children("*", "OmniLight3D", true, false):
		(l as OmniLight3D).distance_fade_enabled = true
		(l as OmniLight3D).distance_fade_begin = 40.0
		(l as OmniLight3D).distance_fade_length = 10.0
	chest.position = at - Vector3(0, 0.05, 0)
	chest.rotation.y = float(hash(id) % 100) * 0.06
	sky.land.add_child(chest)
	_chests[id] = chest
	if not opened:
		chest.add_child(Interactable.make("宝箱を開ける", 2.4, func(): _open_chest(chest, id, false)))
	if c.has("camp") and not opened:
		chest.visible = false

func _land_find(f: Dictionary) -> void:
	var fid: StringName = f["id"]
	var d := SkyParts.find(fid)
	var n: Node3D = d["root"]
	n.position = SkyLand.ground_l(f["at"]) - Vector3(0, 0.05, 0)
	var l: Vector2 = f["at"]
	n.rotation.y = -atan2(l.y, l.x) + PI * 0.5
	sky.land.add_child(n)
	for s in d["spin"]:
		sky.add_spin(s[0], s[1])
	for b in d["bob"]:
		sky.add_bob(b)
	if fid in state(&"sky")["finds"]:
		return
	var inter := Interactable.make("調べる", 3.4, func(): _examine(fid))
	inter.position = Vector3(0, 1.0, 0)
	n.add_child(inter)

## Relative (to the realm) point on the ground of 天原 under `p` (world).
func _on_land(p: Vector3) -> Vector3:
	var lp := p - _origin()
	return _origin() + SkyLand.ground(lp.x, lp.z)

## A point on pad `id`'s ground, `off` from its centre, local to its anchor.
func _pad_local(id: StringName, off: Vector3) -> Vector3:
	var at: Vector3 = SkyLayout.island(id)["at"] + off
	return SkyLand.ground(at.x, at.z) - SkyLayout.island(id)["at"] + Vector3(0, 0.05, 0)

## A safe point on 天原 near relative `lp`: at most 85% of the way out to the rim.
func _inside_land(lp: Vector3) -> Vector3:
	var l := SkyLand.local(lp.x, lp.z)
	var r := SkyLand.radius(atan2(l.y, l.x))
	if l.length() > r * 0.85:
		l = l.normalized() * r * 0.85
	return SkyLand.ground_l(l)

## On 天原: the part's name when it changes, the chronicle the first time, the cloud hint.
func _land_tick(p: Vector3) -> void:
	var lp := p - _origin()
	var area := SkyLand.area_at(lp.x, lp.z) if player.is_on_floor() and sky.island_at(p) == SkyLand.ID else &""
	if area != &"" and area != _last_area:
		_last_area = area
		_last_zone = SkyLand.ID
		progress.add_to(kind, "isles", SkyLand.ID)
		hud.announce("%s・%s" % [SkyLand.NAME, SkyLand.area_name(area)])
		if progress.first(&"land_first"):
			History.add_milestone("realm_land", "sky")
			world.combat_hud.banner(SkyLand.NAME, "雲の上の大地。森と草原と丘、そして崩れた空の都が広がっている", RealmData.MAP_COLORS[&"sky"], 5.0)
	elif area == &"" and sky.island_at(p) != SkyLand.ID:
		_last_area = &""
	if sky.step_power and not sky.steps.is_empty():
		var near: Vector3 = sky.steps[0]["at"]
		if p.distance_to(near) < 22.0 and progress.first(&"cloud_hint"):
			_toast("雲踏み：雲の足場に乗れる。少しすると薄れて消えるので、止まらずに渡ろう")

## Inside 風鳴りの空殿 the realm waits, hidden and still; it wakes again on the way out.
func suspend(on: bool) -> void:
	if not in_realm():
		return
	_suspended = on
	if _content:
		_content.visible = not on
		_content.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	player.wind_lift = 0.0
	player.sea_surface = INF
	player.sea_neutral = false
	player.sea_push = Vector3.ZERO
	player.swim_mult = 1.0
	if on:
		hud.hide_realm()
		world.combat_hud.hide_boss()
	else:
		hud.show_realm(self)
		world.env.set_realm(kind)
		if sky:
			sky.update(player.global_position, 0.0)
		if city:
			city.update(player.global_position, 0.0)
		if deep:
			deep.update(player.global_position, 0.0)
