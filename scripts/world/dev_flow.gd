class_name DevFlow
extends Node
## Dev runs that play by themselves and print each step, stopping at the first one that fails:
## --realm=city --city-flow   忘却都市 from the first stele to the archive, the chronicle and the save ([cflow])
## --realm=city --city-flow=check   after a flow, on the same save: is everything still there ([cflow])
## --realm=city --city-dungeon --flow   忘れ路の地下: lamps, stairs, keeper, guardian, reward ([dflow])
## --realm=deep --deep-flow   深海領域 from the first dome to 記憶の間, the chronicle, the save and the
##     elder's thanks for the three marks ([deepflow])
## --realm=deep --deep-dungeon --flow   沈み灯の塔: valves, stairs, keeper, guardian, reward ([dflow])
## --chase-test[=land|sky|city]   monsters chase the hero up slopes, steps and bridges ([chase])
## The hero walks (the move keys, steered by the camera) where walking is the point; far hops are
## warps. Fights are short: the foe is struck down in a few blows once the hero stands by it.

var world: Node3D
var player: Player
var tag := "[flow]"
var god := true ## the hero's HP is kept full
var clear_r := 0.0 ## monsters this near fall at once (keepers and guardians are spared)
var failed := false
var _hub: InteractHub

func setup(w: Node3D) -> void:
	world = w
	player = w.player
	_hub = w.interact_hub

func _physics_process(_delta: float) -> void:
	if player == null:
		return
	if god and player.combat:
		player.combat.stats.hp = player.combat.stats.max_hp()
	if clear_r > 0.0:
		for m in get_tree().get_nodes_in_group("monster"):
			if m is Monster and m.alive() and not m.spec.name.begins_with("主の") and not m.spec.name.ends_with("番人") \
					and m.global_position.distance_to(player.global_position) < clear_r:
				m.take_hit(m.hp + 999, player.global_position)

func say(s: String) -> void:
	print("%s %s" % [tag, s])

## Stops the run here: prints where, then quits.
func fail(where: String) -> void:
	failed = true
	say("STUCK at %s  (hero %s, on_floor=%s)" % [where, _v(player.global_position), player.is_on_floor()])
	_finish(1)

func _finish(code: int) -> void:
	Input.action_release("move_forward")
	await get_tree().create_timer(1.0).timeout
	get_tree().quit(code)

static func _v(p: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [p.x, p.y, p.z]

func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

## Walks to `to` (world) by holding forward and turning the camera. False when stuck or fallen.
func walk_to(to: Vector3, r := 1.0, limit := 30.0) -> bool:
	var rig: Node3D = world.get_node("CameraRig")
	var t := 0.0
	var mark := player.global_position
	var mark_t := 0.0
	var jumps := 0
	var prev := player.global_position
	var ok := false
	Input.action_press("move_forward")
	while t < limit:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		var p := player.global_position
		if p.distance_to(prev) > 6.0: # put back after a fall
			say("  fell (put back from %s to %s)" % [_v(prev), _v(p)])
			break
		prev = p
		var d := to - p
		if Vector2(d.x, d.z).length() < r:
			ok = true
			break
		rig.yaw = atan2(-d.x, -d.z)
		player.camera_yaw = rig.yaw
		if t - mark_t > 1.5:
			if Vector2(p.x - mark.x, p.z - mark.z).length() < 0.6:
				if jumps >= 2:
					break
				jumps += 1
				say("  (blocked at %s, jumping)" % _v(p - _o()))
				Input.action_press("jump")
				await get_tree().physics_frame
				Input.action_release("jump")
			mark = p
			mark_t = t
	Input.action_release("move_forward")
	for i in 10: # come to a stop
		await get_tree().physics_frame
	return ok

## Walks through `points` (world); false at the first that is not reached.
func walk_path(points: Array, r := 1.0) -> bool:
	for q in points:
		if not await walk_to(q, r):
			say("  could not reach %s" % _v(q))
			return false
	return true

## Uses the nearest thing whose prompt is `action` (as [E] would). False when its prompt never shows.
func use(action: String, limit := 3.0) -> bool:
	var t := 0.0
	while t < limit:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if _hub.current and _hub.current.action == action:
			_hub.current.on_use.call()
			return true
	say("  no prompt 「%s」 (shown: 「%s」)" % [action, _hub.current.action if _hub.current else ""])
	return false

## Presses [E] until the dialogue box closes; returns the lines' count seen.
func close_dialogue(limit := 60) -> int:
	var dlg: DialogueBox = world.story.dialogue
	var n := 0
	while dlg.is_open() and n < limit:
		await get_tree().process_frame
		Input.action_press("interact")
		await get_tree().process_frame
		Input.action_release("interact")
		await get_tree().create_timer(0.05).timeout
		n += 1
	for i in 4:
		await get_tree().process_frame
	return n

## Strikes `m` (Monster or Boss) down in `blows`, standing by it. True once it is down.
func fell(m: Node3D, blows := 5) -> bool:
	if not is_instance_valid(m):
		return true
	var full: int = m.hp
	for i in blows:
		if not is_instance_valid(m) or not m.alive():
			break
		m.take_hit(ceili(full / float(blows)) + 1, player.global_position)
		await wait(0.5)
	await wait(0.6)
	return not is_instance_valid(m) or not m.alive()

func _monsters_near(p: Vector3, r: float) -> Array:
	return get_tree().get_nodes_in_group("monster").filter(func(m): return m is Monster and m.alive() and m.global_position.distance_to(p) < r)

# --- 忘却都市 -------------------------------------------------------------------------------------

func _rr() -> RealmRun:
	return world.realms

func _o() -> Vector3:
	return RealmData.origin(_rr().kind if _rr().kind != &"" else &"city")

func city_flow(check := false) -> void:
	tag = "[cflow]"
	var rr := _rr()
	if rr.city == null:
		fail("entering 忘却都市 (no city)")
		return
	if check:
		await _city_check()
		return
	var steps := [_city_memory, _city_water, _city_seals, _city_guardian, _city_archive, _city_records]
	var names := ["1 碑と記憶", "2 水盤と水門", "3 祭壇と息の印", "4 守衛と名づけ", "5 編み手の書庫", "6 年代記・図鑑・保存"]
	for i in steps.size():
		say("== %s ==" % names[i])
		var ok: bool = await steps[i].call()
		if not ok or failed:
			if not failed:
				fail(names[i])
			return
		say("-- %s: ok" % names[i])
	say("ALL OK")
	_finish(0)

func _ghost_solid(id: StringName) -> bool:
	var g: Dictionary = _rr().city.ghosts[id]
	return (g["body"] as Node).is_inside_tree()

func _read(id: StringName) -> bool:
	var st := CityLayout.stele(id)
	_rr().place(st["at"] + Vector3(0, 0.5, 2.0).rotated(Vector3.UP, st["yaw"]), st["yaw"])
	await wait(0.4)
	if not await walk_to(_o() + st["at"], 0.5, 6.0):
		say("  could not walk up to stele %s" % id)
		return false
	if not await use("碑を読む"):
		return false
	await wait(CityRealm.READ_TIME + 0.3)
	var lines := await close_dialogue()
	var read: bool = id in _rr().state(&"city")["steles"]
	say("  read %s: recorded=%s, dialogue taps=%d" % [id, read, lines])
	return read

## 1: P1 → the streets come back and bear the hero; W1 → the bridges of the wind quarter; the fog thins.
func _city_memory() -> bool:
	var c := _rr().city
	var seen0: float = world.env.city_seen
	say("  before: steles=%d seen=%.0fm street_e solid=%s wind_bridges solid=%s" % [_rr().state(&"city")["steles"].size(), seen0, _ghost_solid(&"street_e"), _ghost_solid(&"wind_bridges")])
	clear_r = 9.0
	if not await _read(&"P1"):
		return false
	await wait(CityRealm.FADE_TIME + CityRealm.FOG_EASE)
	var seen1: float = world.env.city_seen
	say("  after P1: street_e solid=%s seen %.0fm -> %.0fm (fog %.4f)" % [_ghost_solid(&"street_e"), seen0, seen1, world.env.city_fog])
	if not _ghost_solid(&"street_e") or seen1 <= seen0:
		return false
	# walk the east street out of the plaza to the wind quarter
	var low := INF
	var path := [_o() + Vector3(18, 0, 8), _o() + Vector3(30, 0, 0), _o() + Vector3(64, 0, 0)]
	for q in path:
		if not await walk_to(q, 1.2):
			say("  stopped on the east street before %s" % _v(q))
			return false
		low = minf(low, player.global_position.y - _o().y)
	say("  walked the east street to %s (lowest y %.2f)" % [_v(player.global_position - _o()), low])
	if not await _read(&"W1"):
		return false
	await wait(CityRealm.FADE_TIME + 0.5)
	say("  after W1: wind_bridges solid=%s seen=%.0fm" % [_ghost_solid(&"wind_bridges"), world.env.city_seen])
	# over the first bridge from the landing to p1
	if not await walk_path([_o() + Vector3(72, 0, 0.8), _o() + Vector3(80, 0, 3.2), _o() + Vector3(84, 0, 4)], 1.0):
		say("  could not cross the bridge L -> p1")
		return false
	var y := player.global_position.y - _o().y
	say("  crossed the bridge to p1: y=%.2f on_floor=%s" % [y, player.is_on_floor()])
	return absf(y) < 1.0

## 2: S1 → the pier; the lever drains the basin and opens the water gate; the valve below says so.
func _city_water() -> bool:
	var c := _rr().city
	if not await _read(&"S1"):
		return false
	await wait(CityRealm.FADE_TIME + 0.3)
	say("  water_pier solid=%s water_y=%.1f gate shut=%s" % [_ghost_solid(&"water_pier"), c.water_y, c._gate_body.get_parent() != null])
	# around the basin's west side to the pier on its south rim
	var o := _o()
	if not await walk_path([o + Vector3(-15, -1, 76), o + Vector3(-15, -1, 108.5), o + Vector3(6, -1, 108.8), o + Vector3(6, -1, 102.6)], 1.0):
		return false
	if not await use("レバーを引く"):
		return false
	await wait(CityLayout.DRAIN_TIME + 1.0)
	var drained: bool = &"water" in _rr().state(&"city")["levers"]
	say("  lever: drained=%s water_y=%.1f water shown=%s gate shut=%s" % [drained, c.water_y, c._water.visible, c._gate_body.get_parent() != null])
	if not drained or c._gate_body.get_parent() != null:
		return false
	# down the stair along the west wall to the valve
	if not await walk_path([o + Vector3(6, -1, 108.5), o + Vector3(-15, -1, 108.5), o + Vector3(-15, -1, 81.5), o + Vector3(-10.5, -1, 81.5)], 1.0):
		return false
	var down := await walk_path([o + Vector3(-10.5, -1, 86.5), o + Vector3(-10.5, -9, 101.0), o + Vector3(2.8, -9, 98.0)], 0.5)
	say("  stair down into the basin: %s (hero %s)" % ["ok" if down else "FAILED", _v(player.global_position - o)])
	if not down:
		return false
	if not await use("弁を回す"):
		return false
	await wait(0.5)
	say("  valve after the lever: levers=%s (no second drain)" % [_rr().state(&"city")["levers"]])
	# and back up the stair, round to the water gate and into the altar room
	var up := await walk_path([o + Vector3(-10.5, -9, 102.5), o + Vector3(-10.5, -1, 86.0), o + Vector3(-10.5, -1, 81.5)], 1.0)
	say("  stair up out of the basin: %s (hero %s)" % ["ok" if up else "FAILED", _v(player.global_position - o)])
	if not up:
		return false
	if not await walk_path([o + Vector3(-15, -1, 81.5), o + Vector3(-15, -1, 108.5), o + Vector3(0, -1, 108.5)], 1.0):
		return false
	clear_r = 0.0
	var thru := await walk_to(o + Vector3(0, -1, 113.0), 1.0, 10.0)
	say("  through the water gate: %s (hero %s)" % [thru, _v(player.global_position - o)])
	return thru

## 3: the four keepers fall, each altar's stand shows, the four seals are taken, the door counts them.
func _city_seals() -> bool:
	var o := _o()
	var order := [[&"water", Vector3(0, -1, 113.5)], [&"root", Vector3(0, 16.5, -99.5)], [&"wind", Vector3(100, 18.5, -20.0)], [&"crystal", Vector3(-75, 0.5, -15.5)]]
	for e in order:
		var seal: StringName = e[0]
		var a := CityLayout.altar(seal)
		if seal == &"crystal": # K1 brings back the narrow way outside the inner wall; in by it
			if not await _read(&"K1"):
				return false
			await wait(CityRealm.FADE_TIME + 0.3)
			if not await walk_path([o + Vector3(-68.5, 0, -12.0), o + Vector3(-68.5, 0, -24.5), o + Vector3(-72.0, 0, -24.5)], 0.8):
				say("  could not take the side way (crys_side solid=%s)" % _ghost_solid(&"crys_side"))
				return false
			say("  took the side way into the altar room (crys_side solid=%s)" % _ghost_solid(&"crys_side"))
		elif seal != &"water":
			_rr().place(e[1], 0.0)
			await wait(1.0)
		var keepers := []
		var t := 0.0
		while keepers.is_empty() and t < 5.0:
			await wait(0.3)
			t += 0.3
			keepers = _monsters_near(o + a["at"], 9.0).filter(func(m): return m.spec.name.begins_with("主の"))
		if keepers.is_empty():
			say("  no keeper by the %s altar" % seal)
			return false
		var k: Monster = keepers[0]
		var kname: String = k.spec.name
		if not await walk_to(k.global_position, 2.2, 8.0):
			say("  (could not get right up to the %s keeper; striking from %s)" % [seal, _v(player.global_position - o)])
		if not await fell(k):
			say("  the %s keeper did not fall" % seal)
			return false
		await wait(0.8)
		if not _rr().city.stands.has(seal):
			say("  no seal stand at the %s altar after its keeper fell" % seal)
			return false
		if not await walk_to(o + a["at"], 1.2, 8.0):
			say("  could not walk to the %s altar" % seal)
			return false
		if not await use("息の印を受け取る"):
			return false
		await wait(0.3)
		say("  %s: keeper %s down, seal taken (%d/4)" % [seal, kname, _rr().state(&"city")["seals"].size()])
	return _rr().state(&"city")["seals"].size() == 4

## 4: the door takes the seals, the stairs lead down, the guardian falls, the pillar is named.
func _city_guardian() -> bool:
	var rr := _rr()
	var o := _o()
	clear_r = 9.0
	rr.place(CityLayout.DOOR4 + Vector3(0, 0.5, 6.0), 0.0)
	await wait(0.6)
	if not await walk_to(o + CityLayout.DOOR4 + Vector3(0, 0, 4.0), 0.8, 6.0):
		return false
	say("  door label before: %s" % rr.city._door_label.text)
	if not await use("四つの印をはめる"):
		return false
	await wait(3.5)
	say("  door open=%s label=%s" % [&"door" in rr.state(&"city")["levers"], rr.city._door_label.text])
	if not await use("階段を降りる（柱の間へ）"):
		return false
	var tt := 0.0
	while player.global_position.y - o.y > -10.0 and tt < 6.0:
		await wait(0.2)
		tt += 0.2
	await wait(1.2)
	var hy := player.global_position.y - o.y
	say("  down in the hall: y=%.1f" % hy)
	if hy > -14.0:
		return false
	var b: Boss = rr.boss
	if b == null or not b.alive():
		say("  no guardian in the hall")
		return false
	clear_r = 0.0
	await walk_to(b.global_position, 3.5, 10.0)
	await wait(0.5)
	say("  guardian %s awake=%s hp=%d" % [b.display_name(), b.brain.state != BossBrain.State.SLEEP, b.hp])
	clear_r = 6.0
	if not await fell(b, 6):
		say("  the guardian did not fall")
		return false
	await wait(2.0)
	var inv := player.combat.inv
	var d: Dictionary = BossDB.get_boss(&"realm_city")
	say("  guardian down: mark=%s cleared=%s gear %s=%d %s=%d" % [rr.progress.has_mark(&"city"), rr.state(&"city")["cleared"], d["gear"], inv.count(d["gear"]), d["gear2"], inv.count(d["gear2"])])
	if not rr.progress.has_mark(&"city") or inv.count(d["gear"]) < 1:
		return false
	# the naming: first 「あとで」, then a name
	if not await walk_to(o + CityLayout.NAMING + Vector3(0, 0, 1.0), 0.8, 12.0):
		return false
	for pick in ["", "kazemusubi"]:
		if not await use("柱に触れる"):
			return false
		await wait(0.2)
		var taps := await close_dialogue()
		await wait(0.3)
		var menu: NameMenu = rr.name_menu
		if menu == null or not menu.visible:
			say("  the naming menu did not open (dialogue taps %d)" % taps)
			return false
		var want := "あとで" if pick == "" else NameMenu.city_name(pick)
		var btn: Button = null
		for n in menu.find_children("*", "Button", true, false):
			if (n as Button).text.strip_edges().begins_with(want):
				btn = n
		if btn == null:
			say("  no button 「%s」" % want)
			return false
		btn.pressed.emit()
		await wait(0.6)
		say("  naming: pressed 「%s」 -> named=「%s」 menu open=%s" % [btn.text, rr.progress.named, menu.visible])
		if UiState.any_open():
			say("  a menu is still open")
			return false
	return rr.progress.named == "kazemusubi"

## 5: the archive's seal: refused under archaeology Lv10, open at Lv10; its stele and a chest.
func _city_archive() -> bool:
	var rr := _rr()
	var o := _o()
	var st := player.combat.studies
	st.set_level(&"archaeo", 5)
	if not await walk_path([o + Vector3(6.5, -16, 4.0), o + Vector3(6.5, -16, -8.0), o + CityLayout.ARCHIVE_DOOR + Vector3(0, 0, 1.2)], 0.8): # round the pillar
		return false
	if not await use("封印を読む（編み手の書庫）"):
		return false
	await wait(0.3)
	say("  at Lv5: archive open=%s" % rr.state(&"city")["archive"])
	if rr.state(&"city")["archive"]:
		return false
	st.set_level(&"archaeo", 10)
	if not await use("封印を読む（編み手の書庫）"):
		return false
	await wait(1.5)
	say("  at Lv10: archive open=%s" % rr.state(&"city")["archive"])
	if not rr.state(&"city")["archive"]:
		return false
	if not await walk_path([o + Vector3(0, -16, -21.5), o + CityLayout.CHESTS.filter(func(c): return c["id"] == &"a1")[0]["at"] + Vector3(0, 0, 1.6)], 0.8):
		say("  could not walk into the archive")
		return false
	if not await use("宝箱を開ける"):
		return false
	await wait(0.3)
	say("  archive chest a1 opened=%s" % (&"a1" in rr.state(&"city")["chests"]))
	if not await _read(&"A1"):
		return false
	# a forgotten house at Lv10: R2 brings back the walk to the hidden room on the root quarter
	if not await _read(&"R2"):
		return false
	await wait(CityRealm.FADE_TIME + 0.3)
	clear_r = 9.0
	var hut := await walk_path([o + Vector3(17, 10, -120), o + Vector3(17, 10, -131.5)], 0.8)
	say("  root_walk solid=%s, walked into the hidden room: %s (y=%.1f)" % [_ghost_solid(&"root_walk"), hut, player.global_position.y - o.y])
	return hut and absf(player.global_position.y - o.y - 10.0) < 1.0

## 6: the chronicle, the 図鑑 line, the save, read back.
func _city_records() -> bool:
	var rr := _rr()
	var want := {"realm_enter": "city", "realm_boss": "city", "realm_name": "kazemusubi"}
	var got := {}
	for r in History.records({"kinds": [&"milestone"]}):
		var w: String = r["data"].get("what", "")
		if want.has(w) and r["data"].get("id", "") == want[w]:
			got[w] = HistoryText.line(r)
	for w in want:
		say("  chronicle %s: %s" % [w, got.get(w, "MISSING")])
	if got.size() < want.size():
		return false
	var line: String = world.get_node("Journal")._city_line()
	say("  図鑑: %s" % line)
	if not line.contains(NameMenu.city_name("kazemusubi")):
		return false
	world.get_node("Journal").open_chronicle()
	await wait(0.8)
	world.get_node("Journal").toggle()
	await wait(0.3)
	world.save_game()
	return _check_saved()

func _check_saved() -> bool:
	var path: String = Discovery.save_path
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		say("  save unreadable: %s" % path)
		return false
	var ex: Dictionary = data.get("extra", {})
	var p := RealmProgress.new()
	p.from_data(ex.get("realms"))
	var st := p.state(&"city")
	var inv: Dictionary = ex.get("hero", {}).get("inv", {}).get("items", {})
	var d: Dictionary = BossDB.get_boss(&"realm_city")
	say("  save read back: named=%s mark=%s steles=%d seals=%d levers=%s archive=%s cleared=%s chests=%s %s=%s %s=%s" % [p.named, p.has_mark(&"city"),
		st["steles"].size(), st["seals"].size(), st["levers"], st["archive"], st["cleared"], st["chests"], d["gear"], inv.get(String(d["gear"]), 0), d["gear2"], inv.get(String(d["gear2"]), 0)])
	return p.named == "kazemusubi" and p.has_mark(&"city") and st["seals"].size() == 4 and st["archive"] and st["cleared"] and &"door" in st["levers"] and &"water" in st["levers"]

## --city-flow=check: on a save the flow finished, the city comes back as it was left.
func _city_check() -> bool:
	var rr := _rr()
	var c := rr.city
	var st := rr.state(&"city")
	await wait(1.0)
	var ok: bool = rr.progress.named == "kazemusubi" and st["archive"] and &"door" in st["levers"] and not c._water.visible \
		and c._gate_body.get_parent() == null and _ghost_solid(&"street_e") and _ghost_solid(&"root_walk") and c.stands.size() == 4
	say("check: named=%s archive=%s door=%s water shown=%s gate shut=%s street_e=%s root_walk=%s stands=%d seen=%.0fm boss alive=%s naming stone=%s" % [
		rr.progress.named, st["archive"], &"door" in st["levers"], c._water.visible, c._gate_body.get_parent() != null,
		_ghost_solid(&"street_e"), _ghost_solid(&"root_walk"), c.stands.size(), world.env.city_seen, rr.boss != null and rr.boss.alive(), c.naming_root != null])
	say("CHECK OK" if ok else "CHECK FAILED")
	_finish(0 if ok else 1)
	return ok

# --- 忘れ路の地下 -----------------------------------------------------------------------------------

func city_dungeon_flow() -> void:
	await realm_dungeon_flow(&"city")

var _dkind := &"city"

## A realm's big dungeon (忘れ路の地下 / 沈み灯の塔) played through ([dflow]).
func realm_dungeon_flow(kind: StringName) -> void:
	tag = "[dflow]"
	_dkind = kind
	var dr: DungeonRun = world.dungeons
	var t := 0.0
	while not (dr.in_dungeon() and dr.realm_of() == kind):
		await wait(0.5)
		t += 0.5
		if t > 30.0:
			fail("entering the dungeon of %s" % kind)
			return
	await wait(1.5)
	clear_r = 0.0
	for f in dr.layout.floors.size():
		say("== floor %d (rooms %d) ==" % [f + 1, dr.floor_node.room_count()])
		var last := f == dr.layout.floors.size() - 1
		if not last:
			if not await _dungeon_lamps(dr) or not await _dungeon_stairs(dr):
				if not failed:
					fail("floor %d" % (f + 1))
				return
		else:
			if not await _dungeon_boss(dr):
				if not failed:
					fail("the guardian's floor")
				return
	say("ALL OK")
	_finish(0)

func _dungeon_lamps(dr: DungeonRun) -> bool:
	var act: String = DungeonRun.REALM_DUNGEON[_dkind]["act"]
	var lamps := dr._content.find_children("*", "Interactable", true, false).filter(func(n): return (n as Interactable).action == act)
	say("  lamps: %d (left %d)" % [lamps.size(), dr._stones_left])
	if lamps.size() != DungeonRun.STONES_PER_FLOOR:
		return false
	for l in lamps:
		var at: Vector3 = (l as Node3D).global_position
		player.place_at(Vector3(at.x, at.y - 0.7, at.z + 2.0))
		await wait(0.4)
		for m in _monsters_near(at, 14.0):
			await fell(m, 1)
		if not await walk_to(Vector3(at.x, at.y, at.z), 0.8, 5.0):
			say("  could not step up to a lamp at %s" % _v(at))
		if not await use(act):
			return false
		await wait(0.3)
		say("  lamp lit, left %d" % dr._stones_left)
	return dr._stones_left == 0

func _stairs_portal(dr: DungeonRun) -> Node3D:
	for n in dr._content.get_children():
		for k in n.get_children():
			if k is Interactable and (k as Interactable).action == "下の階へ":
				return n
	return null

func _dungeon_stairs(dr: DungeonRun) -> bool:
	var portal := _stairs_portal(dr)
	if portal == null:
		say("  no stairs on this floor")
		return false
	say("  stairs open before the guards fall: %s" % portal.visible)
	var at := portal.global_position
	player.place_at(at + Vector3(0, 0.3, 5.0))
	await wait(0.6)
	var guards := _monsters_near(at, 12.0)
	for m in guards:
		var mname: String = (m as Monster).spec.name
		var keeper: bool = mname.ends_with("番人")
		if not await fell(m, 4 if keeper else 1):
			return false
		if keeper:
			say("  keeper 「%s」 fell" % mname)
	await wait(0.6)
	say("  guards down: %d, stairs open=%s" % [guards.size(), portal.visible])
	if not portal.visible:
		return false
	var f0 := dr.floor_index
	if not await walk_to(at, 1.0, 6.0):
		return false
	if not await use("下の階へ"):
		return false
	var t := 0.0
	while dr.floor_index == f0 and t < 5.0:
		await wait(0.2)
		t += 0.2
	await wait(1.0)
	return dr.floor_index == f0 + 1

func _dungeon_boss(dr: DungeonRun) -> bool:
	dr.warp(&"goal")
	await wait(0.6)
	var b: Boss = dr.boss
	if b == null:
		say("  no guardian")
		return false
	await walk_to(b.global_position, 4.0, 8.0)
	await wait(0.5)
	say("  guardian 「%s」 hp=%d" % [b.display_name(), b.hp])
	clear_r = 8.0
	if not await fell(b, 6):
		return false
	await wait(2.0)
	clear_r = 0.0
	var sid: StringName = DungeonSites.CITY_ID if _dkind == &"city" else DungeonSites.DEEP_ID
	var gear: StringName = BossDB.get_boss(sid)["gear"]
	var st := dr.state(sid)
	say("  guardian down: boss_kills=%d cleared=%s %s(%s)=%d" % [st["boss_kills"], st["cleared"], gear, ItemDB.get_item(gear).name, player.combat.inv.count(gear)])
	if player.combat.inv.count(gear) < 1:
		return false
	# the deepest chest, then the save read back
	var chest: Node3D = null
	for n in dr._content.get_children():
		if n is Node3D and n.visible and n.get_children().any(func(k): return k is Interactable and (k as Interactable).action == "宝箱を開ける"):
			if chest == null or (n as Node3D).global_position.distance_to(player.global_position) < chest.global_position.distance_to(player.global_position):
				chest = n
	say("  deepest chest: %s" % (_v(chest.global_position - player.global_position) if chest else "none"))
	if chest:
		await walk_to(chest.global_position + Vector3(0, 0, 1.5), 0.8, 8.0)
		if not await use("宝箱を開ける"):
			return false
		await wait(0.5)
	world.save_game()
	var data = JSON.parse_string(FileAccess.get_file_as_string(Discovery.save_path))
	var ex: Dictionary = data.get("extra", {}) if data is Dictionary else {}
	var dg: Dictionary = ex.get("dungeons", {}).get(String(sid), {})
	var items: Dictionary = ex.get("hero", {}).get("inv", {}).get("items", {})
	say("  save read back: boss_kills=%s cleared=%s chests=%s %s=%s" % [dg.get("boss_kills"), dg.get("cleared"), dg.get("chests"), gear, items.get(String(gear), 0)])
	if int(items.get(String(gear), 0)) < 1 or int(dg.get("boss_kills", 0)) < 1:
		return false
	dr.leave(true)
	await wait(1.0)
	say("  out: in_dungeon=%s in_realm=%s hero %s" % [dr.in_dungeon(), _rr().in_realm(), _v(player.global_position - _o())])
	return not dr.in_dungeon() and _rr().in_realm()

# --- 深海領域 ---------------------------------------------------------------------------------------

## Swims to `to` (world): forward toward it, [Space] up / [roll] down as the height asks. False
## when stuck.
func swim_to(to: Vector3, r := 1.2, limit := 40.0) -> bool:
	var rig: Node3D = world.get_node("CameraRig")
	var t := 0.0
	var mark := player.global_position
	var mark_t := 0.0
	var ok := false
	Input.action_press("move_forward")
	while t < limit:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var p := player.global_position
		var d := to - p
		if d.length() < r or (Vector2(d.x, d.z).length() < r and absf(d.y) < r * 2.0 and not player.swimming):
			ok = true
			break
		rig.yaw = atan2(-d.x, -d.z)
		player.camera_yaw = rig.yaw
		if Vector2(d.x, d.z).length() < 0.6:
			Input.action_release("move_forward")
		else:
			Input.action_press("move_forward")
		if d.y > 0.6:
			Input.action_press("jump")
			Input.action_release("dodge")
		elif d.y < -0.6 and player.swimming:
			Input.action_press("dodge")
			Input.action_release("jump")
		else:
			Input.action_release("jump")
			Input.action_release("dodge")
		if t - mark_t > 2.5:
			if p.distance_to(mark) < 0.6:
				break
			mark = p
			mark_t = t
	for a in ["move_forward", "jump", "dodge"]:
		Input.action_release(a)
	for i in 10:
		await get_tree().physics_frame
	return ok

func deep_flow(check := false) -> void:
	tag = "[deepflow]"
	var rr := _rr()
	if rr.deep == null:
		fail("entering 深海領域 (no deep)")
		return
	if check:
		await _deep_check()
		return
	var steps := [_deep_dome, _deep_shallows, _deep_corridor, _deep_dark, _deep_guardian, _deep_records]
	var names := ["1 泡の祠と泳ぎ", "2 光の浅瀬", "3 青の回廊（息・泡の柱・潮の流れ・水の弁）", "4 闇の底と鍵のない扉", "5 深淵の渦殻", "6 年代記・図鑑・保存・長老のお礼"]
	for i in steps.size():
		say("== %s ==" % names[i])
		var ok: bool = await steps[i].call()
		if not ok or failed:
			if not failed:
				fail(names[i])
			return
		say("-- %s: ok" % names[i])
	say("ALL OK")
	_finish(0)

## 1: inside the dome the hero walks (no water); out of it, swims; [Space] stops under the surface.
func _deep_dome() -> bool:
	var rr := _rr()
	var o := _o()
	await wait(1.0)
	var lp := player.global_position - o
	say("  start %s dome=%s swimming=%s on_floor=%s sea=%s breath=%.0f" % [_v(lp), DeepLayout.dome_at(lp), player.swimming, player.is_on_floor(), player.sea_surface, rr.breath.value])
	if DeepLayout.dome_at(lp) != &"dome_a" or player.swimming:
		return false
	var out: Vector3 = o + DeepLayout.shrine(&"dome_a")["at"] + Vector3(14, 3, 2)
	if not await swim_to(out, 1.5, 20.0):
		say("  could not swim out of the dome")
		return false
	say("  out: swimming=%s neutral=%s y=%.1f" % [player.swimming, player.sea_neutral, player.global_position.y - o.y])
	if not player.swimming:
		return false
	Input.action_press("jump")
	await wait(5.0)
	Input.action_release("jump")
	var top := player.global_position.y - o.y
	say("  holding [Space] 5 s: feet at y=%.2f (ceiling %.1f)" % [top, DeepLayout.CEIL_FEET])
	if top > DeepLayout.CEIL_FEET + 0.05:
		return false
	await wait(1.0)
	var still := player.global_position.y - o.y
	say("  let go 1 s: y=%.2f (no sinking or floating: %s)" % [still, absf(still - top) < 0.5])
	Input.action_press("dodge")
	await wait(1.0)
	Input.action_release("dodge")
	var down := player.global_position.y - o.y
	say("  [roll] 1 s: y=%.2f" % down)
	return down < top - 1.5 and absf(still - top) < 0.5

## 2: the shallows: breath stays full; two finds, a chest.
func _deep_shallows() -> bool:
	var rr := _rr()
	var o := _o()
	clear_r = 12.0
	await wait(3.0)
	say("  breath in A after 3 s: %.0f/%.0f (bar shown=%s)" % [rr.breath.value, rr.breath.max_value, rr.hud._breath.visible])
	if rr.breath.ratio() < 0.999:
		return false
	for fid in [&"deep_lampcoral", &"deep_kelp"]:
		var at: Vector3 = o + DeepLayout.find_at(fid)
		rr.place(at - o + Vector3(-4, 2.0, -3), 0.0)
		await wait(0.4)
		if not await swim_to(at + Vector3(0, 1.0, 0), 1.6, 15.0):
			say("  could not reach %s" % fid)
			return false
		if not await use("調べる"):
			return false
		await wait(1.2)
		_close_popup()
		say("  find %s: %s" % [fid, fid in rr.state(&"deep")["finds"]])
	var ca: Vector3 = o + DeepLayout.chest_at(DeepLayout.chest(&"ch_a1"))
	rr.place(ca - o + Vector3(-3, 2.0, -3), 0.0)
	await wait(0.4)
	if not await swim_to(ca + Vector3(0, 0.8, 1.6), 1.2, 12.0):
		return false
	if not await use("宝箱を開ける"):
		return false
	await wait(0.4)
	say("  chest ch_a1 opened=%s" % (&"ch_a1" in rr.state(&"deep")["chests"]))
	return &"ch_a1" in rr.state(&"deep")["chests"] and rr.state(&"deep")["finds"].size() == 2

func _close_popup() -> void:
	var pop = world.get_node("Discoveries").popup
	if pop and pop.has_method("close") and pop.visible:
		pop.close()
	for i in 3:
		await get_tree().process_frame

## 3: the corridor: the breath runs down, a pillar gives it back, a current carries the hero,
## the water clock (第13片), the valve (考古学 Lv9), the dome of B (a rest: the next start).
func _deep_corridor() -> bool:
	var rr := _rr()
	var o := _o()
	var deep := rr.deep
	clear_r = 14.0
	rr.place(Vector3(128, -26, 6), -PI * 0.6)
	await wait(0.3)
	var b0 := rr.breath.value
	await wait(5.0)
	var b1 := rr.breath.value
	say("  breath in B: %.1f -> %.1f in 5 s (zone %s, bar shown=%s)" % [b0, b1, DeepLayout.zone_at(player.global_position - o), rr.hud._breath.visible])
	if not (b1 < b0 - 3.0 and b1 > b0 - 5.0):
		return false
	var pl: Vector3 = deep.pillars[1]
	rr.place(Vector3(pl.x, DeepLayout.floor_y(pl.x, pl.z) + 4.0, pl.z), 0.0)
	await wait(2.0)
	say("  in the pillar 2 s: breath %.1f (in_pillar=%s)" % [rr.breath.value, DeepLayout.in_pillar(player.global_position - o, deep.pillars)])
	if rr.breath.value < b1 + 20.0 and rr.breath.ratio() < 0.999:
		return false
	var cur := DeepLayout.current_at(0)
	rr.place(cur - DeepLayout.current_dir() * 8.0, 0.0)
	await wait(0.2)
	var c0 := player.global_position
	await wait(2.0)
	var moved := (player.global_position - c0).dot(DeepLayout.current_dir())
	say("  in the current 2 s (no input): carried %.1f m along it" % moved)
	if moved < 3.0:
		return false
	# the water clock: 第13片
	var frags := player.combat.studies.frags
	var clock: Vector3 = o + DeepLayout.find_at(&"deep_waterclock")
	rr.warp(&"clock")
	await wait(0.4)
	if not await swim_to(clock + Vector3(0, 1.2, 0), 1.8, 12.0):
		return false
	if not await use("調べる"):
		return false
	await wait(1.2)
	_close_popup()
	say("  water clock: found=%s frag_13=%s" % [&"deep_waterclock" in rr.state(&"deep")["finds"], &"frag_13" in frags])
	if not &"frag_13" in player.combat.studies.frags:
		return false
	# the water valve: refused under Lv9, turned at Lv9
	var st := player.combat.studies
	st.set_level(&"archaeo", 5)
	rr.warp(&"valve")
	await wait(0.4)
	if not await swim_to(o + RealmRun._deep_above(DeepLayout.VALVE, 1.6), 1.4, 10.0):
		return false
	var n0: int = deep.pillars.size()
	if not await use("回す（水の弁）"):
		return false
	say("  at Lv5: valve=%s" % (&"valve" in rr.state(&"deep")["devices"]))
	if &"valve" in rr.state(&"deep")["devices"]:
		return false
	st.set_level(&"archaeo", 9)
	if not await use("回す（水の弁）"):
		return false
	await wait(0.5)
	say("  at Lv9: valve=%s pillars %d -> %d" % [&"valve" in rr.state(&"deep")["devices"], n0, deep.pillars.size()])
	if deep.pillars.size() <= n0:
		return false
	# the dome of B: rest, the next start
	var db: Vector3 = DeepLayout.shrine(&"dome_b")["at"]
	rr.place(db + Vector3(0, 0.4, 0) + deep._way_on(&"dome_b") * 3.0, 0.0)
	await wait(0.5)
	var side := Vector3(deep._way_on(&"dome_b").z, 0, -deep._way_on(&"dome_b").x)
	if not await walk_to(o + db + side * 2.2, 0.8, 6.0):
		say("  could not walk to the shrine stone")
	if not await use("休む（泡の祠）"):
		return false
	say("  rested at dome_b: start=%s shrines=%s" % [rr.state(&"deep")["start"], rr.state(&"deep")["shrines"]])
	if rr.state(&"deep")["start"] != &"dome_b":
		return false
	# the tower's gate is there
	rr.warp(&"gate")
	await wait(0.5)
	var gate_ok := await use("入る：" + DungeonSites.DEEP_NAME, 2.0)
	if gate_ok:
		await wait(4.5)
		say("  into the tower: in_dungeon=%s" % world.dungeons.in_dungeon())
		world.dungeons.leave(true)
		await wait(1.0)
		say("  back: in_realm=%s hero %s swimming=%s" % [rr.in_realm(), _v(player.global_position - o), player.swimming])
	return gate_ok and rr.in_realm()

## 4: the dark: the hero's light, the altar (a find), the door that rolls aside, through to the hall.
func _deep_dark() -> bool:
	var rr := _rr()
	var o := _o()
	var deep := rr.deep
	clear_r = 14.0
	rr.warp(&"C")
	await wait(1.0)
	say("  in C: zone=%s lamp=%s fog end=%.0f" % [DeepLayout.zone_at(player.global_position - o), deep.lamp.visible, world.env.environment.fog_depth_end])
	if not deep.lamp.visible:
		return false
	var alt: Vector3 = o + DeepLayout.find_at(&"deep_altar")
	rr.place(alt - o + Vector3(-4, 2.0, -3), 0.0)
	await wait(0.3)
	if not await swim_to(alt + Vector3(0, 1.2, 0), 1.8, 12.0):
		return false
	if not await use("調べる"):
		return false
	await wait(1.2)
	_close_popup()
	rr.warp(&"door")
	await wait(0.5)
	var to_hall := (DeepLayout.HALL - DeepLayout.DOOR) * Vector3(1, 0, 1)
	var before := o + DeepLayout.DOOR - to_hall.normalized() * 3.0 + Vector3(0, 1.2, 0)
	say("  at the door: hero %s, going to %s" % [_v(player.global_position - o), _v(before - o)])
	if not await swim_to(before, 1.2, 10.0):
		say("  could not swim up to the door (hero %s)" % _v(player.global_position - o))
	if not await use("押す（鍵のない扉）"):
		return false
	await wait(DeepLayout.DOOR_OPEN_TIME + 0.5)
	say("  door open=%s saved=%s" % [deep.door_open, &"door" in rr.state(&"deep")["devices"]])
	if not deep.door_open:
		return false
	var into: Vector3 = o + DeepLayout.HALL + (DeepLayout.DOOR - DeepLayout.HALL).normalized() * (DeepLayout.HALL_R - 4.0) + Vector3(0, 1.0, 0)
	if not await swim_to(into, 2.0, 20.0):
		say("  could not swim through the door")
		return false
	await wait(1.0)
	var lp := player.global_position - o
	say("  in the hall: dome=%s swimming=%s breath=%.0f" % [DeepLayout.dome_at(lp), player.swimming, rr.breath.value])
	return DeepLayout.dome_at(lp) == &"hall" and not player.swimming

## 5: the guardian: the mark 「水底の記憶」, 潮守りの鎧, the deepest chest and 第14片.
func _deep_guardian() -> bool:
	var rr := _rr()
	var b: Boss = rr.boss
	if b == null or not b.alive():
		say("  no guardian")
		return false
	clear_r = 0.0
	await walk_to(b.global_position, 4.0, 10.0)
	await wait(0.5)
	say("  guardian %s awake=%s hp=%d" % [b.display_name(), b.brain.state != BossBrain.State.SLEEP, b.hp])
	clear_r = 8.0
	if not await fell(b, 6):
		return false
	await wait(2.0)
	var d: Dictionary = BossDB.get_boss(&"realm_deep")
	var inv := player.combat.inv
	say("  guardian down: mark=%s cleared=%s %s=%d" % [rr.progress.has_mark(&"deep"), rr.state(&"deep")["cleared"], d["gear"], inv.count(d["gear"])])
	if not rr.progress.has_mark(&"deep") or inv.count(d["gear"]) < 1:
		return false
	var chest: Node3D = rr._chests.get(&"boss")
	if chest == null or not chest.visible:
		say("  the deepest chest is not shown")
		return false
	if not await walk_to(chest.global_position + (player.global_position - chest.global_position).normalized() * 1.6, 0.8, 10.0):
		return false
	if not await use("宝箱を開ける"):
		return false
	await wait(0.6)
	say("  deepest chest opened=%s frag_14=%s" % [&"boss" in rr.state(&"deep")["chests"], &"frag_14" in player.combat.studies.frags])
	return &"frag_14" in player.combat.studies.frags

## 6: the chronicle, the 図鑑 line, the save read back; then out, and the elder's thanks once the
## three marks are held (2000 晶貨, once) and the lights round the pillar.
func _deep_records() -> bool:
	var rr := _rr()
	var want := {"realm_enter": "deep", "realm_boss": "deep"}
	var got := {}
	for r in History.records({"kinds": [&"milestone"]}):
		var w: String = r["data"].get("what", "")
		if want.has(w) and r["data"].get("id", "") == want[w]:
			got[w] = HistoryText.line(r)
	for w in want:
		say("  chronicle %s: %s" % [w, got.get(w, "MISSING")])
	if got.size() < want.size():
		return false
	say("  図鑑: %s" % world.get_node("Journal")._deep_line())
	world.realm_map.open()
	await wait(0.6)
	world.realm_map.close()
	await wait(0.3)
	world.save_game()
	var data = JSON.parse_string(FileAccess.get_file_as_string(Discovery.save_path))
	var ex: Dictionary = data.get("extra", {}) if data is Dictionary else {}
	var p := RealmProgress.new()
	p.from_data(ex.get("realms"))
	var st := p.state(&"deep")
	say("  save read back: mark=%s start=%s shrines=%s chests=%d finds=%d devices=%s cleared=%s" % [p.has_mark(&"deep"), st["start"], st["shrines"], st["chests"].size(), st["finds"].size(), st["devices"], st["cleared"]])
	if not (p.has_mark(&"deep") and st["start"] == &"dome_b" and &"valve" in st["devices"] and &"door" in st["devices"] and st["finds"].size() == 4):
		return false
	# out, the other two marks given, to the elder
	rr.leave(true)
	await wait(1.0)
	rr.progress.add_mark(&"sky")
	rr.progress.add_mark(&"city")
	var sd: Story = world.story.story
	sd.talked_elder = true
	sd.horse_given = true
	sd.finale_seen = true
	for pw in [&"root_climb", &"wind_ride", &"water_breath", &"crystal_guard"]:
		player.combat.powers.grant(pw)
	player.place_at(world.village.elder_position() + Vector3(0, 0.3, 2.0))
	await wait(1.0)
	var c0: int = player.combat.inv.coins
	world.story._on_elder()
	var taps := await close_dialogue()
	await wait(0.5)
	var c1: int = player.combat.inv.coins
	say("  elder (marks 3): taps %d, coins +%d, gifted=%s, lights round the pillar %d" % [taps, c1 - c0, rr.progress.gifted, world.village.marks_shown()])
	world.story._on_elder()
	await close_dialogue()
	await wait(0.3)
	say("  elder again: coins +%d" % (player.combat.inv.coins - c1))
	world.save_game()
	return c1 - c0 == 2000 and rr.progress.gifted and player.combat.inv.coins == c1 and world.village.marks_shown() == 3

## --deep-flow=check: on the same save, the deep comes back as left.
func _deep_check() -> bool:
	var rr := _rr()
	var st := rr.state(&"deep")
	await wait(1.5)
	var lp := player.global_position - _o()
	var ok: bool = rr.deep.door_open and rr.deep.pillars.size() > DeepLayout.PILLARS.size() and st["start"] == &"dome_b" \
		and DeepLayout.dome_at(lp) == &"dome_b" and rr.progress.has_mark(&"deep") and rr.progress.gifted and (rr.boss == null or rr.boss.alive()) \
		and rr._chests.has(&"boss") and rr._chests[&"boss"].visible
	say("check: start=%s at %s (dome %s) door=%s pillars=%d mark=%s gifted=%s finds=%d" % [st["start"], _v(lp), DeepLayout.dome_at(lp), rr.deep.door_open, rr.deep.pillars.size(), rr.progress.has_mark(&"deep"), rr.progress.gifted, st["finds"].size()])
	say("CHECK OK" if ok else "CHECK FAILED")
	_finish(0 if ok else 1)
	return ok

# --- monsters chasing over uneven ground ---------------------------------------------------------

## Each case: a monster below (or across) and the hero standing still `dist` away; the monster
## should close in. Prints the gap at the start, its smallest, and the time it took.
func chase_test(where: String) -> void:
	tag = "[chase]"
	god = true
	player.input_enabled = false
	var cases := []
	match where:
		"land":
			cases = _land_cases()
		"sky":
			cases = _sky_cases()
		"city":
			cases = _city_cases()
	var bad := 0
	for c in cases:
		var ok: bool = await _chase(c)
		if not ok:
			bad += 1
	say("%s: %d cases, %d stuck" % [where, cases.size(), bad])
	_finish(0 if bad == 0 else 1)

## [label, monster at, hero at, species, gen?]
func _chase(c: Array) -> bool:
	var label: String = c[0] # a case fails when the monster stops closing in for 3 s (or 30 s pass)
	var m_at: Vector3 = c[1]
	var h_at: Vector3 = c[2]
	player.place_at(h_at)
	world.get_node("CameraRig").global_position = h_at
	await wait(0.5)
	var spec := MonsterDB.spec(c[3], 1)
	spec.notice = 45.0 # it sees the hero from the start
	spec.leash = 80.0
	var m := Monster.create(spec, c[4] if c.size() > 4 else null, m_at, player)
	add_child(m)
	var d0 := m.global_position.distance_to(player.global_position)
	var best := d0
	var t := 0.0
	var reach := -1.0
	var stuck_t := 0.0
	while t < 30.0:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		if not is_instance_valid(m):
			break
		var d := Vector2(m.global_position.x - player.global_position.x, m.global_position.z - player.global_position.z).length()
		if d < best - 0.05:
			best = d
			stuck_t = 0.0
		else:
			stuck_t += dt
		if d < m.spec.attack_range + 0.8 and reach < 0.0:
			reach = t
			break
		if stuck_t > 3.0:
			break
	if is_instance_valid(m) and reach < 0.0 and m.get_slide_collision_count() > 0:
		var col := m.get_slide_collision(m.get_slide_collision_count() - 1)
		var who: Object = col.get_collider()
		say("  wall: %s (%s) normal %s at %s" % [who, (who as Node).get_path() if who is Node else "", _v(col.get_normal()), _v(col.get_position() - m.global_position)])
	var rise := m.global_position.y - m_at.y if is_instance_valid(m) else 0.0
	var ok := reach >= 0.0
	say("%s %s: %s gap %.1f -> %.1f, climbed %.1f of %.1f m, %s" % ["ok   " if ok else "STUCK", label, c[3], d0, best, rise, h_at.y - m_at.y,
		("reached in %.1f s" % reach) if ok else ("stopped at %s, state %d, on_floor=%s, wall=%s, vel %s" % [_v(m.global_position), m.brain.state, m.is_on_floor(), m.is_on_wall(), _v(m.velocity)])])
	if is_instance_valid(m):
		m.queue_free()
	await wait(0.3)
	return ok

## Overworld: the steepest walkable rises (under 40° over every 2 m cell, rising 6 m or more over
## 16 m), the bumpiest ground, and a few steps (one cell of 38〜44°).
func _land_cases() -> Array:
	var gen: TerrainGen = world.gen
	var h := gen.heights()
	var n := TerrainGen.RES
	var cell := TerrainGen.CELL
	var picks := {"slope": [], "step": [], "bumpy": []}
	var taken: Array = []
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for iz in range(20, n - 20, 3):
		for ix in range(20, n - 20, 3):
			var a := h[iz * n + ix]
			if a < TerrainGen.WATER_LEVEL + 1.0:
				continue
			for dv in dirs:
				var steps := 8
				var top := h[(iz + dv.y * steps) * n + ix + dv.x * steps]
				var rise := top - a
				if rise < 4.0:
					continue
				var worst := 0.0
				var ups := 0
				for k in steps:
					var h0 := h[(iz + dv.y * k) * n + ix + dv.x * k]
					var h1 := h[(iz + dv.y * (k + 1)) * n + ix + dv.x * (k + 1)]
					var ang := rad_to_deg(atan2(h1 - h0, cell))
					worst = maxf(worst, absf(ang))
					if ang < -5.0:
						ups += 1
				var kind := ""
				if worst < 38.0 and rise > 6.0:
					kind = "slope"
				elif worst >= 38.0 and worst < 44.0:
					kind = "step"
				elif worst < 44.0 and ups > 0:
					kind = "bumpy"
				if kind == "":
					continue
				var p := Vector3(ix * cell - TerrainGen.HALF_SIZE, a, iz * cell - TerrainGen.HALF_SIZE)
				if taken.any(func(q): return q.distance_to(p) < 60.0):
					continue
				picks[kind].append([rise if kind != "bumpy" else float(ups), p, dv, worst])
	var out := []
	for kind in picks:
		var list: Array = picks[kind]
		list.sort_custom(func(x, y): return x[0] > y[0])
		var k2 := 0
		for e in list:
			if k2 >= 3:
				break
			var p: Vector3 = e[1]
			if taken.any(func(q): return q.distance_to(p) < 60.0):
				continue
			taken.append(p)
			k2 += 1
			var dv: Vector2i = e[2]
			var foot := Vector3(p.x, gen.height_at(p.x, p.z) + 0.4, p.z)
			var hp := p + Vector3(dv.x, 0, dv.y) * cell * 8.0
			hp.y = gen.height_at(hp.x, hp.z) + 0.4
			var sp: StringName = [&"mossling", &"thornback", &"shellcrab"][k2 % 3]
			out.append(["%s %.0fm up, worst %.0f°, at %s" % [kind, hp.y - foot.y, e[3], _v(p)], foot, hp, sp, gen])
	return out

## 天原: the steepest rises of the great land (its own height function).
func _sky_cases() -> Array:
	var o := RealmData.origin(&"sky")
	var out := []
	var cands := []
	for gz in range(-120, 121, 6):
		for gx in range(-120, 121, 6):
			var x := SkyLand.CENTRE.x + gx
			var z := SkyLand.CENTRE.z + gz
			if not SkyLand.contains(x, z, -10.0):
				continue
			for a in 8:
				var dv := Vector2(cos(a * TAU / 8.0), sin(a * TAU / 8.0))
				var x2 := x + dv.x * 14.0
				var z2 := z + dv.y * 14.0
				if not SkyLand.contains(x2, z2, -10.0):
					continue
				var rise := SkyLand.height(x2, z2) - SkyLand.height(x, z)
				cands.append([rise, Vector3(x, SkyLand.height(x, z), z), Vector3(x2, SkyLand.height(x2, z2), z2)])
	cands.sort_custom(func(p, q): return p[0] > q[0])
	var taken := []
	for c in cands:
		if out.size() >= 4:
			break
		if taken.any(func(q): return q.distance_to(c[1]) < 40.0):
			continue
		taken.append(c[1])
		out.append(["天原 rise %.1fm over 14m at %s" % [c[0], _v(c[1])], o + c[1] + Vector3(0, 0.6, 0), o + c[2] + Vector3(0, 0.6, 0), [&"cloudpuff", &"galewing", &"mossling", &"cloudpuff"][out.size()]])
	return out

## 忘却都市: the stair up the root tower, the first bridges of the wind quarter, the rising street.
func _city_cases() -> Array:
	var o := RealmData.origin(&"city")
	for id in [&"P1", &"R1", &"W1"]:
		if not id in _rr().state(&"city")["steles"]:
			_rr().progress.add_to(&"city", "steles", id)
			_rr().city.remember(id, true)
	_rr().spawner.fell_all()
	return [
		["root stair (14 m up)", o + Vector3(8, 2.5, -74.5), o + Vector3(8, 15.0, -97.0), &"nameless"],
		["bridge L->p1", o + Vector3(70, 0.5, 0), o + Vector3(84, 0.5, 4), &"gearwarden"],
		["bridge p1->p2 (down)", o + Vector3(84, 0.5, 4), o + Vector3(100, -1.5, 6), &"nameless"],
		["bridge p2->p3 (down)", o + Vector3(103, -1.5, 5), o + Vector3(119, -3.5, -5), &"gearwarden"],
		["bridge p3->p2 (up)", o + Vector3(119, -3.5, -5), o + Vector3(103, -1.5, 5), &"nameless"],
		["north street (2 m up)", o + Vector3(0, 0.5, -22), o + Vector3(0, 2.5, -62), &"gearwarden"],
		["north street (2 m up)", o + Vector3(0, 0.5, -22), o + Vector3(0, 2.5, -62), &"nameless"],
		["east street", o + Vector3(22, 0.5, 0), o + Vector3(62, 0.5, 0), &"gearwarden"],
		["south street (1 m down)", o + Vector3(0, 0.5, 22), o + Vector3(0, -0.5, 62), &"gearwarden"],
		["wind stair (18 m up)", o + Vector3(84, 0.5, 1.0), o + Vector3(84, 18.5, -28.0), &"nameless"],
	]
