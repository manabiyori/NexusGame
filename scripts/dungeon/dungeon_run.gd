class_name DungeonRun
extends Node3D
## Dungeons in the world: the entrances on the map, going in and out, and what is inside
## (monsters per room, chests, stairs). Interiors are built one floor at a time far east of the
## map, so the overworld never has to be unloaded. Progress lives in Discovery.extra["dungeons"]:
## {site_id: {"found": bool, "chests": ["floor:room", ...], "cleared": bool, "boss_kills": int}}.

signal entered(site: Dictionary)
signal left(site: Dictionary)
signal power_gained(id: StringName)
signal goal_reached(site: Dictionary)
signal fragment_found(id: StringName) ## an inscription fragment in a deepest chest (first opening)

const ORIGIN := Vector3(3000.0, 0.0, 0.0)
const SITE_GAP := 400.0
const FOUND_RADIUS := 35.0 ## before 探索 Lv4 (Studies.dungeon_found_radius)
const STONES_PER_FLOOR := 2 ## 風鳴りの空殿's wind stones on each floor but the last
const MIDBOSS_NAME := "空殿の番人"
## The big dungeons whose gates stand in a realm: the middle floor's keeper and the floor's
## puzzle (sky: wind stones to ring; city: thread lamps to light).
const REALM_DUNGEON := {
	&"sky": {"keeper": &"galewing", "keeper_name": MIDBOSS_NAME, "act": "風の石を鳴らす", "thing": "風の石",
		"wait": "黙っている", "done_one": "風の石が鳴った", "done_all": "すべての風の石が鳴った。どこかで封印がほどける音がする",
		"col": Color(0.75, 0.92, 1.0)},
	&"city": {"keeper": &"gearwarden", "keeper_name": "地下の番人", "act": "糸の灯をともす", "thing": "糸の灯",
		"wait": "消えている", "done_one": "糸の灯がともった", "done_all": "すべての糸の灯がともった。どこかで綴じ糸がほどける音がする",
		"col": Color(1.0, 0.85, 0.55)},
	&"deep": {"keeper": &"lanternjaw", "keeper_name": "塔の番人", "act": "水の弁を開く", "thing": "水の弁",
		"wait": "閉じている", "done_one": "水の弁が開き、泡が噴き出した", "done_all": "すべての弁が開いた。上の階から、水の引く音がする",
		"col": Color(0.55, 0.92, 1.0)},
}
## The guardian's hall in the sky dungeon is open: the camera stands this much further back.
const BOSS_CAM_EXTRA := 4.0
## Species that roam each area's dungeons (new dungeon dwellers join in stage 4).
const SPECIES := {
	&"forest": [&"mossling", &"thornback", &"sporelamp", &"duskwing"],
	&"meadow": [&"thornback", &"duskwing", &"mossling", &"duskwing"],
	&"riverbank": [&"shellcrab", &"sporelamp", &"wisp", &"shellcrab"],
	&"highland": [&"wisp", &"shellcrab", &"duskwing", &"wisp"],
	&"sky": [&"galewing", &"cloudpuff", &"isletortoise", &"galewing"],
	&"city": [&"nameless", &"gearwarden", &"nameless", &"nameless"],
	&"deep": [&"needlefin", &"whorlshell", &"lanternjaw", &"needlefin"],
}

var world: Node3D
var gen: TerrainGen
var player: Player
var sites: Array = []
var progress := {}
var current: Dictionary = {}
var floor_node: DungeonFloor
var floor_index := 0
var layout: DungeonLayout
var _return_pos := Vector3.ZERO
var _entrances := {} ## id -> DungeonEntrance
var _content: Node3D
var boss: Boss ## the guardian of the current big dungeon's last floor, while it lives
var _check_t := 0.0
var _stones_left := 0 ## 風鳴りの空殿: wind stones still silent on this floor (the stairs wait for them)
var _seal_check: Callable

## p_sites: 前もって DungeonSites.plan した結果（null ならここで計算する）
func setup(p_world: Node3D, p_gen: TerrainGen, p_player: Player, walk: Walkability, avoid: Array, p_sites = null, pacer: Pacer = null) -> void:
	world = p_world
	gen = p_gen
	player = p_player
	sites = p_sites if p_sites is Array else DungeonSites.plan(gen, walk, avoid)
	if OS.is_debug_build():
		print("[dungeons] ", ", ".join(sites.map(func(s): return "%s(%d,%.1f,%d)" % [s["id"], s["pos"].x, s["pos"].y, s["pos"].z])))
	for s in sites:
		var e := DungeonEntrance.new()
		e.name = "Entrance_" + String(s["id"])
		add_child(e)
		e.build(s, gen, _try_enter.bind(s))
		_entrances[s["id"]] = e
		if pacer and pacer.due():
			await pacer.wait()

func in_dungeon() -> bool:
	return not current.is_empty()

func state(id: StringName) -> Dictionary:
	if not progress.has(id):
		progress[id] = {"found": false, "chests": [], "cleared": false, "boss_kills": 0}
	return progress[id]

func to_data() -> Dictionary:
	var d := {}
	for id in progress:
		d[String(id)] = progress[id]
	return d

func from_data(d: Dictionary) -> void:
	progress.clear()
	for k in d:
		var v = d[k]
		if v is Dictionary:
			var st := state(StringName(k))
			st["found"] = v.get("found", false) == true
			st["cleared"] = v.get("cleared", false) == true
			st["boss_kills"] = int(v.get("boss_kills", 0)) if v.get("boss_kills", 0) is float or v.get("boss_kills", 0) is int else 0
			var ch = v.get("chests", [])
			st["chests"] = ch.filter(func(x): return x is String) if ch is Array else []

## Overworld position to put the player back at when leaving (or saving inside).
func outside_pos() -> Vector3:
	return _return_pos

func site(id: StringName) -> Dictionary:
	for s in sites:
		if s["id"] == id:
			return s
	return DungeonSites.realm_site(id)

## The realm whose big dungeon this is (&"" for the map's dungeons).
func realm_of() -> StringName:
	return current.get("realm", &"")

## True inside the sky dungeon (its way out leads back into 浮遊大陸).
func in_sky() -> bool:
	return current.get("realm", &"") == &"sky"

## 4-5: through the gate in the old city of 天原; `back` is where to stand in the realm after.

## Map markers for entrances the player has found: [pos, name, color].
func map_places() -> Array:
	var out := []
	for s in sites:
		if state(s["id"])["found"]:
			var col := Color(0.95, 0.45, 0.35) if s["big"] else Color(0.8, 0.7, 0.95)
			if state(s["id"])["cleared"]:
				col = Color(0.6, 0.6, 0.6)
			out.append([s["pos"], s["name"], col])
	return out

func _process(delta: float) -> void:
	_check_t += delta
	if _check_t < 0.5 or in_dungeon():
		return
	_check_t = 0.0
	var r := player.combat.studies.dungeon_found_radius()
	for s in sites:
		var st := state(s["id"])
		if not st["found"] and Vector2(player.global_position.x - s["pos"].x, player.global_position.z - s["pos"].z).length() < r:
			mark_found(s["id"])

## The player found an entrance (walking near it, or through the far-seeing tube): on the map, 探索 +10.
func mark_found(id: StringName, quiet := false) -> void:
	var st := state(id)
	if st["found"]:
		return
	st["found"] = true
	player.combat.studies.on_dungeon_found()
	if not quiet:
		_toast("%s を見つけた（地図に記した）" % site(id).get("name", "?"))

func _try_enter(s: Dictionary) -> void:
	var need: StringName = s["needs"]
	if need != &"" and not Powers.has_power(player, need):
		_toast("%sの力が無ければ入れない" % Powers.NAMES.get(need, "特別な"))
		return
	enter(s)

func enter_sky(back: Vector3) -> void:
	if in_dungeon():
		return
	var s := DungeonSites.sky_site()
	_return_pos = back
	_fade(s["name"], "（1階）", func(): _go_in(s, 0))

## 4-6: down the stairs in the dry canal of 忘却都市; `back` is where to stand in the realm after.
func enter_city(back: Vector3) -> void:
	if in_dungeon():
		return
	var s := DungeonSites.city_site()
	_return_pos = back
	_fade(s["name"], "（1階）", func(): _go_in(s, 0))

## 4-7: through the gate at the foot of the sunken tower in 青の回廊; `back` is where to stand in
## the realm after.
func enter_deep(back: Vector3) -> void:
	if in_dungeon():
		return
	var s := DungeonSites.deep_site()
	_return_pos = back
	_fade(s["name"], "（1階）", func(): _go_in(s, 0))

func enter(s: Dictionary, f := 0) -> void:
	var e: DungeonEntrance = _entrances.get(s["id"])
	if e:
		_return_pos = e.return_point()
	_fade(s["name"], "（%d階）" % (f + 1) if s["big"] else "", func(): _go_in(s, f))

func _go_in(s: Dictionary, f: int) -> void:
	current = s
	state(s["id"])["found"] = true
	player.combat.studies.on_dungeon_entered(s["id"])
	if s.get("realm", &"") != &"" and world.realms:
		world.realms.suspend(true)
	layout = DungeonLayout.generate(s["seed"], 9 if s["big"] else 6, 3 if s["big"] else 1)
	player.in_dungeon = true
	if not in_sky(): # 風鳴りの空殿 stands in the open sky: it keeps the daylight and the sky
		world.env.set_underground(true, DungeonFloor.THEMES.get(_theme(), DungeonFloor.THEMES[&"stone"])[3].lerp(Color(0.55, 0.6, 0.7), 0.5) * 0.6)
	world.monsters.process_mode = Node.PROCESS_MODE_DISABLED
	world.monsters.visible = false
	_build_floor(f)
	entered.emit(s)

func _theme() -> StringName:
	return current["biome"] if current.get("big", false) else &"stone"

func _site_origin() -> Vector3:
	if current.has("origin"):
		return current["origin"]
	return ORIGIN + Vector3(SITE_GAP * sites.find(current), 0, 0)

func _build_floor(f: int) -> void:
	if floor_node:
		floor_node.queue_free()
	if _content:
		_content.queue_free()
	floor_index = f
	floor_node = DungeonFloor.new()
	floor_node.name = "DungeonFloor"
	add_child(floor_node)
	floor_node.global_position = _site_origin()
	floor_node.build(layout, f, _theme(), current["seed"])
	_content = Node3D.new()
	_content.name = "DungeonContent"
	add_child(_content)
	var rng := RandomNumberGenerator.new()
	rng.seed = current["seed"] * 31 + f
	var stone_rooms := _stone_rooms(f)
	_stones_left = stone_rooms.size()
	for i in floor_node.room_count():
		var c := floor_node.room_center(i) + floor_node.global_position
		match floor_node.kind(i):
			&"start", &"entry":
				player.place_at(c + Vector3(0, 0.3, 3.0))
				player.face(PI)
				_portal(c + Vector3(0, 0, -2.0), "外へ出る", leave, Color(0.6, 0.85, 1.0))
			&"stairs":
				_stairs(c, i, rng)
			&"treasure":
				_chest(c, i, false)
				_monsters(c, rng, 1)
			&"goal":
				_goal(c, i, rng)
			_:
				_monsters(c, rng, rng.randi_range(1, 3))
				if i in stone_rooms:
					_wind_stone(c + Vector3(-5.0, 0, -5.0))
	world.get_node("CameraRig").global_position = player.global_position

func _monsters(c: Vector3, rng: RandomNumberGenerator, n: int, boost := 0, only := &"", title := "") -> Array:
	var out := []
	var pool: Array = SPECIES.get(current["biome"], SPECIES[&"forest"])
	for k in n:
		var id: StringName = only if only != &"" else pool[rng.randi_range(0, pool.size() - 1)]
		var spec := MonsterDB.spec(id, current["tier"] + boost)
		if boost > 0:
			spec.name = title if title != "" else "主の" + spec.name
			spec.hp = roundi(spec.hp * 2.5)
			spec.xp = roundi(spec.xp * 3.0)
		var at := c + Vector3(rng.randf_range(-4.5, 4.5), 0.3, rng.randf_range(-4.5, 4.5))
		var m := Monster.create(spec, null, at, player)
		_content.add_child(m)
		if boost > 0:
			m.scale = Vector3.ONE * (1.9 if title != "" else 1.6)
		out.append(m)
	return out

## Stairs down, sealed until the room's guardians fall.
func _stairs(c: Vector3, i: int, rng: RandomNumberGenerator) -> void:
	var guards := []
	if realm_of() != &"" and floor_index == 1: # the middle floor's stairs: the keeper and one more
		var rd: Dictionary = REALM_DUNGEON[realm_of()]
		guards = _monsters(c, rng, 1, 1, rd["keeper"], rd["keeper_name"]) + _monsters(c, rng, 1)
		guards[0].killed.connect(func(_m): world.combat_hud.banner(rd["keeper_name"], "番人が倒れ、階段の封印がゆるんだ", rd["col"], 3.0))
	else:
		guards = _monsters(c, rng, 2)
	var seal := _portal(c, "下の階へ", func(): _fade(current["name"], "（%d階）" % (floor_index + 2), func(): _build_floor(floor_index + 1)), Color(1.0, 0.75, 0.4))
	seal.visible = false
	var check := func():
		var down: bool = guards.all(func(m): return not is_instance_valid(m) or not m.alive())
		if down:
			if not seal_opens(down, _stones_left):
				var rd2: Dictionary = REALM_DUNGEON.get(realm_of(), REALM_DUNGEON[&"sky"])
				_toast("封印はまだ解けない：%sがあと %d つ%s" % [rd2["thing"], _stones_left, rd2["wait"]])
			elif not seal.visible:
				seal.visible = true
				_toast("封印が解けた。下へ続く階段が現れた")
	for m in guards:
		m.killed.connect(func(_m): check.call())
	if guards.is_empty():
		seal.visible = true
	_seal_check = check

## The stairs' seal opens once the guards are down and every wind stone on the floor rang.
static func seal_opens(guards_down: bool, stones_left: int) -> bool:
	return guards_down and stones_left <= 0

## 風鳴りの空殿 (4-5): on each floor but the last, the two plain rooms farthest from the way in hold
## a wind stone; the stairs open only once both are rung and the guards have fallen.
func _stone_rooms(f: int) -> Array:
	if realm_of() == &"" or f >= layout.floors.size() - 1:
		return []
	var plain := []
	for i in floor_node.room_count():
		if floor_node.kind(i) == &"room":
			plain.append(i)
	plain.sort_custom(func(a, b): return floor_node.room_center(a).length() > floor_node.room_center(b).length())
	return plain.slice(0, STONES_PER_FLOOR)

func _wind_stone(at: Vector3) -> void:
	var rd: Dictionary = REALM_DUNGEON[realm_of()]
	var city := realm_of() == &"city"
	var deep := realm_of() == &"deep"
	var d := CityParts.thread_lamp() if city else (DeepParts.valve() if deep else SkyParts.wind_stone())
	var n: Node3D = d["root"]
	n.position = at
	_content.add_child(n)
	var inter := Interactable.make(rd["act"], 2.6, func(): pass)
	inter.on_use = func():
		if not is_instance_valid(inter):
			return
		if city:
			CityParts.light_lamp(d)
		elif deep:
			DeepParts.open_valve(d)
		else:
			SkyParts.ring_stone(d)
		inter.queue_free()
		_stones_left = maxi(_stones_left - 1, 0)
		Burst.spawn(world, at + Vector3.UP * 2.0, rd["col"], 26)
		_toast("%s（あと %d）" % [rd["done_one"], _stones_left] if _stones_left > 0 else rd["done_all"])
		if _stones_left <= 0 and _seal_check.is_valid():
			_seal_check.call()
	inter.position = Vector3(0, 1.0, 0)
	n.add_child(inter)

func _goal(c: Vector3, i: int, rng: RandomNumberGenerator) -> void:
	if current["big"]:
		var prize := _chest(c + Vector3(0, 0, -6.0), i, true)
		var opened: bool = "%d:%d" % [floor_index, i] in state(current["id"])["chests"]
		if prize and not opened:
			prize.visible = false
		boss = Boss.create(current["id"], c + Vector3(0, 0.3, -1.5), player)
		_content.add_child(boss)
		boss.awakened.connect(_on_boss_awake)
		boss.enraged.connect(func(b): _toast("%sが怒り狂った！" % b.display_name()))
		boss.killed.connect(func(b): _on_boss_killed(b, prize))
		goal_reached.emit(current)
		return
	var guards := _monsters(c, rng, 1, 1)
	var chest := _chest(c + Vector3(0, 0, -3.0), i, true)
	if not guards.is_empty() and chest:
		chest.visible = false
		guards[0].killed.connect(func(_m):
			chest.visible = true
			_toast("主を倒した！ 宝箱が現れた"))

func _on_boss_awake(b: Boss) -> void:
	if in_sky():
		world.get_node("CameraRig").extra = BOSS_CAM_EXTRA
	world.combat_hud.show_boss(b)
	world.combat_hud.banner(b.display_name(), "%sの主が目を覚ました" % current["name"], b.data["color"].lerp(Color.WHITE, 0.4), 1.6)

## First win: the power and the boss's gear. Every win: xp and coins (granted by the boss).
func _on_boss_killed(b: Boss, prize: Node3D) -> void:
	world.get_node("CameraRig").extra = 0.0
	var st := state(current["id"])
	st["boss_kills"] = int(st.get("boss_kills", 0)) + 1
	st["cleared"] = true
	if prize:
		prize.visible = true
	var c2: PlayerCombat = player.combat
	var d := b.data
	var pw: StringName = d["power"]
	if pw == &"": # 忘れ路の地下・沈み灯の塔: no power, its gear the first time
		if int(st["boss_kills"]) == 1:
			c2.studies.on_boss_first(current["id"])
			c2.inv.add(d["gear"])
			world.combat_hud.banner("%sを倒した" % d["name"], "%sの最奥の封がほどけた\n%s を手に入れた" % [current["name"], ItemDB.get_item(d["gear"]).name], d["color"].lerp(Color.WHITE, 0.3), 5.5)
			History.add_milestone("boss", String(current["id"]))
		else:
			_toast("%sを再び倒した" % b.display_name())
	elif not c2.powers.has(pw):
		c2.studies.on_boss_first(current["id"])
		c2.powers.grant(pw)
		c2.inv.add(d["gear"])
		var gear_name := ItemDB.get_item(d["gear"]).name
		world.combat_hud.banner("力を授かった：%s" % Powers.NAMES[pw], "%s\n%s を手に入れた" % [Powers.DESCS[pw], gear_name], d["color"].lerp(Color.WHITE, 0.3), 5.5)
		if c2.powers.count() == Powers.CORE.size() and c2.inv.count(BossDB.ALL_FOUR_GEAR) == 0 and c2.inv.armor != BossDB.ALL_FOUR_GEAR:
			c2.inv.add(BossDB.ALL_FOUR_GEAR)
			get_tree().create_timer(7.0).timeout.connect(func():
				world.combat_hud.banner("四つの力がそろった", "風見の柱に力が満ちていく…\n%s を手に入れた" % ItemDB.get_item(BossDB.ALL_FOUR_GEAR).name, Color(1.0, 0.9, 0.55), 5.5))
		power_gained.emit(pw)
	else:
		_toast("%sを再び倒した" % b.display_name())
	world.save_game()

func _chest(at: Vector3, room: int, big: bool) -> Node3D:
	var key := "%d:%d" % [floor_index, room]
	var opened: bool = key in state(current["id"])["chests"]
	var chest := DungeonProps.chest(big, opened)
	chest.position = at
	_content.add_child(chest)
	if not opened:
		var inter := Interactable.make("宝箱を開ける", 2.4, func(): _open_chest(chest, key, big))
		chest.add_child(inter)
	return chest

func _open_chest(chest: Node3D, key: String, big: bool) -> void:
	if not chest.visible:
		return
	var st := state(current["id"])
	if key in st["chests"]:
		return
	st["chests"].append(key)
	DungeonProps.open_chest(chest)
	for c in chest.get_children():
		if c is Interactable:
			c.queue_free()
	var loot := DungeonLoot.roll(current, big, hash(key) + current["seed"])
	var c2: PlayerCombat = player.combat
	loot["coins"] = roundi(loot["coins"] * c2.studies.chest_coin_mult()) # 宝箱の鑑定 (考古学)
	c2.studies.on_chest(big)
	c2.inv.coins += loot["coins"]
	for id in loot["items"]:
		c2.inv.add(id)
	c2.inv.changed.emit()
	var names: Array[String] = []
	for id in loot["items"]:
		names.append(ItemDB.get_item(id).name)
	_toast("宝箱：%d 晶貨%s" % [loot["coins"], ("　" + "、".join(names)) if not names.is_empty() else ""])
	if big and not current["big"]:
		st["cleared"] = true
	Burst.spawn(world, chest.global_position + Vector3.UP, Color(1.0, 0.85, 0.4), 30)
	if big: # only reached the first time this chest opens
		var frag := Studies.fragment_for_chest(current)
		if frag != &"":
			fragment_found.emit(frag)
	world.save_game()

func _portal(at: Vector3, label: String, cb: Callable, col: Color) -> Node3D:
	var p := DungeonProps.portal(col)
	p.position = at
	_content.add_child(p)
	p.add_child(Interactable.make(label, 2.4, func(): if p.visible: cb.call()))
	return p

## Dev: stand in the first room of `kind` on this floor (goal, stairs, treasure).
func warp(kind: StringName) -> void:
	if floor_node == null:
		return
	for i in floor_node.room_count():
		if floor_node.kind(i) == kind:
			player.place_at(floor_node.room_center(i) + floor_node.global_position + Vector3(0, 0.3, 5.5))
			world.get_node("CameraRig").global_position = player.global_position
			return

## Dev: jump to the last floor and stand at the edge of the boss's hall.
func dev_boss() -> void:
	if not in_dungeon(): # (the sky dungeon is entered later, from its realm)
		get_tree().create_timer(2.0).timeout.connect(dev_boss)
		return
	_build_floor(layout.floors.size() - 1)
	warp(&"goal")
	player.global_position += Vector3(0, 0, 1.0)

## Dev: kill this floor's monsters, take the stairs, then walk out — printing each step.
func dev_flow() -> void:
	if not in_dungeon(): # (the sky dungeon is entered later, from its realm)
		get_tree().create_timer(2.0).timeout.connect(dev_flow)
		return
	for m in _content.get_children():
		if m is Monster and m.alive():
			m.take_hit(99999, m.global_position + Vector3.FORWARD)
	await get_tree().create_timer(1.0).timeout
	var open := _content.get_children().filter(func(n): return n is Node3D and n.visible and n.get_child_count() > 0 and n.get_children().any(func(k): return k is Interactable and k.action == "下の階へ"))
	print("[flow] floor=%d stairs_open=%d" % [floor_index, open.size()])
	if realm_of() != &"": # the wind stones / thread lamps: use each, then look at the stairs again
		print("[flow] stones_left=%d" % _stones_left)
		for n in _content.find_children("*", "Interactable", true, false):
			if (n as Interactable).action == REALM_DUNGEON[realm_of()]["act"]:
				(n as Interactable).on_use.call()
		await get_tree().create_timer(0.5).timeout
		var open2 := _content.get_children().filter(func(n): return n is Node3D and n.visible and n.get_children().any(func(k): return k is Interactable and k.action == "下の階へ"))
		print("[flow] stones_left=%d stairs_open=%d" % [_stones_left, open2.size()])
	_build_floor(floor_index + 1)
	await get_tree().create_timer(1.0).timeout
	print("[flow] floor=%d rooms=%d player=%s" % [floor_index, floor_node.room_count(), player.global_position])
	leave(true)
	await get_tree().create_timer(0.5).timeout
	print("[flow] in_dungeon=%s player=%s" % [player.in_dungeon, player.global_position])

## Back to the entrance (walking out, a return feather, or falling in battle).
func leave(instant := false) -> void:
	if not in_dungeon():
		return
	var s := current
	var out := func():
		_teardown()
		player.place_at(_return_pos)
		world.get_node("CameraRig").global_position = player.global_position
		left.emit(s)
	if instant:
		out.call()
	else:
		_fade("外へ", "", out)

func _teardown() -> void:
	var sky := realm_of() != &""
	current = {}
	boss = null
	world.combat_hud.hide_boss()
	world.get_node("CameraRig").extra = 0.0
	if floor_node:
		floor_node.queue_free()
		floor_node = null
	if _content:
		_content.queue_free()
		_content = null
	world.env.set_underground(false)
	if sky and world.realms and world.realms.in_realm(): # back into its realm: the realm wakes, the map stays asleep
		world.realms.suspend(false)
		return
	player.in_dungeon = false
	world.monsters.process_mode = Node.PROCESS_MODE_INHERIT
	world.monsters.visible = true

func _fade(title: String, sub: String, mid: Callable) -> void:
	world.combat_hud.show_fade(title, sub, mid, 0.6)

func _toast(t: String) -> void:
	world.combat_hud.toast(t)
