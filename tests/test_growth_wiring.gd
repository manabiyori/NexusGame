extends TestCase
## Where the studies reach into the rest of the game: map fog, compass, "調べる" reach, building
## costs, gathering, monsters noticing, keys, healing and the loss on falling.

func test_grid_counts_revealed_cells() -> void:
	var g := ExploreGrid.new()
	assert_eq(g.revealed_count(), 0)
	g.reveal(Vector3(0, 0, 0), 40.0)
	assert_true(g.revealed_count() > 50)

func test_exploration_gives_xp_only_for_new_cells() -> void:
	var e := Exploration.new()
	e.studies = Studies.new()
	e._on_moved(Vector3(0, 0, 0))
	var first: float = e.studies.xp[&"explore"]
	assert_near(first, e.grid.revealed_count() * Studies.CELL_XP, 0.0001)
	assert_true(first > 0.0)
	e._on_moved(Vector3(10, 0, 0)) # 10 m on: a few new cells
	var second: float = e.studies.xp[&"explore"]
	assert_true(second > first)
	e._on_moved(Vector3(0, 0, 0)) # back again: nothing new
	assert_near(e.studies.xp[&"explore"], second)
	e.free()

func test_exploration_radius_follows_study() -> void:
	var e := Exploration.new()
	e.studies = Studies.new()
	e.studies.set_level(&"explore", 8)
	e._on_moved(Vector3(0, 0, 0))
	assert_true(e.grid.is_revealed(Vector3(52, 0, 0)), "56 m reach")
	var e2 := Exploration.new()
	e2.studies = Studies.new()
	e2._on_moved(Vector3(0, 0, 0))
	assert_true(not e2.grid.is_revealed(Vector3(52, 0, 0)), "40 m reach")
	e.free()
	e2.free()

func test_loading_the_map_gives_no_xp() -> void:
	var g := ExploreGrid.new()
	g.reveal(Vector3(100, 0, 100), 40.0)
	var e := Exploration.new()
	e.studies = Studies.new()
	e.grid.from_base64(g.to_base64())
	assert_near(e.studies.xp[&"explore"], 0.0)
	assert_eq(e.grid.revealed_count(), g.revealed_count())
	e.free()

func test_exploration_rings() -> void:
	var e := Exploration.new()
	e.studies = Studies.new()
	var got := []
	e.ring_entered.connect(func(t): got.append(t))
	e._on_moved(TerrainGen.SPAWN_POS + Vector3(200, 0, 0))
	assert_eq(got, [2])
	assert_eq(e.studies.max_ring, 2)
	e._on_moved(TerrainGen.SPAWN_POS + Vector3(205, 0, 0))
	e._on_moved(TerrainGen.SPAWN_POS)
	e._on_moved(TerrainGen.SPAWN_POS + Vector3(210, 0, 0))
	assert_eq(got, [2], "only the first time")
	e.free()

func test_compass_far_argument() -> void:
	assert_near(Compass.hint_strength(130.0), 0.5, 0.01, "default unchanged")
	assert_near(Compass.hint_strength(230.0, 260.0), 0.15, 0.01)
	assert_near(Compass.hint_strength(250.0, 200.0), 0.0)

class FakeSvc:
	extends DiscoveryService
	func _init() -> void:
		pass

class FakeThing:
	var def := DiscoveryDef.new()
	var world_pos := Vector3.ZERO
	var radius := Discoverable.RADIUS

func _thing(id: StringName, at: Vector3, r := Discoverable.RADIUS) -> FakeThing:
	var t := FakeThing.new()
	t.def.id = id
	t.world_pos = at
	t.radius = r
	return t

func test_reach_radius_for_examine() -> void:
	var svc := FakeSvc.new()
	var near := _thing(&"a", Vector3(4.0, 0, 0))
	var big := _thing(&"b", Vector3(0, 0, 11.0), Discoverable.LANDMARK_RADIUS)
	assert_eq(InteractionPicker.pick(Vector3.ZERO, [near], svc), null, "3 m by default")
	assert_eq(InteractionPicker.pick(Vector3.ZERO, [near], svc, 4.5), near)
	assert_eq(InteractionPicker.pick(Vector3.ZERO, [big], svc, 4.5), big, "landmarks keep 12 m")
	assert_eq(big.radius, Discoverable.LANDMARK_RADIUS, "radius untouched")
	svc.free()

func test_build_costs_with_thrift() -> void:
	var s := Studies.new()
	s.set_level(&"build", 4)
	assert_eq(BuildCatalog.cost(&"floor", s)[&"wood"], 3)
	assert_eq(BuildCatalog.cost(&"chest", s)[&"wood"], 5)
	assert_eq(BuildCatalog.cost(&"campfire", s), {&"wood": 4, &"stone": 3})
	assert_eq(BuildCatalog.cost(&"wall", s)[&"wood"], 3)
	assert_eq(BuildCatalog.cost(&"floor")[&"wood"], 4, "without studies")
	s.set_level(&"build", 3)
	assert_eq(BuildCatalog.cost(&"floor", s)[&"wood"], 4)

func test_refund_matches_cost_no_gain() -> void:
	var s := Studies.new()
	s.set_level(&"build", 4)
	var inv := Inventory.new()
	inv.add(&"wood", 10)
	for i in 5:
		assert_true(BuildCatalog.can_afford(inv, &"floor", s))
		BuildCatalog.pay(inv, &"floor", s)
		assert_eq(inv.count(&"wood"), 7)
		BuildCatalog.refund(inv, &"floor", s)
		assert_eq(inv.count(&"wood"), 10)
	assert_true(BuildCatalog.cost_text(&"floor", s).contains("3"))

func test_gather_bonus_counts() -> void:
	var s := Studies.new()
	var g := Gathering.new()
	g.setup(PackedVector3Array([Vector3(2, 0, 0)]), PackedVector3Array([Vector3(0, 0, 3)]))
	var r := g.hit(Vector3.ZERO, Vector3(1, 0, 0), 0.0)
	assert_eq(r["count"] + s.gather_bonus(r["item"]), 2)
	s.set_level(&"build", 2)
	assert_eq(r["count"] + s.gather_bonus(r["item"]), 3)
	var rock := g.hit(Vector3.ZERO, Vector3(0, 0, 1), 0.0)
	assert_eq(rock["count"] + s.gather_bonus(rock["item"]), 1)
	s.set_level(&"build", 5)
	assert_eq(rock["count"] + s.gather_bonus(rock["item"]), 2)

func test_monster_notice_scale() -> void:
	var spec := MonsterDB.spec(&"mossling", 1)
	var b := MonsterBrain.new(spec, Vector3.ZERO)
	b.notice_scale = 0.9
	b.update(0.1, Vector3.ZERO, Vector3(11.0, 0, 0), true)
	assert_eq(b.state, MonsterBrain.State.IDLE, "11 m is past 10.8 m")
	b.update(0.1, Vector3.ZERO, Vector3(10.5, 0, 0), true)
	assert_eq(b.state, MonsterBrain.State.CHASE)
	var b2 := MonsterBrain.new(spec, Vector3.ZERO)
	b2.update(0.1, Vector3.ZERO, Vector3(11.0, 0, 0), true)
	assert_eq(b2.state, MonsterBrain.State.CHASE, "default 12 m")

func test_heal_amounts() -> void:
	var s := Studies.new()
	var herb := ItemDB.get_item(&"heal_herb").heal
	var elixir := ItemDB.get_item(&"forest_elixir").heal
	assert_eq(s.heal_amount(herb), 35)
	s.set_level(&"biology", 2)
	assert_eq(s.heal_amount(herb), 40)
	assert_eq(s.heal_amount(elixir), 115)
	s.set_level(&"biology", 6)
	assert_eq(s.heal_amount(herb), 45)
	assert_eq(s.heal_amount(elixir), 130)

func test_death_loss() -> void:
	var s := Studies.new()
	assert_eq(s.death_loss(1000, true, 0.0), 100)
	s.set_level(&"build", 6)
	assert_eq(s.death_loss(1000, true, 0.0), 50)
	assert_eq(s.death_loss(1000, false, 0.0), 100, "no base, no help")
	assert_eq(s.death_loss(1000, true, 0.03), 20, "skill cut after halving")
	assert_eq(s.death_loss(1000, true, 0.2), 0)

func test_base_safe_zones() -> void:
	var s := Studies.new()
	var z := MonsterSpawner.zones_with_base(Vector3(50, 0, 50), s.base_safe_radius())
	assert_eq(z.size(), 2)
	assert_near(z[1][1], 32.0)
	s.set_level(&"build", 3)
	assert_near(MonsterSpawner.zones_with_base(Vector3(50, 0, 50), s.base_safe_radius())[1][1], 40.0)
	assert_eq(MonsterSpawner.zones_with_base(Vector3.INF, 40.0).size(), 1, "no base")

func test_new_keys_registered_and_unique() -> void:
	InputSetup.register()
	assert_eq(InputSetup.ACTIONS["studies"][0], KEY_L)
	assert_eq(InputSetup.ACTIONS["tool_next"][0], KEY_T)
	assert_eq(InputSetup.ACTIONS["tool_use"][0], KEY_G)
	for a in ["studies", "tool_next", "tool_use"]:
		assert_true(InputMap.has_action(a), a)
	var seen := {}
	for a in InputSetup.ACTIONS:
		var k = InputSetup.ACTIONS[a][0]
		var key := str(k)
		assert_true(not seen.has(key), "key used twice: %s and %s" % [a, seen.get(key, "")])
		seen[key] = a

func test_tutorial_mentions_studies() -> void:
	for t in Story.TUTORIAL:
		if t["id"] == &"menus":
			assert_true(t["text"].contains("［L］学問"))
