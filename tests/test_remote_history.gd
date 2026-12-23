extends TestCase
## Online history (Task 3): two RemoteHistoryService (two players) on one FakeSupabase.

var db: Dictionary
var a: RemoteHistoryService
var b: RemoteHistoryService
var got := {}

func before_each() -> void:
	db = FakeSupabase.new_db()
	FakeSupabase.create_world(db, "かぞくの世界", "ひみつ")
	a = await _player("あお")
	b = await _player("みどり")
	got = {"a_stage": [], "b_stage": [], "b_rejected": [], "b_synced": 0, "b_caught": [], "b_recorded": 0, "b_open": []}
	a.stage_changed.connect(func(s, st, _r): got["a_stage"].append([s, st]))
	b.stage_changed.connect(func(s, st, _r): got["b_stage"].append([s, st]))
	b.rejected.connect(func(rec, reason, text): got["b_rejected"].append([rec["kind"], reason, text]))
	b.synced.connect(func(): got["b_synced"] += 1)
	b.caught_up.connect(func(recs): got["b_caught"].append(recs.size()))
	b.recorded.connect(func(_r): got["b_recorded"] += 1)
	b.route_opened.connect(func(r, v): got["b_open"].append([r, v]))

func after_each() -> void:
	for h in [a, b]:
		if is_instance_valid(h):
			h.free()

func _player(name: String, p_db := {}) -> RemoteHistoryService:
	var h := RemoteHistoryService.new()
	h.setup(FakeSupabase.new(db if p_db.is_empty() else p_db))
	var r: Dictionary = await h.join_world("ひみつ", name)
	assert_true(r["ok"], "join " + name)
	return h

func _server_rids() -> Array:
	return db["records"].map(func(r): return r["rid"])

func _tick(sec: float) -> void:
	db["now"] = float(db["now"]) + sec

func test_join_sets_me() -> void:
	assert_eq(a.me()["name"], "あお")
	assert_true(a.me()["id"].begins_with("p-"))
	assert_true(a.me()["id"] != b.me()["id"])
	assert_true(a.need_backfill, "finds of the save are sent after joining")
	assert_eq(a.simulates_npcs(), false)
	var c := RemoteHistoryService.new()
	c.setup(FakeSupabase.new(db))
	assert_eq((await c.join_world("ちがう", "き"))["reason"], "bad_code")
	c.free()

func test_solve_reaches_the_other() -> void:
	assert_true(a.record_found(&"broken_tablet")["ok"])
	assert_eq(a.pending_count(), 1)
	await a.flush_now()
	assert_eq(a.pending_count(), 0)
	assert_true(a.records()[0]["seq"] < RemoteHistoryService.PENDING_SEQ, "server seq after the answer")
	assert_true(a.start_study(&"broken_tablet", {}, 30.0)["ok"])
	await a.sync_now()
	await b.sync_now()
	assert_eq(b.stage_of(&"broken_tablet"), 1)
	assert_true(b.subject_info(&"broken_tablet")["studying"] != null, "b sees a's research")
	assert_eq(b.free_slots(), 1, "a's research does not take b's seat")
	assert_eq(HistoryRules.can_start(b, &"broken_tablet", {"levels": {&"archaeo": 9}, "items": {&"moss_tuft": 9, &"stone": 9}, "where": &"site", "near": &"broken_tablet"})["ok"], false)
	_tick(31.0)
	got["b_stage"].clear()
	await b.sync_now() # b's pull settles a's research
	assert_eq(b.stage_of(&"broken_tablet"), 3)
	assert_eq(got["b_stage"], [[&"broken_tablet", 3]])
	assert_eq(b.subject_info(&"broken_tablet")["solver_name"], "あお")
	got["a_stage"].clear()
	await a.sync_now()
	assert_eq(got["a_stage"], [[&"broken_tablet", 3]])
	assert_eq(a.subject_info(&"broken_tablet")["solver"], a.me()["id"], "the banner is a's")

func test_busy_is_rolled_back() -> void:
	a.record_found(&"broken_tablet")
	await a.flush_now()
	await b.sync_now()
	assert_true(a.start_study(&"broken_tablet", {}, 60.0)["ok"])
	await a.flush_now()
	# b has not heard of a's research yet: its own start shows at once, then the server says busy
	assert_true(b.start_study(&"broken_tablet", {}, 60.0)["ok"])
	assert_eq(b.subject_info(&"broken_tablet")["studying"]["actor"]["id"], b.me()["id"], "provisional")
	await b.flush_now()
	assert_eq(b.pending_count(), 0)
	assert_eq(got["b_rejected"].size(), 1, "told once")
	assert_eq(got["b_rejected"][0][1], "busy")
	assert_true(got["b_rejected"][0][2].begins_with("あおさんが先に"), got["b_rejected"][0][2])
	assert_eq(b.subject_info(&"broken_tablet")["studying"]["actor"]["id"], a.me()["id"], "a is the one studying")
	assert_eq(b.records().map(func(r): return r["rid"]), _server_rids(), "b's chronicle is the server's")
	assert_eq(HistoryState.fold(b.records())["subjects"], HistoryState.fold(a.records())["subjects"], "same state")
	await b.sync_now()
	assert_eq(got["b_rejected"].size(), 1, "not told again")

func test_found_duplicate_message() -> void:
	a.record_found(&"moon_drop")
	await a.flush_now()
	b.record_found(&"moon_drop")
	await b.flush_now()
	assert_eq(got["b_rejected"].size(), 1)
	assert_eq(got["b_rejected"][0][1], "duplicate")
	assert_true(got["b_rejected"][0][2].contains("あおさんが先に"), got["b_rejected"][0][2])
	assert_eq(b.subject_info(&"moon_drop")["found_by"], a.me()["id"])

func test_offline_outbox_sent_once() -> void:
	a.client.online = false
	assert_true(a.record_found(&"stone_circle")["ok"], "play goes on offline")
	await a.sync_now()
	assert_eq(a.is_online(), false)
	assert_eq(a.pending_count(), 1)
	assert_eq(a.stage_of(&"stone_circle"), 1, "shown locally")
	a.client.online = true
	await a.sync_now()
	assert_eq(a.is_online(), true)
	assert_eq(a.pending_count(), 0)
	await a.sync_now()
	assert_eq(_server_rids().size(), 1, "sent once")
	assert_eq(a.records().size(), 1)

func test_closed_while_sending() -> void:
	a.record_found(&"stone_circle")
	var saved := a.to_dict() # saved with the record still in the outbox
	assert_eq(saved["outbox"].size(), 1)
	await a.flush_now() # ...the server got it, but the game was closed before the answer
	var again := RemoteHistoryService.new()
	again.setup(FakeSupabase.new(db))
	assert_true(again.from_dict(saved))
	assert_eq(again.pending_count(), 1)
	assert_eq(again.stage_of(&"stone_circle"), 1)
	await again.sync_now()
	assert_eq(again.pending_count(), 0)
	assert_eq(_server_rids().size(), 1, "the same rid is not stored twice")
	assert_eq(again.records().size(), 1)
	assert_true(again.record_found(&"moon_drop")["ok"])
	await again.flush_now()
	assert_eq(_server_rids().size(), 2, "the counter goes on (no rid clash)")
	again.free()

func test_fifty_records_one_notice() -> void:
	await b.sync_now()
	var saved := b.to_dict()
	b.free()
	for i in 50:
		a.add_ecology("grew", &"mossling", &"n", 1)
	await a.flush_now()
	assert_eq(_server_rids().size(), 50)
	b = RemoteHistoryService.new()
	b.setup(FakeSupabase.new(db))
	b.synced.connect(func(): got["b_synced"] += 1)
	b.caught_up.connect(func(recs): got["b_caught"].append(recs.size()))
	b.recorded.connect(func(_r): got["b_recorded"] += 1)
	got["b_synced"] = 0
	assert_true(b.from_dict(saved))
	await b.sync_now()
	assert_eq(got["b_synced"], 1)
	assert_eq(got["b_caught"], [50], "one notice for 50")
	assert_eq(got["b_recorded"], 0, "no toast each")
	assert_eq(b.records().size(), 50)

func test_play_time_news_one_by_one() -> void:
	await b.sync_now()
	a.record_found(&"moon_drop")
	await a.flush_now()
	got["b_stage"].clear()
	await b.sync_now()
	assert_eq(got["b_stage"], [[&"moon_drop", 1]])
	assert_eq(got["b_caught"], [])

func test_advance_does_nothing_and_route_variant() -> void:
	var n := a.records().size()
	a.advance(1000.0)
	assert_eq(a.records().size(), n)
	b.variant_resolver = func(_r): return "bridge"
	for k in [&"stone_circle", &"broken_tablet"]:
		a.record_found(k)
		assert_true(a.start_study(k, {}, 0.0)["ok"], "one seat: one at a time")
		await a.sync_now()
	assert_eq(a.stage_of(&"broken_tablet"), 3)
	_tick(HistoryData.ROUTE_OPEN_DELAY + 1.0)
	await b.sync_now()
	await b.sync_now()
	assert_true(b.route_info(&"wind_road")["open"])
	assert_eq(b.route_info(&"wind_road")["variant"], "bridge", "variant from the local terrain")
	assert_true(b.record_walked(&"wind_road")["ok"])
	await b.flush_now()
	await a.sync_now()
	assert_true(a.record_walked(&"wind_road")["ok"], "a walks it too (one each)")
	assert_eq(a.record_walked(&"wind_road")["reason"], "duplicate")

func test_backfill_quiet() -> void:
	a.record_found(&"moon_drop")
	await a.flush_now()
	await b.sync_now()
	got["b_recorded"] = 0
	var n := b.send_backfill([[&"moon_drop", 0], [&"stone_circle", 0], [&"sporelamp", 0], [&"not_a_thing", 0]])
	assert_eq(n, 2, "a's find stays a's; unknown ids skipped")
	assert_eq(got["b_recorded"], 0, "quiet")
	assert_eq(b.need_backfill, false)
	await b.flush_now()
	assert_eq(b.pending_count(), 0)
	assert_eq(_server_rids().size(), 3)

func test_old_build_blocks_writes() -> void:
	for id in db["worlds"]:
		db["worlds"][id]["min_build"] = OnlineConfig.BUILD + 1
	var blocked := []
	a.blocked.connect(func(r): blocked.append(r))
	a.record_found(&"moon_drop")
	await a.flush_now()
	assert_eq(blocked, ["old_build"])
	assert_eq(a.blocked_reason(), "old_build")
	assert_eq(a.pending_count(), 1, "kept, not written")
	assert_eq(_server_rids().size(), 0)

func test_chronicle_order_after_pull_and_reload() -> void:
	# b writes first (provisional), then takes a's earlier records: server order, mine last
	a.record_found(&"moon_drop")
	a.record_found(&"stone_circle")
	await a.flush_now()
	b.record_found(&"broken_tablet")
	assert_eq(b.records()[0]["subject"], "broken_tablet", "provisional")
	b.record_found(&"sporelamp") # still provisional while offline
	b.client.online = false
	await b.sync_now()
	b.client.online = true
	await b.sync_now()
	var seqs := b.records().map(func(r): return int(r["seq"]))
	var sorted := seqs.duplicate()
	sorted.sort()
	assert_eq(seqs, sorted, "seq order")
	assert_eq(b.records().map(func(r): return r["subject"]), ["moon_drop", "stone_circle", "broken_tablet", "sporelamp"])
	b.record_found(&"firefly_bulb") # provisional again: last
	var saved := b.to_dict()
	var again := RemoteHistoryService.new()
	again.setup(FakeSupabase.new(db))
	again.from_dict(saved)
	assert_eq(again.records().map(func(r): return r["subject"]), ["moon_drop", "stone_circle", "broken_tablet", "sporelamp", "firefly_bulb"], "same after reload")
	assert_eq(again.records()[-1]["seq"] > RemoteHistoryService.PENDING_SEQ, true, "provisional last")
	again.free()

## A save lost after sending (the game was closed before it saved): the counter of record ids
## must not start again at 1, or a new record takes the id of an old one (found on the real server).
func test_counter_follows_own_records_in_save() -> void:
	assert_true(a.record_found(&"broken_tablet")["ok"])
	assert_true(a.record_found(&"moon_drop")["ok"])
	await a.flush_now()
	var d := a.to_dict()
	d["counter"] = 0 # the old save
	var a2 := RemoteHistoryService.new()
	a2.setup(FakeSupabase.new(db))
	assert_true(a2.from_dict(d))
	assert_true(a2.record_found(&"stone_circle")["ok"])
	assert_eq(a2.stage_of(&"stone_circle"), 1, "the new find counts")
	await a2.flush_now()
	assert_eq(a2.pending_count(), 0)
	assert_true(db["records"].any(func(r): return r["kind"] == "found" and r["subject"] == "stone_circle"), "on the server")
	a2.free()

func test_counter_follows_own_records_pulled() -> void:
	assert_true(a.record_found(&"broken_tablet")["ok"])
	await a.flush_now()
	var d := a.to_dict()
	d["counter"] = 0
	d["log"] = [] # nothing kept: the records come back from the server
	d["seq"] = 0
	var a2 := RemoteHistoryService.new()
	a2.setup(FakeSupabase.new(db))
	assert_true(a2.from_dict(d))
	await a2.sync_now()
	assert_true(a2.record_found(&"stone_circle")["ok"])
	await a2.flush_now()
	assert_true(db["records"].any(func(r): return r["kind"] == "found" and r["subject"] == "stone_circle"), "on the server")
	a2.free()

## Sent before the pull (the save was lost): the server answers with the old record of that id;
## the record is sent again under a new id instead of being taken for the old one.
func test_taken_id_is_sent_again() -> void:
	assert_true(a.record_found(&"broken_tablet")["ok"])
	await a.flush_now()
	var d := a.to_dict()
	d["counter"] = 0
	d["log"] = []
	d["seq"] = 0
	var a2 := RemoteHistoryService.new()
	a2.setup(FakeSupabase.new(db))
	assert_true(a2.from_dict(d))
	assert_true(a2.record_found(&"stone_circle")["ok"])
	await a2.flush_now()
	assert_eq(a2.pending_count(), 0)
	assert_true(db["records"].any(func(r): return r["kind"] == "found" and r["subject"] == "stone_circle"), "on the server")
	await a2.sync_now()
	assert_eq(a2.stage_of(&"stone_circle"), 1)
	assert_eq(a2.stage_of(&"broken_tablet"), 1)
	assert_eq(a2.records({"kinds": [&"found"]}).size(), 2, "no doubles")
	a2.free()

## The same, when the old record comes back in a pull before the new one is sent.
func test_taken_id_seen_in_pull_first() -> void:
	assert_true(a.record_found(&"broken_tablet")["ok"])
	await a.flush_now()
	var d := a.to_dict()
	d["counter"] = 0
	d["log"] = []
	d["seq"] = 0
	var a2 := RemoteHistoryService.new()
	a2.setup(FakeSupabase.new(db))
	assert_true(a2.from_dict(d))
	assert_true(a2.record_found(&"stone_circle")["ok"])
	await a2.call("_pull_new", false)
	assert_eq(a2.stage_of(&"stone_circle"), 1, "still found (waiting to be sent)")
	assert_eq(a2.stage_of(&"broken_tablet"), 1)
	await a2.flush_now()
	assert_true(db["records"].any(func(r): return r["kind"] == "found" and r["subject"] == "stone_circle"), "on the server")
	await a2.sync_now()
	assert_eq(a2.records({"kinds": [&"found"]}).size(), 2, "no doubles")
	a2.free()
