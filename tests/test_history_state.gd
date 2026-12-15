extends TestCase
## 8-2: the state folded from the records.

var _n := 0

func _r(kind: String, subject: String, kind_actor := "player", data := {}, t := 0.0) -> Dictionary:
	_n += 1
	var a := {"id": "p-12345678", "name": "あなた", "kind": "player"}
	if kind_actor == "npc":
		a = HistoryData.npc_actor("npc:setsu")
	elif kind_actor == "world":
		a = HistoryData.world_actor()
	return {"rid": "r%d" % _n, "seq": _n, "kind": kind, "subject": subject, "actor": a, "data": data, "t": t}

func test_empty() -> void:
	var st := HistoryState.fold([])
	assert_eq(st["subjects"].size(), 0)
	assert_eq(st["found_count"], 0)
	for id in HistoryData.route_ids():
		assert_eq(st["routes"][id]["open"], false)

func test_stages() -> void:
	var log := [_r("found", "broken_tablet")]
	assert_eq(HistoryState.fold(log)["subjects"][&"broken_tablet"]["stage"], 1)
	log.append(_r("study_start", "broken_tablet", "player", {"ready_t": 240.0}))
	var st := HistoryState.fold(log)
	assert_true(st["subjects"][&"broken_tablet"]["studying"] != null)
	log.append(_r("study_done", "broken_tablet", "player", {}, 240.0))
	log.append(_r("listed", "broken_tablet", "world", {"solver": "p-12345678", "solver_name": "あなた"}, 240.0))
	st = HistoryState.fold(log)
	var s: Dictionary = st["subjects"][&"broken_tablet"]
	assert_eq(s["stage"], 3)
	assert_eq(s["solver"], "p-12345678")
	assert_eq(s["studying"], null)
	log.append(_r("route_open", "wind_road", "world", {"variant": "trail"}, 400.0))
	log.append(_r("route_walked", "wind_road", "player", {}, 500.0))
	log.append(_r("facility_built", "sky_road", "world", {"facility": "lab"}, 700.0))
	st = HistoryState.fold(log)
	assert_eq(st["routes"][&"wind_road"]["open"], true)
	assert_eq(st["routes"][&"wind_road"]["player_walked"], true)
	assert_near(st["routes"][&"wind_road"]["first_walk_t"], 500.0)
	assert_eq(st["routes"][&"sky_road"]["facility"], "lab")
	assert_eq(st["lab"], true)

func test_same_result_any_order_and_twice() -> void:
	var log := [_r("found", "stone_circle"), _r("study_start", "stone_circle", "npc", {"ready_t": 720.0}),
		_r("study_yield", "stone_circle", "npc"), _r("study_start", "stone_circle", "player", {"ready_t": 300.0})]
	var a := HistoryState.fold(log)
	var b := HistoryState.fold(log)
	assert_eq(str(a), str(b))
	var shuffled := [log[3], log[1], log[0], log[2], log[1], log[3]]
	assert_eq(str(HistoryState.fold(shuffled)), str(a))
	assert_eq(a["subjects"][&"stone_circle"]["studying"]["actor"]["kind"], "player")
