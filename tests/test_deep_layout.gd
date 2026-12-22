extends TestCase
## 4-7 深海領域: the valley (11-4), the breath gauge (11-5), currents, domes and the water valve.

func test_points_lie_in_the_valley_above_the_floor() -> void:
	var pts := []
	for g in DeepLayout.GROUPS:
		pts.append(g[2])
	for p in DeepLayout.PILLARS + DeepLayout.BEACONS + DeepLayout.CURRENTS + [DeepLayout.TOWER, DeepLayout.ARCH, DeepLayout.DOOR]:
		pts.append(p)
	for s in DeepLayout.SHRINES:
		pts.append(s["at"])
	for p in pts:
		var q: Vector3 = p
		assert_true(DeepLayout.inside(q.x, q.z) < 0.0, "outside the valley: %s" % q)
		assert_true(DeepLayout.floor_y(q.x, q.z) <= q.y + 2.5, "under the floor: %s (floor %.1f)" % [q, DeepLayout.floor_y(q.x, q.z)])
	for c in DeepLayout.CHESTS:
		var a: Vector2 = c["at"]
		assert_true(DeepLayout.inside(a.x, a.y) < 0.0, String(c["id"]))
	for f in DeepLayout.FINDS:
		var a: Vector2 = f["at"]
		assert_true(DeepLayout.inside(a.x, a.y) < 0.0, String(f["id"]))

func test_layers_get_deeper() -> void:
	assert_true(DeepLayout.floor_y(30, 0) > -28.0 and DeepLayout.floor_y(30, 0) < -18.0)
	assert_true(DeepLayout.floor_y(150, 55) < -38.0 and DeepLayout.floor_y(150, 55) > -60.0)
	assert_true(DeepLayout.floor_y(225, 150) < -85.0)
	assert_eq(DeepLayout.zone_at(Vector3(30, -22, 0)), &"A")
	assert_eq(DeepLayout.zone_at(Vector3(150, -44, 55)), &"B")
	assert_eq(DeepLayout.zone_at(Vector3(225, -90, 150)), &"C")
	assert_eq(DeepLayout.zone_at(DeepLayout.HALL + Vector3(0, 2, 0)), &"H")
	for z in [&"A", &"B", &"C", &"H"]:
		assert_true(DeepLayout.zone_name(z) != "")
	assert_eq(DeepLayout.tier(&"A"), 5)
	assert_eq(DeepLayout.tier(&"C"), 6)

func test_walls_rise_round_the_valley() -> void:
	assert_true(DeepLayout.inside(20, 120) > 0.0)
	assert_near(DeepLayout.floor_y(20, 150), DeepLayout.OUTSIDE_Y, 0.01)
	assert_true(DeepLayout.floor_y(20, 150) > DeepLayout.CEIL_FEET, "no gap over the walls")
	var h := DeepLayout.heights()
	assert_eq(h.size(), DeepLayout.NX * DeepLayout.NZ)
	for v in h:
		assert_true(v >= -100.0 and v <= DeepLayout.OUTSIDE_Y + 0.01)

func test_origin_and_floor_stay_above_the_kill_plane() -> void:
	assert_eq(RealmData.origin(&"deep").y, 150.0)
	assert_true(RealmData.origin(&"deep").y - 100.0 > PlayerSafety.KILL_HEIGHT)

func test_pillars_close_enough_on_the_main_way() -> void:
	var stops: Array = DeepLayout.PILLARS.duplicate()
	for s in DeepLayout.SHRINES:
		stops.append(s["at"])
	stops.append(DeepLayout.DOOR)
	for i in DeepLayout.MAIN_PATH.size() - 1:
		var a: Vector3 = DeepLayout.MAIN_PATH[i]
		var b: Vector3 = DeepLayout.MAIN_PATH[i + 1]
		assert_true(Vector2(b.x - a.x, b.z - a.z).length() <= 60.0, "%s → %s" % [a, b])
	var extra := DeepLayout.extra_pillars()
	assert_true(extra.size() >= 6)
	var all := DeepLayout.pillars(true)
	assert_eq(all.size(), DeepLayout.PILLARS.size() + extra.size())
	# with the valve every stretch of the main way has a pillar within ~20 m
	for i in DeepLayout.MAIN_PATH.size() - 1:
		var a: Vector3 = DeepLayout.MAIN_PATH[i]
		var b: Vector3 = DeepLayout.MAIN_PATH[i + 1]
		for k in 11:
			var p := a.lerp(b, k / 10.0)
			var near := INF
			for q in all + [DeepLayout.MAIN_PATH[0], DeepLayout.DOOR]:
				near = minf(near, Vector2(p.x - q.x, p.z - q.z).length())
			assert_true(near <= 16.0, "far from any pillar at %s (%.1f)" % [p, near])

func test_pillar_and_dome_checks() -> void:
	var p: Vector3 = DeepLayout.PILLARS[1]
	var at := Vector3(p.x + 1.0, DeepLayout.floor_y(p.x, p.z) + 5.0, p.z)
	assert_true(DeepLayout.in_pillar(at, DeepLayout.PILLARS))
	assert_true(not DeepLayout.in_pillar(at + Vector3(4, 0, 0), DeepLayout.PILLARS))
	assert_eq(DeepLayout.dome_at(Vector3(0, -19, 1)), &"dome_a")
	assert_eq(DeepLayout.dome_at(Vector3(176, -57, 104)), &"dome_b")
	assert_eq(DeepLayout.dome_at(DeepLayout.HALL + Vector3(5, 1, 0)), &"hall")
	assert_eq(DeepLayout.dome_at(Vector3(30, -22, 0)), &"")

func test_door_before_the_hall() -> void:
	var to_hall := DeepLayout.HALL - DeepLayout.DOOR
	assert_true(to_hall.length() > DeepLayout.HALL_R, "the door stands outside the hall")
	assert_true(to_hall.length() < DeepLayout.HALL_R + 12.0, "and close to it")
	assert_near(DeepLayout.floor_y(DeepLayout.DOOR.x, DeepLayout.DOOR.z), -98.0, 0.5)
	assert_near(DeepLayout.floor_y(DeepLayout.HALL.x, DeepLayout.HALL.z), -98.0, 0.5)
	assert_true(DeepLayout.BIG_CHEST.distance_to(DeepLayout.HALL) < DeepLayout.HALL_R - 4.0)

func test_currents_push_down_the_corridor() -> void:
	var c := DeepLayout.current_at(0)
	var push := DeepLayout.current_push(c)
	assert_near(push.length(), DeepLayout.CURRENT_SPEED, 0.01)
	assert_true(push.x > 0.0 and push.z > 0.0, "toward C")
	assert_eq(DeepLayout.current_push(Vector3(30, -22, 0)), Vector3.ZERO)
	assert_true(DeepLayout.CURRENT_SPEED < Player.SWIM_FAST_SPEED, "the way back is slow but open")

func test_groups_and_chests() -> void:
	var n := 0
	for g in DeepLayout.GROUPS:
		for s in DeepLayout.monster_spots(g):
			n += 1
			assert_true(MonsterDB.BASE.has(s["sp"]))
			assert_true(s["at"].y > DeepLayout.floor_y(s["at"].x, s["at"].z))
	assert_true(n >= 25)
	assert_eq(DeepLayout.chest_ids().size(), 8)
	assert_true(DeepLayout.chest(&"boss").get("big", false))
	assert_eq(DeepLayout.find_ids().size(), 6)
	for id in DeepLayout.find_ids():
		assert_true(not RealmFinds.find(id).is_empty(), String(id))

# --- 11-5 breath ------------------------------------------------------------------------------

func test_breath_sizes() -> void:
	assert_eq(Breath.max_for(&"traveler_coat"), 100.0)
	assert_near(Breath.max_for(&"tidewarden_mail"), 130.0, 0.01)
	assert_near(Breath.max_for(&"abyssscale_mail"), 130.0, 0.01)

func test_breath_by_layer() -> void:
	var b := Breath.new()
	b.value = 50.0
	b.tick(1.0, &"A", false, false)
	assert_near(b.value, 75.0, 0.01, "A gives back 25/s")
	b.value = 50.0
	b.tick(1.0, &"B", false, false)
	assert_near(b.value, 49.2, 0.01)
	b.tick(1.0, &"C", false, false)
	assert_near(b.value, 47.8, 0.01)
	b.tick(1.0, &"C", true, false)
	assert_near(b.value, 82.8, 0.01, "a pillar gives 35/s")
	b.value = 3.0
	b.tick(0.1, &"C", false, true)
	assert_eq(b.value, 100.0, "a dome fills it at once")

func test_breath_lasts_about_125_s_in_b() -> void:
	var b := Breath.new()
	var n := 0
	while b.value > 0.0 and n < 300:
		b.tick(1.0, &"B", false, false)
		n += 1
	assert_true(absi(n - 125) <= 2, "ran out after %d s" % n)

func test_breathless_hurts_but_never_below_one() -> void:
	var b := Breath.new()
	b.value = 0.0
	var dmg := b.tick(1.0, &"C", false, false, 100, 100)
	assert_eq(dmg, 3)
	assert_true(b.out)
	assert_near(b.speed_mult(), 0.6, 0.001)
	assert_eq(b.tick(1.0, &"C", false, false, 2, 100), 1)
	assert_eq(b.tick(1.0, &"C", false, false, 1, 100), 0)
	assert_eq(Breath.hurt(100, 100), 3)
	assert_eq(Breath.hurt(1, 648), 0)
	b.tick(0.5, &"C", true, false)
	assert_true(not b.out, "a pillar ends it")
	assert_near(b.speed_mult(), 1.0, 0.001)

func test_breath_armor_keeps_share() -> void:
	var b := Breath.new()
	b.value = 50.0
	b.set_armor(&"tidewarden_mail")
	assert_near(b.max_value, 130.0, 0.01)
	assert_near(b.ratio(), 0.5, 0.001)
