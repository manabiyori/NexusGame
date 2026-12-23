extends TestCase
## Online history (Task 2): FakeSupabase decides exactly like server/supabase/002_rpc.sql.

var db: Dictionary
var a: FakeSupabase
var b: FakeSupabase
var wid := ""

func before_each() -> void:
	db = FakeSupabase.new_db()
	wid = FakeSupabase.create_world(db, "かぞくの世界", "ひみつ")
	a = FakeSupabase.new(db)
	b = FakeSupabase.new(db)
	a.sign_in_anon()
	b.sign_in_anon()
	assert_true(_join(a, "ひみつ", "あお")["ok"], "a joins")
	assert_true(_join(b, "ひみつ", "みどり")["ok"], "b joins")

func _join(c: FakeSupabase, code: String, name: String, build := OnlineConfig.BUILD) -> Dictionary:
	var r := c.rpc_call("join_world", {"p_code": code, "p_name": name, "p_build": build})
	assert_true(r["ok"], "transport")
	return r["data"]

var _n := 0
func _rec(kind: String, subject: String, data := {}) -> Dictionary:
	_n += 1
	return {"v": HistoryData.RECORD_VERSION, "build": OnlineConfig.BUILD, "rid": "x-%d" % _n, "kind": kind, "subject": subject, "data": data}

func _submit(c: FakeSupabase, rec: Dictionary) -> Dictionary:
	return c.rpc_call("submit", {"p_world": wid, "p_rec": rec})["data"]

func _pull(c: FakeSupabase, since := 0) -> Array:
	return c.rpc_call("pull", {"p_world": wid, "p_since": since})["data"]

func _settle(c: FakeSupabase) -> int:
	return c.rpc_call("settle", {"p_world": wid})["data"]

func test_join_answers() -> void:
	var c := FakeSupabase.new(db)
	c.sign_in_anon()
	var r := _join(c, "ちがう", "き")
	assert_eq(r["reason"], "bad_code")
	r = _join(c, "ひみつ", "き", 0)
	assert_eq(r["reason"], "old_build", "old game")
	r = _join(c, "ひみつ", "き")
	assert_true(r["ok"])
	assert_eq(int(r["seed"]), GameConfig.NEXUS_SEED)
	assert_eq(int(r["v"]), HistoryData.RECORD_VERSION)
	assert_eq(r["world_id"], wid)
	assert_eq(r["actor_id"], "p-" + c.user_id().replace("-", ""))

func test_rate_limited_sixth_try() -> void:
	var c := FakeSupabase.new(db)
	c.sign_in_anon()
	for i in 5:
		assert_eq(_join(c, "ちがう%d" % i, "き")["reason"], "bad_code")
	assert_eq(_join(c, "ひみつ", "き")["reason"], "rate_limited", "6th within a minute")
	db["now"] = float(db["now"]) + 61.0
	assert_true(_join(c, "ひみつ", "き")["ok"], "after a minute")

func test_not_member_and_offline() -> void:
	var c := FakeSupabase.new(db)
	c.sign_in_anon()
	assert_eq(_submit(c, _rec("found", "broken_tablet"))["reason"], "not_member")
	assert_eq(c.rpc_call("pull", {"p_world": wid, "p_since": 0})["data"], null)
	c.online = false
	assert_eq(c.rpc_call("settle", {"p_world": wid}), {"ok": false, "reason": "offline"})

func test_first_found_wins() -> void:
	var r := _submit(a, _rec("found", "broken_tablet"))
	assert_true(r["ok"])
	assert_eq(r["rec"]["actor"]["name"], "あお")
	assert_eq(r["rec"]["actor"]["kind"], "player")
	assert_true(int(r["rec"]["seq"]) > 0)
	assert_eq(_submit(b, _rec("found", "broken_tablet"))["reason"], "duplicate", "second finder")
	assert_eq(_pull(b).size(), 1)

func test_same_rid_returns_first_answer() -> void:
	var rec := _rec("found", "stone_circle")
	var first := _submit(a, rec)
	var again := _submit(a, rec)
	assert_true(again["ok"], "resend is ok")
	assert_eq(again["rec"]["seq"], first["rec"]["seq"])
	assert_eq(_pull(a).size(), 1, "no double")
	assert_eq(_submit(b, rec)["reason"], "invalid", "someone else's rid")

func test_study_busy_then_settle_once() -> void:
	assert_eq(_submit(a, _rec("study_start", "broken_tablet", {"duration": 10.0}))["reason"], "locked")
	_submit(a, _rec("found", "broken_tablet"))
	var r := _submit(a, _rec("study_start", "broken_tablet", {"duration": 10.0}))
	assert_true(r["ok"])
	assert_near(float(r["rec"]["data"]["ready_t"]), float(r["rec"]["t"]) + 10.0)
	assert_eq(_submit(b, _rec("study_start", "broken_tablet", {"duration": 5.0}))["reason"], "busy", "someone is studying it")
	assert_eq(_settle(b), 0, "not due yet")
	db["now"] = float(db["now"]) + 11.0
	assert_eq(_settle(b), 2, "study_done + listed")
	assert_eq(_settle(a), 0, "settle twice adds nothing")
	var recs := _pull(a)
	assert_eq(recs.map(func(x): return x["kind"]), ["found", "study_start", "study_done", "listed"])
	assert_eq(recs[3]["data"]["solver_name"], "あお")
	assert_eq(recs[3]["actor"]["kind"], "world")
	assert_eq(_submit(b, _rec("study_start", "broken_tablet", {"duration": 5.0}))["reason"], "duplicate", "already listed")
	var st := HistoryState.fold(recs)
	assert_eq(st["subjects"][&"broken_tablet"]["stage"], 3, "folds like the local history")

func test_routes_open_and_facility() -> void:
	for k in ["stone_circle", "broken_tablet"]:
		_submit(a, _rec("found", k))
		_submit(a, _rec("study_start", k, {"duration": 0.0}))
	assert_eq(_submit(a, _rec("route_walked", "wind_road"))["reason"], "locked")
	assert_eq(_settle(a), 4)
	db["now"] = float(db["now"]) + HistoryData.ROUTE_OPEN_DELAY
	assert_eq(_settle(a), 1, "route opens")
	assert_true(_submit(b, _rec("route_walked", "wind_road"))["ok"])
	assert_eq(_submit(b, _rec("route_walked", "wind_road"))["reason"], "duplicate")
	assert_true(_submit(a, _rec("route_walked", "wind_road"))["ok"], "each player walks once")
	db["now"] = float(db["now"]) + HistoryData.FACILITY_DELAY
	assert_eq(_settle(b), 1, "rest hut")
	assert_eq(_settle(b), 0)
	var st := HistoryState.fold(_pull(a))
	assert_true(st["routes"][&"wind_road"]["open"])
	assert_eq(st["routes"][&"wind_road"]["facility"], "rest_hut")

func test_persists_to_file() -> void:
	var path := "user://test_fake_supabase.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var c := FakeSupabase.open_file(path)
	var w := FakeSupabase.create_world(c.db, "w", "k")
	c.save_file()
	c.sign_in_anon()
	c.rpc_call("join_world", {"p_code": "k", "p_name": "て", "p_build": OnlineConfig.BUILD})
	var d := FakeSupabase.open_file(path)
	d.restore(c.session())
	assert_true(d.rpc_call("submit", {"p_world": w, "p_rec": _rec("found", "moon_drop")})["data"]["ok"], "member after reload")
	assert_eq(FakeSupabase.open_file(path).db["records"].size(), 1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func test_study_without_duration_is_invalid() -> void:
	_submit(a, _rec("found", "broken_tablet"))
	assert_eq(_submit(a, _rec("study_start", "broken_tablet"))["reason"], "invalid", "no duration")
	assert_eq(_submit(a, _rec("study_start", "broken_tablet", {"duration": "10"}))["reason"], "invalid", "not a number")
	assert_eq(_submit(a, _rec("study_start", "broken_tablet", {"duration": null}))["reason"], "invalid", "null")
	assert_true(_submit(a, _rec("study_start", "broken_tablet", {"duration": 10}))["ok"])

## A long frame (building the world) must not end a request at once (found on the real server).
func test_request_wait_ignores_long_frames() -> void:
	assert_near(SupabaseClient.wait_step(0.0, 9.0), SupabaseClient.MAX_STEP, 0.0001)
	assert_near(SupabaseClient.wait_step(1.0, 0.016), 1.016, 0.0001)
	var w := 0.0
	for i in 3:
		w = SupabaseClient.wait_step(w, 30.0)
	assert_true(w < SupabaseClient.TIMEOUT, "three long frames are not a timeout")
