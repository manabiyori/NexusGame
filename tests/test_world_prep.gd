extends TestCase
## 世界づくりを区切る: 別スレッドの計算（WorldPrep）が、これまでの順の計算と同じ世界を返すこと。

func test_prep_in_thread_matches_direct() -> void:
	var gen := TerrainGen.new(GameConfig.NEXUS_SEED)
	var prep := WorldPrep.new(gen, Discovery.all_defs())
	var task := WorkerThreadPool.add_task(prep.run)
	WorkerThreadPool.wait_for_task_completion(task)
	assert_eq(prep.done_steps, WorldPrep.STEPS.size())
	assert_near(prep.progress(), 1.0)
	var r := prep.result
	# これまでの world._ready と同じ順で、同じ関数をそのまま呼ぶ
	var g2 := TerrainGen.new(GameConfig.NEXUS_SEED)
	var walk := Walkability.new(g2)
	var lm := Landmarks.compute(g2, walk)
	assert_eq(r["landmarks"], lm, "目印")
	var ds := DungeonSites.plan(g2, walk, lm.values())
	assert_eq(r["dungeon_sites"], ds, "ダンジョン")
	var rs := RealmSites.plan(g2, walk, lm.values(), ds)
	assert_eq(r["realm_sites"], rs, "領域")
	var spots: Array = lm.values() + [Village.CENTER]
	for s in ds + rs.filter(func(s): return s["kind"] in RealmData.ENABLED):
		spots.append(s["pos"])
	var veg := {}
	for kind in Vegetation.KINDS:
		var pts := Scatter.points(g2, kind, GameConfig.NEXUS_SEED)
		if kind in [&"tree", &"rock"]:
			pts = Vegetation._without_clearings(pts, spots, 26.0)
		veg[kind] = pts
		assert_eq(r["scatter"][kind], pts, "草木 " + kind)
	assert_eq(r["discoveries"], DiscoveryPlacer.place(Discovery.all_defs(), g2, lm, veg, walk), "発見物")
	assert_eq(r["slope"].get_data(), Terrain.slope_image(g2.heights()).get_data(), "地形の傾き")
	assert_eq(r["map_base"].get_data(), MapArt.base_image(g2).get_data(), "地図")

func test_pacer_without_tree_never_waits() -> void:
	var p := Pacer.new(null, 0.0)
	assert_true(not p.due(), "tree なしは待たない（そのまま全部やる）")
	var tree := Engine.get_main_loop() as SceneTree
	var q := Pacer.new(tree, 0.0)
	assert_true(q.due(), "時間を使い切ったら待つ")

func test_loading_text() -> void:
	assert_eq(LoadingScreen.text_for(0.0), "世界をつくっています…　0%")
	assert_eq(LoadingScreen.text_for(0.456), "世界をつくっています…　46%")
	assert_eq(LoadingScreen.text_for(2.0), "世界をつくっています…　100%")

func test_loading_progress_never_goes_back() -> void:
	var l := LoadingScreen.new()
	l.show_progress(0.5, "地形")
	l.show_progress(0.3, "目印")
	assert_near(l.fraction, 0.5)
	l.free()

func test_preload_paths_exist() -> void:
	var paths := (load("res://scripts/world/world.gd") as GDScript).call("preload_paths") as Array
	assert_true(paths.size() >= 20, "地形の模様・シェーダー・目印・人形")
	for p in paths:
		assert_true(ResourceLoader.exists(p), p)

func test_shrink_uses_mipmap_level() -> void:
	var img := Image.create(64, 32, true, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.4, 0.6))
	img.generate_mipmaps()
	var s := Quality.shrink(img, 16)
	assert_eq(s.get_width(), 16)
	assert_eq(s.get_height(), 8)
	assert_true(s.has_mipmaps())
	assert_near(s.get_pixel(3, 3).b, 0.6, 0.01)
	assert_true(Quality.shrink(img, 64) == img, "大きくなければそのまま")
	var plain := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	assert_eq(Quality.shrink(plain, 32).get_width(), 32, "段がなければ縮めて作る")

func test_boot_warms_village_and_hero_looks() -> void:
	var looks: Array = (load("res://scripts/core/boot.gd") as GDScript).call("warm_looks")
	assert_true(looks.size() >= 6, "主人公（男女）と里の人")
	assert_true([&"male", &"elder_robe"] in looks, "長老")
	for lk in looks:
		assert_true(lk[0] in HeroLook.SEXES)
		assert_true(not OutfitDb.parts(lk[0], lk[1]).is_empty())

func test_player_builds_body_at_once_by_default() -> void:
	var p: Player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	assert_true(not p.defer_body, "世界の場面の外（テストなど）ではすぐ作る")
	p.free()

func test_title_builds_its_screen_when_opened() -> void:
	var t := TitleScreen.new()
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(t)
	assert_eq(t.get_child_count(), 0, "起動のときは作らない")
	t._ensure_ui()
	assert_true(t.get_child_count() > 0)
	t.free()
