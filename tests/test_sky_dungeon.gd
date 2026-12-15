extends TestCase
## 風鳴りの空殿 (the big dungeon under 天原), its guardian 天蓋の石竜, the power 雲踏み and the
## cloud steps, and how they reach the chronicle, the journey and old saves.

func test_sky_site_is_a_big_dungeon_off_the_map() -> void:
	var s := DungeonSites.sky_site()
	assert_eq(s["id"], DungeonSites.SKY_ID)
	assert_true(s["big"])
	assert_eq(s["realm"], &"sky")
	assert_eq(s["name"], "風鳴りの空殿")
	assert_true(DungeonFloor.THEMES.has(s["biome"]))
	assert_true(DungeonRun.SPECIES.has(s["biome"]))
	for sp in DungeonRun.SPECIES[s["biome"]]:
		assert_true(MonsterDB.BASE.has(sp))
	for b in DungeonSites.BIG:
		assert_true(b[1] != s["id"] and b[2] != s["name"])
	# far from the other dungeons and the realms
	assert_true(s["origin"].x > DungeonRun.ORIGIN.x + DungeonRun.SITE_GAP * 9.0)
	for k in RealmData.KINDS:
		assert_true(s["origin"].distance_to(RealmData.origin(k)) > 3000.0)
	var l := DungeonLayout.generate(s["seed"], 9, 3)
	assert_eq(l.floors.size(), 3)
	assert_true(l.find(2, &"goal") >= 0)
	assert_true(l.find(0, &"stairs") >= 0 and l.find(1, &"stairs") >= 0)

func test_the_guardian() -> void:
	var d := BossDB.get_boss(DungeonSites.SKY_ID)
	assert_eq(d["name"], "天蓋の石竜")
	assert_eq(d["power"], &"cloud_step")
	assert_true(ItemDB.has(d["gear"]))
	assert_true(d["name"] != BossDB.get_boss(&"realm_sky")["name"])
	var v := BossVisuals.build(d["id"])
	for k in ["body", "head", "wings", "tail", "light"]:
		assert_true(v["parts"].has(k), k)
	v["root"].free()
	var b := Boss.create(DungeonSites.SKY_ID, Vector3.ZERO, null)
	assert_eq(b.display_name(), "天蓋の石竜")
	b.free()
	var dfn := func(id): return ItemDB.get_item(id).defense
	assert_true(dfn.call(d["gear"]) > dfn.call(&"cloudcotton_cloak") and dfn.call(d["gear"]) < dfn.call(&"windward_garb"))

func test_cloud_step_is_a_fifth_power() -> void:
	var p := Powers.new()
	for id in Powers.CORE:
		p.grant(id)
	assert_eq(p.count(), 4)
	p.grant(&"cloud_step")
	assert_eq(p.count(), 4, "the four of the story stay four")
	assert_true(p.has(&"cloud_step"))
	assert_eq(Powers.NAMES[&"cloud_step"], "雲踏み")
	var q := Powers.new()
	q.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	assert_true(q.has(&"cloud_step"))
	var old := Powers.new()
	old.from_dict({"wind_ride": true})
	assert_true(not old.has(&"cloud_step"))
	var r := Powers.new()
	r.grant(&"cloud_step")
	assert_true(String(RealmRules.can_enter(&"city", r, null)["reason"]).contains("四つ"))

func test_cloud_step_in_the_air() -> void:
	assert_true(not Player.cloud_step_ready(false, true, 1, false), "needs the power")
	assert_true(not Player.cloud_step_ready(true, true, 0, false), "the double jump first")
	assert_true(Player.cloud_step_ready(true, true, 1, false))
	assert_true(not Player.cloud_step_ready(true, true, 1, true), "once until the ground")
	assert_true(Player.cloud_step_ready(true, false, 0, false), "alone it is the second jump")

func test_cloud_steps_hold_then_thin() -> void:
	var c := {"hold": 0.0, "off": 0.0}
	assert_true(not SkyRealm.step_solid(c, false), "nothing without 雲踏み")
	assert_true(SkyRealm.step_solid(c, true))
	var t := 0.0
	while SkyRealm.step_solid(c, true) and t < 10.0:
		SkyRealm.step_tick(c, true, true, 0.1)
		t += 0.1
	assert_near(t, SkyLayout.CLOUD_HOLD, 0.15)
	SkyRealm.step_tick(c, false, true, SkyLayout.CLOUD_BACK + 0.1)
	assert_true(SkyRealm.step_solid(c, true), "whole again")
	SkyRealm.step_tick(c, true, false, 5.0)
	assert_near(c["hold"], 0.0, 0.001, "without the power it never thins")

func test_chronicle_and_saves() -> void:
	assert_eq(HistoryText.body({"kind": "milestone", "data": {"what": "boss", "id": "big_sky"}}), "風鳴りの空殿の主を倒した")
	assert_eq(HistoryText.body({"kind": "milestone", "data": {"what": "realm_land", "id": "sky"}}), "雲の上の大地『天原』に降り立った")
	var st := Studies.new()
	assert_true(st.on_dungeon_entered(DungeonSites.SKY_ID))
	assert_true(st.on_boss_first(DungeonSites.SKY_ID))
	var st2 := Studies.new()
	st2.from_dict(st.to_dict())
	assert_true(DungeonSites.SKY_ID in st2.entered)
	assert_eq(Studies.fragment_for_chest(DungeonSites.sky_site()), &"")
	var a := RealmProgress.new()
	a.first(&"land_first")
	a.first(&"cloud_hint")
	var b := RealmProgress.new()
	b.from_data(JSON.parse_string(JSON.stringify(a.to_data())))
	assert_true(&"land_first" in b.seen and &"cloud_hint" in b.seen)

func test_dungeon_loot_and_story_keep_working() -> void:
	var loot := DungeonLoot.roll(DungeonSites.sky_site(), true, 7)
	assert_true(loot["coins"] >= 45 * 5)
	for id in loot["items"]:
		assert_true(ItemDB.has(id))
	assert_eq(Story.next_site({}), &"big_forest")
	var s := Story.new()
	s.talked_elder = true
	s.horse_given = true
	assert_eq(s.objective(2), "大ダンジョンの主を倒し、力を集める（2/4）")

## The stairs of each upper floor open only with the guards down and both wind stones rung.
func test_wind_stones_open_the_stairs() -> void:
	assert_eq(DungeonRun.STONES_PER_FLOOR, 2)
	assert_true(not DungeonRun.seal_opens(true, 2))
	assert_true(not DungeonRun.seal_opens(true, 1), "one stone is not enough")
	assert_true(not DungeonRun.seal_opens(false, 0), "the guards first")
	assert_true(DungeonRun.seal_opens(true, 0))

## The reward survives a save: the power, the mantle and the win.
func test_reward_is_saved() -> void:
	var p := Powers.new()
	p.grant(&"cloud_step")
	var p2 := Powers.new()
	p2.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	assert_true(p2.has(&"cloud_step"))
	var inv := Inventory.new()
	inv.add(BossDB.get_boss(DungeonSites.SKY_ID)["gear"])
	var inv2 := Inventory.new()
	inv2.from_dict(JSON.parse_string(JSON.stringify(inv.to_dict())))
	assert_eq(inv2.count(&"wyrmstone_mantle"), 1)
	var run := DungeonRun.new()
	run.progress[DungeonSites.SKY_ID] = {"found": true, "chests": ["2:3"], "cleared": true, "boss_kills": 1}
	var run2 := DungeonRun.new()
	run2.from_data(JSON.parse_string(JSON.stringify(run.to_data())))
	assert_true(run2.progress[DungeonSites.SKY_ID]["cleared"])
	assert_eq(run2.progress[DungeonSites.SKY_ID]["boss_kills"], 1)
	run.free()
	run2.free()

## 風鳴りの空殿 is not a cave: windows, skylights and unseen glass; the guardian's hall is open.
func test_sky_halls() -> void:
	var lay := DungeonLayout.generate(DungeonSites.sky_site()["seed"], 9, 3)
	var f := DungeonFloor.new()
	f.build(lay, 2, &"sky", 45077)
	assert_true(f.is_sky())
	var glass: StaticBody3D = f.get_node("Glass")
	assert_eq(glass.collision_layer, DungeonFloor.GLASS_LAYER)
	assert_true(glass.get_child_count() > 10, "windows and skylights are closed by glass")
	assert_true(f.get_node("CloudSea") != null)
	assert_true((f.get_node("Columns") as MultiMeshInstance3D).multimesh.instance_count >= 4 * f.room_count())
	var goal := lay.find(2, &"goal")
	assert_true(goal >= 0 and f.open_air(goal))
	var c := f.room_center(goal)
	for cs in f.find_children("*", "CollisionShape3D", true, false): # nothing solid over the open hall
		var p: Vector3 = (cs as CollisionShape3D).position
		if cs.get_parent() == glass:
			continue
		var over := absf(p.x - c.x) < 5.0 and absf(p.z - c.z) < 5.0 and p.y > DungeonFloor.HEIGHT - 0.5
		assert_true(not over, "a roof over the guardian's hall at %s" % p)
	assert_true(not f.open_air(lay.find(2, &"entry")))
	f.free()

func test_land_islands_are_named() -> void:
	assert_eq(SkyLayout.zone_name(&"w1"), "天原・綿雲の小島")
	assert_eq(SkyLayout.zone_name(&"w2"), "天原・雲隠れの島")
	assert_eq(SkyLayout.zone_name(SkyLand.ID), "天原")
	assert_true(not SkyLayout.zone_name(&"a1").begins_with("天原"))
