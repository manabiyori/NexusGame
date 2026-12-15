extends TestCase
## 4-6 忘却都市: the plan of the city (parts, steles and the ghosts they bring back, the wind
## quarter's jumps, chests, finds, monsters) and the data around it (monsters, the guardian,
## items, the smithy, chests, saving).

func test_parts_do_not_overlap() -> void:
	var ups := CityLayout.AREAS.filter(func(a): return not a["id"] in [&"hall", &"archive"])
	for i in ups.size():
		for j in range(i + 1, ups.size()):
			var a: Dictionary = ups[i]
			var b: Dictionary = ups[j]
			var dx: float = absf(a["at"].x - b["at"].x) - a["half"].x - b["half"].x
			var dz: float = absf(a["at"].z - b["at"].z) - a["half"].y - b["half"].y
			assert_true(dx > 4.0 or dz > 4.0, "%s / %s" % [a["id"], b["id"]])
	assert_eq(CityLayout.area_at(Vector3(0, 0, 0)), &"plaza")
	assert_eq(CityLayout.area_at(Vector3(0, 2, -95)), &"root")
	assert_eq(CityLayout.area_at(Vector3(100, 18, -24)), &"wind")
	assert_eq(CityLayout.area_at(Vector3(0, -1, 95)), &"water")
	assert_eq(CityLayout.area_at(Vector3(-95, 0, 0)), &"crystal")
	assert_eq(CityLayout.area_at(Vector3(0, -16, 0)), &"hall")
	assert_eq(CityLayout.area_at(Vector3(0, -16, -30)), &"archive")
	assert_eq(CityLayout.area_at(Vector3(0, 0, 45)), &"", "a street is no part")

func test_heights_and_the_fall() -> void:
	assert_true(RealmData.origin(&"city").y + CityLayout.FALL_Y > PlayerSafety.KILL_HEIGHT)
	assert_true(CityLayout.HALL_Y > CityLayout.FALL_Y)
	assert_true(CityLayout.BASIN_FLOOR > CityLayout.FALL_Y)
	for p in CityLayout.PILLARS:
		assert_true(p["at"].y > CityLayout.FALL_Y + 15.0)
	# the hall fits in the stone under the plaza
	assert_true(Vector2(CityLayout.HALL_HALF, CityLayout.HALL_HALF).length() < CityLayout.PLAZA_R)
	assert_eq(RealmData.TIER_CITY, {&"quarter": 6, &"hall": 7})
	assert_eq(CityLayout.tier(&"root"), 6)
	assert_eq(CityLayout.tier(&"hall"), 7)

## 16: every ghost is brought back by a known stele; 12 steles; at most 30 ghosts.
func test_every_ghost_belongs_to_a_stele() -> void:
	assert_eq(CityLayout.STELES.size(), 12)
	var ids := CityLayout.stele_ids()
	var seen := {}
	for id in ids:
		assert_true(not seen.has(id), "dup %s" % id)
		seen[id] = true
	var gids := {}
	for g in CityLayout.ghosts():
		assert_true(g["stele"] in ids, String(g["id"]))
		assert_true(not gids.has(g["id"]))
		gids[g["id"]] = true
		assert_true(g["parts"].size() > 0)
		for part in g["parts"]:
			assert_true(part.has("box") or (part.has("a") and part.has("b")))
	assert_true(CityLayout.ghosts().size() <= 30)
	for s in CityLayout.STELES:
		assert_true(s["lv"] >= 5 and s["lv"] <= 10)
		assert_true(s.get("frag", false) or String(s["text"]).length() > 10, String(s["id"]))
	assert_eq(CityLayout.ghosts_of(&"P1").size(), 4, "P1 brings back the four streets")

## 17: Lv5 steles alone reach the four seals; P1 alone reaches the four quarters.
func test_lv5_steles_reach_every_seal() -> void:
	var req := CityLayout.required_steles()
	assert_true(req.size() >= 5)
	for id in req:
		assert_true(CityLayout.stele(id)["lv"] <= 5, String(id))
	for id in [&"P1", &"R1", &"W1", &"S1", &"K1"]:
		assert_true(id in req, String(id))
	for g in CityLayout.ghosts_of(&"P1"):
		assert_true(g.get("path", false))
	# the stele of each quarter's reading way stands in its quarter, readable before its ghosts
	for id in [&"R1", &"W1", &"S1", &"K1"]:
		var s := CityLayout.stele(id)
		assert_eq(CityLayout.area_at(s["at"]), s["area"], String(id))

## 18: the wind quarter's pillars meet the floating land's jump rules; the winds reach the terrace.
func test_wind_quarter_jumps() -> void:
	var bad := CityLayout.wind_check()
	assert_eq(bad.size(), 0, ", ".join(bad))
	assert_eq(CityLayout.PILLARS.size(), 6)
	assert_eq(CityLayout.WINDS.size(), 3)

func test_chests_finds_and_monsters() -> void:
	assert_eq(CityLayout.CHESTS.size(), 12)
	for c in CityLayout.CHESTS:
		if c.has("ghost"):
			assert_true(not CityLayout.ghost(c["ghost"]).is_empty(), String(c["id"]))
	assert_eq(CityLayout.CHESTS.filter(func(c): return c.get("big", false)).size(), 2)
	assert_eq(CityLayout.FINDS.size(), 6)
	for f in CityLayout.FINDS:
		assert_eq(RealmFinds.find(f["id"])["kind"], &"city")
	assert_eq(RealmFinds.of_kind(&"city").size(), 6)
	assert_eq(RealmFinds.of_kind(&"city").filter(func(f): return f["category"] == &"ruin").size(), 4)
	for n in CityLayout.area_counts().values():
		assert_true(n <= RealmData.MAX_ALIVE)
	var altars := 0
	for g in CityLayout.GROUPS:
		for s in CityLayout.monster_spots(g):
			assert_true(MonsterDB.BASE.has(s["sp"]))
		if g.has("altar"):
			altars += 1
			assert_true(g["altar"] in CityLayout.SEALS)
	assert_eq(altars, 4)
	# 6-6: in the quarters, 名なしの影 and 歯車番 by the table
	var count := func(area: StringName, sp: StringName) -> int:
		var n := 0
		for g in CityLayout.GROUPS:
			if CityLayout.area_at(g["at"]) == area and not g.has("altar"):
				for m in g["mon"]:
					if m[0] == sp:
						n += m[1]
		return n
	assert_eq(count.call(&"root", &"nameless"), 2)
	assert_eq(count.call(&"root", &"gearwarden"), 1)
	assert_eq(count.call(&"wind", &"nameless"), 3)
	assert_eq(count.call(&"wind", &"gearwarden"), 1)
	assert_eq(count.call(&"water", &"gearwarden"), 2)
	assert_eq(count.call(&"water", &"nameless"), 1)
	assert_eq(count.call(&"crystal", &"nameless"), 2)
	assert_eq(CityLayout.ALTARS.size(), 4)
	assert_eq(CityLayout.TURRETS.size(), 6)

func test_turrets_and_corridors() -> void:
	for t in CityLayout.TURRETS:
		var c: Dictionary = {}
		for k in CityLayout.CORRIDORS:
			if k["id"] == t["corridor"]:
				c = k
		var r: Rect2 = c["rect"]
		assert_true(r.grow(0.1).has_point(Vector2(t["at"].x, t["at"].z)), "turret inside %s" % t["corridor"])
	assert_eq(RealmData.TRAP_ATTACK, 36)
	assert_eq(CityLayout.TURRET_PERIOD, 3.2)
	assert_eq(CityLayout.ARROW_SPEED, 18.0)
	assert_eq(CityTurret.phase_state(0.1, 0.0), &"idle")
	assert_eq(CityTurret.phase_state(CityLayout.TURRET_PERIOD - 0.5, 0.0), &"warn")
	assert_eq(CityTurret.phase_state(0.1, 1.6), &"idle")
	assert_eq(CityTurret.phase_state(CityLayout.TURRET_PERIOD - 0.5, 1.6), &"idle", "the pair takes turns")

func test_fog_clears_with_each_stele() -> void:
	assert_near(CityRealm.view_distance(0), 55.0, 0.01)
	assert_near(CityRealm.view_distance(12), 151.0, 0.01)
	assert_near(CityRealm.fog_density(0), 0.018, 0.0001)
	assert_near(CityRealm.fog_density(12), 0.006, 0.0001)
	assert_true(CityRealm.fog_density(6) < CityRealm.fog_density(5))

func test_water_level_drains_in_six_seconds() -> void:
	assert_near(CityRealm.water_level(0.0), CityLayout.WATER_TOP, 0.01)
	assert_near(CityRealm.water_level(CityLayout.DRAIN_TIME), CityLayout.WATER_LOW, 0.01)
	assert_true(CityRealm.water_level(3.0) < CityLayout.WATER_TOP)
	# in the water the hero swims (with sea_surface set); out of it the map's water counts again
	assert_true(Player.realm_swims(CityLayout.WATER_TOP - 1.0, CityLayout.WATER_TOP))
	assert_true(not Player.realm_swims(CityLayout.WATER_TOP, CityLayout.WATER_TOP))
	assert_true(not Player.realm_swims(-5.0, INF))
	# floats a little under the realm's surface, as on the map
	var v := Player.swim_velocity_y(CityLayout.WATER_TOP - 4.0, CityLayout.WATER_TOP)
	assert_true(v > 0.0, "rises toward the surface")
	assert_near(Player.swim_velocity_y(Player.SWIM_FEET_Y), 0.0, 0.01)
