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
var _was_lift := false

func setup(p_world: Node3D, p_gen: TerrainGen, p_player: Player, walk: Walkability, avoid: Array, dungeon_sites: Array) -> void:
	world = p_world
	gen = p_gen
	player = p_player
	sites = RealmSites.plan(gen, walk, avoid, dungeon_sites)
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

func _origin() -> Vector3:
	return RealmData.origin(kind)

# --- the floating land -----------------------------------------------------------------------------

func _build_sky() -> void:
	sky = SkyRealm.new()
	sky.name = "SkyRealm"
	_content.add_child(sky)
	sky.build(_origin())
	var st := state(&"sky")
	var groups := []
	for i in SkyLayout.ISLANDS:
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
	spawner = RealmSpawner.new()
	spawner.name = "RealmMonsters"
	_content.add_child(spawner)
	spawner.setup(player, groups)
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
	gate.rotation.y = atan2(dir.x, dir.z)
	root.add_child(gate)
	var out := Interactable.make("外へ出る", 2.6, func(): leave())
	out.position = Vector3(0, 1.0, 0.6)
	gate.add_child(out)
	if &"s9" in state(&"sky")["devices"]:
		var hop := Interactable.make("ほかの祠へ", 2.4, func(): _next_shrine(id))
		hop.position = Vector3(dir.z, 0, -dir.x) * 4.5 + Vector3(0, 1.0, 0)
		root.add_child(hop)
		var mark := SkyParts.cyl(root, 0.5, 0.6, 0.25, SkyParts.mat("glow"), hop.position - Vector3(0, 0.85, 0), 10)
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## The way on from a shrine (toward the next island), flat.
func _start_dir(id: StringName) -> Vector3:
	var next: StringName = {&"a1": &"a2", &"b1": &"b2", &"c1": &"c2"}.get(id, &"a2")
	var d: Vector3 = SkyLayout.island(next)["at"] - SkyLayout.island(id)["at"]
	d.y = 0.0
	return d.normalized()

func _place_at_start() -> void:
	match kind:
		&"sky":
			var start: StringName = state(&"sky")["start"]
			var d := _start_dir(start)
			player.place_at(sky.top(start) + d * 8.5 + Vector3(0, 0.4, 0)) # camera clear of the shrine
			player.face(atan2(-d.x, -d.z))
			var rig := world.get_node("CameraRig")
			rig.global_position = player.global_position
			rig.yaw = atan2(-d.x, -d.z)
			sky.update(player.global_position, 0.0)
			if spawner:
				spawner.update(player.global_position)

func _rest(id: StringName) -> void:
	var st := state(kind)
	if float(_rest_t.get(id, 0.0)) > 0.0:
		_toast("祠の風がまだ戻らない（あと %d 秒）" % ceili(_rest_t[id]))
	else:
		_rest_t[id] = RealmData.SHRINE_COOL
		player.combat.stats.heal(player.combat.stats.max_hp())
		player.play_oneshot("Interact", 0.8)
		Burst.spawn(world, player.global_position + Vector3.UP, Color(0.75, 0.92, 1.0), 26)
		_toast("風の祠：休んだ（HP 全回復）。次はここから始まる")
	st["start"] = id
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
	if progress.add_mark(kind):
		c.studies.on_boss_first(current["id"])
		c.inv.add(d["gear"])
		if not _boss_ring.is_empty():
			SkyParts.light_lamp(_boss_ring)
		world.combat_hud.banner("空の灯をともした", "雲居の大鶴が守っていた灯が、ふたたび空に灯った\n%s を手に入れた" % ItemDB.get_item(d["gear"]).name, Color(0.8, 0.94, 1.0), 6.0)
		History.add_milestone("realm_boss", String(kind))
		mark_gained.emit(kind)
		if progress.marks.size() == RealmProgress.MARKS.size() and progress.first(&"marks_banner"):
			get_tree().create_timer(7.0).timeout.connect(func():
				world.combat_hud.banner("三つの印がそろった", "風見の柱のまわりに、三つの灯が回りはじめた", Color(1.0, 0.9, 0.6), 5.5)
				History.add_milestone("realm_marks", ""))
	else:
		_toast("%sを再び倒した" % b.display_name())
	boss_defeated.emit(kind)
	world.save_game()

func _on_group_cleared(island: StringName) -> void:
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
	var loot := RealmLoot.roll(kind, big, tier, hash(String(kind) + String(id)) + int(state(kind)["boss_kills"]),
		func(g): return c.inv.count(g) > 0 or c.inv.weapon == g or c.inv.armor == g)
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
	if big:
		var frag := Studies.fragment_for_realm(current["id"])
		if frag != &"":
			fragment_found.emit(frag)
	world.save_game()

# --- every frame inside ----------------------------------------------------------------------------

func _tick_inside(delta: float) -> void:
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
		var isl := sky.island_at(p)
		if isl != &"" and isl != _last_zone and player.is_on_floor():
			progress.add_to(kind, "isles", isl)
			var before := SkyLayout.zone_name(_last_zone) if _last_zone != &"" else ""
			_last_zone = isl
			if SkyLayout.zone_name(isl) != before:
				hud.announce(SkyLayout.zone_name(isl))
	_fall_cool -= delta
	if p.y < _origin().y - RealmData.FALL_DEPTH and _fall_cool <= 0.0 and not player.combat.stats.is_dead():
		fall_back()
	hud.set_height(p.y - (_origin().y - 35.0))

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
	sky = null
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
	world.env.set_realm(&"")
	world.monsters.process_mode = Node.PROCESS_MODE_INHERIT
	world.monsters.visible = true
	hud.hide_realm()

# --- dev -------------------------------------------------------------------------------------------

## Dev: stand on island `id` (sky: a5, b1, c1, boss ...).
func warp(id: StringName) -> void:
	if kind != &"sky" or SkyLayout.island(id).is_empty():
		return
	var to := sky.top(id) + Vector3(0, 0.5, 0)
	if id == &"boss":
		to = sky.spot(&"boss", 0.6, -PI * 0.5) + Vector3(0, 0.5, 0)
	player.place_at(to)
	var rig := world.get_node("CameraRig")
	rig.global_position = player.global_position
	if id == &"boss": # look across the hall at the ring and the guardian
		var d := sky.top(&"boss") - to
		player.face(atan2(-d.x, -d.z))
		rig.yaw = atan2(-d.x, -d.z)
	sky.update(player.global_position, 0.0)
	spawner.update(player.global_position)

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
		progress.add_mark(k)
		st["boss_kills"] = maxi(1, int(st["boss_kills"]))
		st["cleared"] = true

func _toast(t: String) -> void:
	world.combat_hud.toast(t)
