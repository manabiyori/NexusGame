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

# --- monsters stay out of the bubble shrines and the air domes ------------------------------------

func test_keep_out_lists_every_air_dome() -> void:
	var ko := DeepLayout.keep_out()
	assert_eq(ko.size(), DeepLayout.SHRINES.size() + 1)
	for s in DeepLayout.SHRINES:
		assert_true(ko.any(func(k): return k[0] == s["at"] and float(k[1]) >= DeepLayout.DOME_R), "shrine %s" % s["id"])
	assert_true(ko.any(func(k): return k[0] == DeepLayout.HALL and float(k[1]) >= DeepLayout.HALL_R), "the hall")

func test_a_swimmer_inside_a_dome_is_put_outside() -> void:
	var ko := DeepLayout.keep_out()
	for k in ko:
		var c: Vector3 = k[0]
		for off in [Vector3(1, 0.5, 0), Vector3(0, 2, -3), Vector3(-0.5, float(k[1]) * 0.6, 0.5), Vector3.ZERO]:
			var p := Monster.push_out(c + off, ko)
			for k2 in ko:
				assert_true(p.distance_to(k2[0]) >= float(k2[1]), "pushed from %s still in a dome at %s" % [c + off, p])
	var outside := Vector3(30, -22, 0)
	assert_eq(Monster.push_out(outside, ko), outside, "outside: left alone")

func test_a_fence_never_holds_a_swimmer_inside_a_dome() -> void:
	# whatever the fence does, the swimmer ends a frame outside every dome
	var ko := DeepLayout.keep_out()
	for g in DeepLayout.GROUPS:
		for s in DeepLayout.monster_spots(g):
			if s["sp"] == &"whorlshell":
				continue
			var home: Vector3 = s["at"]
			for k in ko:
				var c: Vector3 = k[0]
				var p := Monster.swim_bounds(c, home, float(s["fence"]) - 1.8, ko)
				for k2 in ko:
					assert_true(p.distance_to(k2[0]) >= float(k2[1]) - 0.01, "group %s: held in a dome at %s" % [g[0], p])

func test_monster_homes_and_walker_fences_clear_of_domes() -> void:
	var ko := DeepLayout.keep_out()
	for g in DeepLayout.GROUPS:
		for s in DeepLayout.monster_spots(g):
			var at: Vector3 = s["at"]
			for k in ko:
				var c: Vector3 = k[0]
				assert_true(at.distance_to(c) > float(k[1]) + 2.0, "group %s spawns in a dome" % g[0])
				if s["sp"] == &"whorlshell": # walkers do not swim round a dome: their fence keeps them off it
					assert_true(Vector2(at.x - c.x, at.z - c.z).length() > float(s["fence"]) + float(k[1]), "walker %s can reach a dome" % g[0])

# --- the gate of 沈み灯の塔 ------------------------------------------------------------------------

## Is `p` (tower space) inside one of the tower's collision shapes (boxes and the upright cylinder)?
func _in_tower_body(tw: Dictionary, p: Vector3) -> bool:
	for body in (tw["root"] as Node3D).get_children():
		if not body is StaticBody3D:
			continue
		for cs in body.get_children():
			var q: Vector3 = p - (cs as CollisionShape3D).position
			var sh: Shape3D = cs.shape
			if sh is BoxShape3D:
				var h: Vector3 = sh.size * 0.5
				if absf(q.x) <= h.x and absf(q.y) <= h.y and absf(q.z) <= h.z:
					return true
			elif sh is CylinderShape3D:
				if Vector2(q.x, q.z).length() <= sh.radius and absf(q.y) <= sh.height * 0.5:
					return true
	return false

func test_the_camera_stops_in_front_of_the_tower_gate() -> void:
	# the follow camera stops at the tower's collision: it must stop outside what is drawn there,
	# or the dark doorway (or the wall) fills the screen
	var tw := DeepParts.tower()
	var door: Vector3 = tw["door"]
	assert_true(_in_tower_body(tw, Vector3(0, 2.4, 5.0 + 0.25)), "just in front of the doorway")
	assert_true(_in_tower_body(tw, Vector3(0, 1.0, 5.0 + 0.25)), "low in the doorway")
	for i in 12: # the wall and its stone rings all round
		var a := TAU * i / 12.0
		assert_true(_in_tower_body(tw, Vector3(cos(a), 0, sin(a)) * 5.27 + Vector3(0, 4.0, 0)), "ring at %d" % i)
	assert_true(not _in_tower_body(tw, door + Vector3(0, 0.6, 0)), "where the hero stands is clear")
	(tw["root"] as Node3D).free()
