extends TestCase
## 8-5: the four explorers (fixed seed and clock).

var h: LocalHistoryService
var sim: ExplorerSim
static var _positions := {}

func before_each() -> void:
	h = LocalHistoryService.new()
	sim = ExplorerSim.new()
	if _positions.is_empty():
		var i := 0
		for id in HistoryData.discovery_defs():
			var a := i * 0.7
			_positions[id] = Vector3(cos(a), 0, sin(a)) * (60.0 + i * 15.0)
			i += 1

func after_each() -> void:
	h.free()

func _ctx(found: Array, elder := true) -> Dictionary:
	return {"talked_elder": elder, "discovered": found, "positions": _positions, "levels": {}, "items": {},
		"player_pos": Vector3(0, 0, 0), "route_ends": {}}

func _run(seconds: float, ctx: Dictionary) -> Array:
	var out := []
	var t := 0.0
	while t < seconds:
		h.advance(10.0)
		out += sim.tick(h, ctx)
		t += 10.0
	return out

func test_turn_order_and_pace() -> void:
	sim.chance_override = 1.0
	var recs := _run(1800.0 + 300.0 * 8 + 5.0, _ctx([]))
	var who := recs.map(func(r): return r["actor"]["id"])
	assert_eq(who, ["npc:tobi", "npc:setsu", "npc:yorune", "npc:mirma", "npc:tobi", "npc:setsu", "npc:yorune", "npc:mirma"])
	assert_true(recs[0]["t"] >= 2100.0 and recs[1]["t"] - recs[0]["t"] >= 299.0)

func test_waits_for_elder_and_half_hour() -> void:
	sim.chance_override = 1.0
	assert_eq(_run(5000.0, _ctx([], false)).size(), 0, "not before the elder")
	h.reset()
	assert_eq(_run(1790.0, _ctx([])).size(), 0, "not in the first 30 minutes")

func test_rumors() -> void:
	sim.chance_override = 1.0
	var found := []
	var ids := HistoryData.discovery_defs().keys()
	for i in 5:
		found.append(ids[i])
	var recs := _run(5000.0, _ctx(found))
	assert_eq(recs.filter(func(r): return r["kind"] == "rumor").size(), 0, "under six finds: no rumours")
	h.reset()
	found.append(ids[5])
	recs = _run(40000.0, _ctx(found))
	var rumors := recs.filter(func(r): return r["kind"] == "rumor")
	assert_true(rumors.size() > 0)
	assert_true(rumors.size() <= HistoryData.RUMOR_MAX)
	var seen := {}
	var last := -INF
	for r in rumors:
		var id := StringName(r["subject"])
		assert_true(not id in found, "not found yet")
		assert_true(not HistoryData.is_landmark(id), "no landmarks")
		assert_true(not seen.has(id), "once each")
		seen[id] = true
		assert_true(r["t"] - last >= 900.0, "900 s apart")
		last = r["t"]
		var text := HistoryText.line(r)
		assert_true(not text.contains(HistoryData.name_of(id)), "no name in: " + text)

func test_deterministic() -> void:
	var found := HistoryData.discovery_defs().keys().slice(0, 8)
	for id in found:
		h.record_found(id)
	var a := _run(20000.0, _ctx(found)).map(func(r): return [r["kind"], r["subject"], r["actor"]["id"], r["t"]])
	h.reset()
	for id in found:
		h.record_found(id)
	var b := _run(20000.0, _ctx(found)).map(func(r): return [r["kind"], r["subject"], r["actor"]["id"], r["t"]])
	assert_eq(str(a), str(b))
	assert_true(a.size() > 5)

func test_six_hours() -> void:
	var found: Array = []
	for id in [&"broken_tablet", &"stone_circle", &"old_aqueduct", &"sky_obelisk", &"giant_tree", &"singing_sandbar", &"firefly_bulb"]:
		h.record_found(id)
		found.append(id)
	var recs := _run(6 * 3600.0, _ctx(found))
	var solved := h.records({"kinds": [&"listed"]}).filter(func(r): return str(r["data"]["solver"]).begins_with("npc:"))
	assert_true(solved.size() <= 3, "solved %d" % solved.size())
	assert_true(h.records({"kinds": [&"route_walked"], "actor_kind": "npc"}).size() <= 2)
	assert_true(h.rumor_count() <= 20)
	for id in HistoryData.subject_ids():
		if not id in found:
			assert_eq(h.stage_of(id), 0, "%s stays unknown" % id)
	assert_true(recs.size() >= 5)

func test_walks_routes_later_and_away() -> void:
	sim.chance_override = 1.0
	sim.ignore_start = true
	for id in [&"stone_circle", &"broken_tablet"]:
		h.record_found(id)
		h.start_study(id, {}, 1.0)
		h.advance(2.0)
	h.advance(130.0)
	assert_true(h.route_info(&"wind_road")["open"])
	var ctx := _ctx([])
	ctx["route_ends"] = {&"wind_road": Vector3(0, 0, 50)}
	_run(3000.0, ctx)
	assert_eq(h.route_info(&"wind_road")["npc_walked"], false, "not before an hour")
	_run(3000.0, ctx)
	assert_eq(h.route_info(&"wind_road")["npc_walked"], false, "not with the player 150 m near")
	ctx["route_ends"] = {&"wind_road": Vector3(0, 0, 400)}
	_run(1500.0, ctx)
	assert_eq(h.route_info(&"wind_road")["npc_walked"], true)
	h.advance(181.0)
	assert_eq(h.route_info(&"wind_road")["facility"], "rest_hut")
