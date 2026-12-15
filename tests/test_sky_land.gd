extends TestCase
## 天原 (the great land of 浮遊大陸) and the way to it: its size, its rim points, the islands
## around it, its camps, chests and finds, and the places only 雲踏み reaches.

func test_land_is_big_and_rises() -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in SkyLand.outline(144):
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	var span := maxf(hi.x - lo.x, hi.y - lo.y)
	assert_true(span >= 250.0 and span <= 350.0, "span %.0f" % span)
	var top := -INF
	for x in range(-150, 110, 6):
		for z in range(25, 330, 6):
			if SkyLand.contains(x, z):
				top = maxf(top, SkyLand.height(x, z))
	assert_true(top - SkyLand.CENTRE.y > 15.0, "a real hill (%.1f)" % top)
	assert_true(SkyLand.height(SkyLand.CENTRE.x, SkyLand.CENTRE.z) > SkyLand.CENTRE.y - 1.0)

func test_four_parts() -> void:
	var names := {}
	for a in SkyLand.AREAS:
		var p := SkyLand.rel(a["at"])
		assert_eq(SkyLand.area_at(p.x, p.z), a["id"])
		names[a["name"]] = true
	assert_eq(names.size(), 4)
	assert_eq(SkyLand.area_at(500, 500), &"")

func test_ground_is_walkable() -> void:
	var steep := 0
	var n := 0
	for x in range(-140, 100, 5):
		for z in range(30, 325, 5):
			if not SkyLand.contains(x, z, 4.0):
				continue
			n += 1
			var dx := SkyLand.height(x + 1, z) - SkyLand.height(x - 1, z)
			var dz := SkyLand.height(x, z + 1) - SkyLand.height(x, z - 1)
			if rad_to_deg(atan(Vector2(dx, dz).length() / 2.0)) > 40.0:
				steep += 1
	assert_true(steep == 0, "%d steep of %d" % [steep, n])

func test_pads_stand_on_the_rim() -> void:
	for p in SkyLayout.PADS:
		var at: Vector3 = p["at"]
		assert_true(SkyLand.contains(at.x, at.z, p["r"] - 1.0), "%s inside" % p["id"])
		assert_true(not SkyLand.contains(at.x, at.z, p["r"] + 2.0), "%s near the rim" % p["id"])
		assert_near(at.y, SkyLand.height(at.x, at.z), 0.6, String(p["id"]))
	assert_true(&"m_s" in SkyLayout.shrines())

func test_islands_keep_clear_of_the_land() -> void:
	for i in SkyLayout.ISLANDS:
		var at: Vector3 = i["at"]
		var l := SkyLand.local(at.x, at.z)
		var gap: float = l.length() - SkyLand.radius(atan2(l.y, l.x)) - i["r"]
		if absf(at.y - SkyLand.lean(l.y)) < 14.0:
			assert_true(gap > 4.0, "%s gap %.1f" % [i["id"], gap])
		else:
			assert_true(gap > -2.0, "%s over the land" % i["id"])

func test_ways_to_the_land() -> void:
	assert_eq(SkyLayout.check().size(), 0, ", ".join(SkyLayout.check()))
	var rings := SkyLayout.rings()
	assert_eq(rings.size(), 7)
	var to_land := {"island": false, "ring": false, "wind": false}
	for l in SkyLayout.LINKS:
		var pad: bool = SkyLayout.island(l[0]).get("pad", false) or SkyLayout.island(l[1]).get("pad", false)
		if pad:
			to_land["ring" if l[2] else "island"] = true
	for w in SkyLayout.WINDS:
		if SkyLayout.island(w["from"]).get("pad", false):
			to_land["wind"] = true
	assert_eq(to_land, {"island": true, "ring": true, "wind": true})

func test_cloud_steps() -> void:
	assert_eq(SkyLayout.check_clouds().size(), 0, ", ".join(SkyLayout.check_clouds()))
	var steps := SkyLayout.cloud_steps()
	assert_eq(steps.size(), 6)
	assert_true(SkyLayout.island(&"w2").get("cloud", false))
	assert_true(&"w2" in SkyLayout.chests())
	assert_true(&"sky_hidden_bell" in SkyLayout.finds())

func test_camps_chests_and_finds_on_the_land() -> void:
	var total := 0
	for c in SkyLand.CAMPS:
		var p := SkyLand.rel(c["at"])
		assert_true(SkyLand.contains(p.x, p.z, SkyLand.CAMP_R + 2.0), String(c["id"]))
		for s in SkyLand.camp_spots(c):
			assert_true(MonsterDB.BASE.has(s["sp"]))
			assert_near(s["at"].y, SkyLand.height(s["at"].x, s["at"].z), 0.01)
			total += 1
		for sh in SkyLayout.shrines():
			assert_true(Vector2(p.x - SkyLayout.island(sh)["at"].x, p.z - SkyLayout.island(sh)["at"].z).length() > RealmData.SHRINE_SAFE + SkyLand.CAMP_R)
	assert_true(total >= 10)
	for z in SkyLayout.zone_counts().values():
		assert_true(z <= RealmData.MAX_ALIVE, "zone count %d" % z)
	for c in SkyLand.CHESTS:
		assert_true(c["id"] in SkyLayout.chests())
		var p2 := SkyLand.rel(c["at"])
		assert_true(SkyLand.contains(p2.x, p2.z, 6.0))
	for f in SkyLand.FINDS:
		assert_true(f["id"] in SkyLayout.finds())
		assert_true(not RealmFinds.find(f["id"]).is_empty())
	assert_eq(SkyLayout.finds().size(), 10)
	assert_eq(RealmFinds.of_kind(&"sky").size(), 10)
	assert_eq(SkyLayout.tier(&"m_forest"), 5)
	var g := SkyLand.rel(SkyLand.GATE)
	assert_eq(SkyLand.area_at(g.x, g.z), &"ruins")

## The floating stone: no ground within glide reach lets the double jump get there; 雲踏み does.
func test_floating_stone_needs_the_cloud_step() -> void:
	var c := SkyLand.chest(&"m_float")
	var t := SkyLand.chest_at(c)
	var below := SkyLand.ground_l(c["at"])
	assert_true(t.y - below.y <= SkyLayout.STEP_RISE + 0.6, "雲踏み reaches it")
	assert_true(t.y - below.y > SkyLayout.JUMP_TOP + 1.0, "the double jump does not")
	for x in range(-90, 91, 3):
		for z in range(-90, 91, 3):
			var p := Vector3(t.x + x, 0, t.z + z)
			if not SkyLand.contains(p.x, p.z):
				continue
			var h := SkyLand.height(p.x, p.z) + SkyLayout.JUMP_TOP
			var d := Vector2(x, z).length() - 1.5
			if h >= t.y:
				assert_true(d > SkyLayout.GLIDE_GAP + SkyLayout.GLIDE_PER_DROP * (h - t.y), "reachable from %s" % p)
	assert_true(SkyLand.SHORT_NEAR_FLOAT + SkyLayout.JUMP_TOP < SkyLand.FLOAT_LIFT, "short ruins stay short")

func test_progress_keeps_new_ids() -> void:
	var a := RealmProgress.new()
	for id in [&"m_forest", &"m_float", &"w2"]:
		assert_true(a.add_to(&"sky", "chests", id))
	a.add_to(&"sky", "finds", &"sky_star_floor")
	a.add_to(&"sky", "isles", SkyLand.ID)
	a.state(&"sky")["start"] = &"m_s"
	var b := RealmProgress.new()
	b.from_data(JSON.parse_string(JSON.stringify(a.to_data())))
	assert_eq(b.state(&"sky")["chests"], [&"m_forest", &"m_float", &"w2"])
	assert_eq(b.state(&"sky")["finds"], [&"sky_star_floor"])
	assert_eq(b.state(&"sky")["isles"], [SkyLand.ID])
	assert_eq(b.state(&"sky")["start"], &"m_s")

## QA: warping onto w1 lost most of the HP. Not a fall: the hero was set down in the middle of
## the island's monsters. Warps land at the edge, clear of the monsters' ring, and every arrival
## (warp, shrine journey, start, fall back) gives a short grace before a hit can land.
func test_arrival_is_clear_of_the_monsters() -> void:
	var n := 0
	for isl in SkyLayout.ISLANDS:
		var spots := SkyLayout.monster_spots(isl)
		var at := SkyLayout.arrive_at(isl)
		var flat := Vector2(at.x - isl["at"].x, at.z - isl["at"].z)
		assert_true(flat.length() <= float(isl["r"]) * 0.85, "%s: on the island" % isl["id"])
		if spots.is_empty():
			assert_true(flat.length() < 0.01, "%s: the middle" % isl["id"])
			continue
		n += 1
		for sp in spots:
			var d := Vector2(at.x - sp["at"].x, at.z - sp["at"].z).length()
			assert_true(d >= 3.5, "%s: %.1f m from a monster" % [isl["id"], d])
	assert_true(n >= 5, "islands with monsters checked: %d" % n)

func test_arrival_grace_stops_hits() -> void:
	var c := PlayerCombat.new()
	assert_true(not c.invulnerable())
	c.arrive_grace(RealmRun.ARRIVE_GRACE)
	assert_true(c.invulnerable())
	assert_eq(c.take_hit(500, Vector3.ZERO), 0)
	assert_eq(c.stats.hp, c.stats.max_hp())
	c.arrive_grace(0.5) # a shorter grace never cuts a longer one
	assert_near(c.arrive_t, RealmRun.ARRIVE_GRACE, 0.001)
	assert_true(RealmRun.FALL_GRACE > 0.0 and RealmRun.ARRIVE_GRACE <= 3.0)
	c.free()
