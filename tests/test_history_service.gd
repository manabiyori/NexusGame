extends TestCase
## 8-3: the local history service (no save file).

var h: LocalHistoryService
var _got := {}

func before_each() -> void:
	h = LocalHistoryService.new()
	_got = {"recorded": 0, "stage": [], "open": [], "built": []}
	h.recorded.connect(func(_r): _got["recorded"] += 1)
	h.stage_changed.connect(func(s, st, _r): _got["stage"].append([s, st]))
	h.route_opened.connect(func(r, v): _got["open"].append([r, v]))
	h.facility_built.connect(func(r, f): _got["built"].append([r, f]))

func after_each() -> void:
	h.free()

func _solve(id: StringName) -> void:
	h.record_found(id)
	assert_true(h.start_study(id, {}, 10.0)["ok"], "start %s" % id)
	h.advance(10.0)

func test_record_found() -> void:
	assert_true(h.record_found(&"broken_tablet")["ok"])
	assert_eq(h.record_found(&"broken_tablet")["reason"], "duplicate")
	assert_eq(h.record_found(&"moon_drop", HistoryData.npc_actor("npc:tobi"))["reason"], "invalid")
	assert_eq(h.record_found(&"nothing_here")["reason"], "unknown_subject")
	assert_true(h.record_found(&"sporelamp")["ok"], "a species can be found")
	assert_eq(h.stage_of(&"broken_tablet"), 1)
	assert_eq(_got["stage"].size(), 2)

func test_start_study_rules() -> void:
	assert_eq(h.start_study(&"broken_tablet")["reason"], "locked")
	h.record_found(&"broken_tablet")
	h.record_found(&"stone_circle")
	assert_true(h.start_study(&"broken_tablet")["ok"])
	assert_eq(h.start_study(&"broken_tablet")["reason"], "busy", "same subject twice")
	assert_eq(h.start_study(&"stone_circle")["reason"], "busy", "one seat")
	assert_eq(h.slots(), 1)
	assert_eq(h.free_slots(), 0)

func test_lab_gives_second_seat_and_speed() -> void:
	for id in [&"sky_obelisk", &"duskwing"]:
		_solve(id)
	h.advance(130.0)
	assert_true(h.route_info(&"sky_road")["open"])
	assert_true(h.record_walked(&"sky_road")["ok"])
	h.advance(181.0)
	assert_true(h.lab_built())
	assert_eq(h.slots(), 2)
	h.record_found(&"broken_tablet")
	h.record_found(&"stone_circle")
	var r := h.start_study(&"broken_tablet")
	assert_true(r["ok"])
	assert_near(r["rec"]["data"]["ready_t"] - h.now(), 180.0, 0.01, "x0.75 with the lab")
	assert_true(h.start_study(&"stone_circle")["ok"], "second seat")

func test_advance_finishes_once() -> void:
	h.record_found(&"broken_tablet")
	h.start_study(&"broken_tablet")
	h.advance(239.0)
	assert_eq(h.stage_of(&"broken_tablet"), 1)
	h.advance(2.0)
	assert_eq(h.stage_of(&"broken_tablet"), 3)
	h.advance(500.0)
	assert_eq(h.records({"kinds": [&"study_done"]}).size(), 1)
	assert_eq(h.records({"kinds": [&"listed"]}).size(), 1)
	assert_eq(h.subject_info(&"broken_tablet")["solver"], h.me()["id"])

func test_npc_takes_three_times() -> void:
	h.record_found(&"broken_tablet")
	var r := h.start_study(&"broken_tablet", HistoryData.npc_actor("npc:setsu"))
	assert_near(r["rec"]["data"]["ready_t"] - h.now(), 720.0, 0.01)

func test_route_opens_after_last_key() -> void:
	_solve(&"stone_circle")
	h.advance(500.0)
	assert_eq(h.route_info(&"wind_road")["open"], false, "one key short")
	assert_eq(h.routes_missing_keys(&"wind_road"), [&"broken_tablet"])
	_solve(&"broken_tablet")
	h.advance(119.0)
	assert_eq(h.route_info(&"wind_road")["open"], false)
	h.advance(2.0)
	assert_eq(h.route_info(&"wind_road")["open"], true)
	assert_eq(h.route_info(&"wind_road")["variant"], "trail")
	assert_eq(_got["open"].size(), 1)
	h.advance(1000.0)
	assert_eq(_got["open"].size(), 1, "opens once")

func test_bridge_variant_and_facility_once() -> void:
	h.variant_resolver = func(_r): return "trail"
	_solve(&"old_aqueduct")
	_solve(&"singing_sandbar")
	h.advance(121.0)
	assert_eq(h.route_info(&"aqueduct_bridge")["variant"], "trail", "no bridge found")
	h.reset()
	h.variant_resolver = Callable()
	_solve(&"old_aqueduct")
	_solve(&"singing_sandbar")
	h.advance(121.0)
	assert_eq(h.route_info(&"aqueduct_bridge")["variant"], "bridge")
	assert_true(h.record_walked(&"aqueduct_bridge", HistoryData.npc_actor("npc:mirma"))["ok"])
	h.advance(100.0)
	assert_true(h.record_walked(&"aqueduct_bridge")["ok"], "the player's own first walk still counts")
	assert_eq(h.record_walked(&"aqueduct_bridge")["reason"], "duplicate")
	h.advance(79.0)
	assert_eq(h.route_info(&"aqueduct_bridge")["facility"], "", "180 s after the first walk")
	h.advance(2.0)
	assert_eq(h.route_info(&"aqueduct_bridge")["facility"], "rest_hut")
	h.advance(500.0)
	assert_eq(h.records({"kinds": [&"facility_built"]}).size(), 1)
	assert_eq(_got["built"].size(), 1)

func test_record_shape() -> void:
	h.record_found(&"broken_tablet")
	h.start_study(&"broken_tablet")
	h.advance(300.0)
	var seen := {}
	var last := 0
	for r in h.records():
		for k in ["v", "rid", "seq", "world", "actor", "kind", "subject", "t", "at", "data"]:
			assert_true(r.has(k), "record has %s" % k)
		assert_true(not seen.has(r["rid"]))
		seen[r["rid"]] = true
		assert_eq(r["seq"], last + 1)
		last = r["seq"]
		assert_eq(r["world"], GameConfig.NEXUS_SEED)
	assert_eq(h.last_seq(), last)
	assert_eq(_got["recorded"], last)

func test_signals_only_when_needed() -> void:
	h.record_found(&"broken_tablet")
	h.record_found(&"broken_tablet")
	assert_eq(_got["stage"], [[&"broken_tablet", 1]])
	h.start_study(&"broken_tablet")
	h.advance(1000.0)
	assert_eq(_got["stage"], [[&"broken_tablet", 1], [&"broken_tablet", 3]])
	assert_eq(_got["open"].size(), 0)
