extends TestCase
## Online history (Task 4): choosing one's own world or the shared one; the histories never mix.

var h: Node
var db: Dictionary

func before_each() -> void:
	h = Node.new()
	h.set_script(WorldMode.LOCAL_SCRIPT)
	db = FakeSupabase.new_db()
	FakeSupabase.create_world(db, "かぞくの世界", "ひみつ")

func after_each() -> void:
	HistoryText.shared = false
	HistoryText.my_id = ""
	h.free()

func _joined_dict(name := "あお") -> Dictionary:
	var r := RemoteHistoryService.new()
	r.setup(FakeSupabase.new(db))
	var res: Dictionary = await r.join_world("ひみつ", name)
	assert_true(res["ok"], "join")
	var d := r.to_dict()
	r.free()
	return d

func test_old_save_is_local() -> void:
	var local := LocalHistoryService.new()
	local.record_found(&"broken_tablet")
	var extra := {"history": local.to_dict()}
	local.free()
	assert_eq(WorldMode.mode_of(extra), WorldMode.LOCAL)
	assert_eq(WorldMode.mode_of({"history_mode": "shared"}), WorldMode.LOCAL, "shared without a joined world")
	assert_eq(WorldMode.install(h, extra), WorldMode.LOCAL)
	assert_true(h is LocalHistoryService)
	assert_true(h.from_dict(extra["history"]))
	assert_eq(h.stage_of(&"broken_tablet"), 1)
	assert_eq(WorldMode.label(extra), "ひとりの世界")

func test_switching_keeps_histories_apart() -> void:
	var extra := {}
	WorldMode.install(h, extra)
	h.from_dict({"world": GameConfig.NEXUS_SEED})
	h.record_found(&"broken_tablet")
	WorldMode.store(h, extra)
	assert_true(WorldMode.choose(extra, WorldMode.SHARED, await _joined_dict()))
	# next start: the shared world
	assert_eq(WorldMode.install(h, extra, FakeSupabase.new(db)), WorldMode.SHARED)
	assert_true(h is RemoteHistoryService)
	assert_true(HistoryText.shared)
	assert_eq(HistoryText.my_id, h.me()["id"])
	assert_eq(h.stage_of(&"broken_tablet"), 0, "one's own finds are not in the shared world")
	h.client.restore(extra["shared_history"]["session"])
	h.record_found(&"moon_drop")
	await h.flush_now()
	WorldMode.store(h, extra)
	assert_eq(extra["history_mode"], "shared")
	assert_eq(WorldMode.label(extra), "みんなの世界：かぞくの世界")
	# back to one's own world
	assert_true(WorldMode.choose(extra, WorldMode.LOCAL))
	assert_eq(WorldMode.install(h, extra), WorldMode.LOCAL)
	assert_true(h is LocalHistoryService)
	assert_eq(h.get_child_count(), 0, "the connection is gone")
	assert_true(h.from_dict(extra["history"]))
	assert_eq(h.stage_of(&"broken_tablet"), 1)
	assert_eq(h.stage_of(&"moon_drop"), 0, "shared finds stay in the shared world")
	assert_eq(HistoryText.shared, false)
	# and the shared world kept its own
	WorldMode.choose(extra, WorldMode.SHARED)
	WorldMode.install(h, extra, FakeSupabase.new(db))
	assert_eq(h.stage_of(&"moon_drop"), 1)
	assert_eq(h.stage_of(&"broken_tablet"), 0)

func test_cannot_choose_shared_before_joining() -> void:
	var extra := {}
	assert_eq(WorldMode.choose(extra, WorldMode.SHARED), false)
	assert_eq(WorldMode.mode_of(extra), WorldMode.LOCAL)

func test_broken_shared_save_falls_back_to_local() -> void:
	var extra := {"history_mode": "shared", "shared_history": {"world_id": "x", "me": {"id": "nope"}, "world": GameConfig.NEXUS_SEED}}
	assert_eq(WorldMode.install(h, extra, FakeSupabase.new(db)), WorldMode.LOCAL)
	assert_true(h is LocalHistoryService)

func test_old_build_join_stays_local() -> void:
	for id in db["worlds"]:
		db["worlds"][id]["min_build"] = OnlineConfig.BUILD + 1
	var r := RemoteHistoryService.new()
	r.setup(FakeSupabase.new(db))
	var res: Dictionary = await r.join_world("ひみつ", "あお")
	assert_eq(res["reason"], "old_build")
	assert_true(RemoteHistoryService.join_message(res["reason"]).contains("新しい版を入れて"))
	assert_eq(r.joined(), false)
	var extra := {}
	assert_eq(WorldMode.choose(extra, WorldMode.SHARED, {}), false, "nothing to switch to")
	r.free()
	# another world shape (seed) is refused by the game itself
	var other := FakeSupabase.new_db()
	FakeSupabase.create_world(other, "べつ", "ひみつ", 12345)
	var r2 := RemoteHistoryService.new()
	r2.setup(FakeSupabase.new(other))
	assert_eq((await r2.join_world("ひみつ", "あお"))["reason"], "old_build")
	r2.free()

func test_first_join_sends_finds_with_one_notice() -> void:
	var extra := {"history_mode": "shared", "shared_history": await _joined_dict("みどり")}
	WorldMode.install(h, extra, FakeSupabase.new(db))
	h.client.restore(extra["shared_history"]["session"])
	assert_true(h.need_backfill)
	var told := [0]
	h.recorded.connect(func(_r): told[0] += 1)
	var n: int = h.send_backfill([[&"broken_tablet", 0], [&"moon_drop", 0], [&"sporelamp", 0]])
	assert_eq(n, 3)
	assert_eq(told[0], 0, "quiet")
	assert_eq(WorldMode.backfill_text(n), "あなたの 3 の発見を世界に記しました")
	await h.flush_now()
	assert_eq(db["records"].size(), 3)
	assert_eq(h.need_backfill, false)
	WorldMode.store(h, extra)
	assert_eq(extra["shared_history"]["need_backfill"], false, "only once")

func test_names_in_shared_world() -> void:
	HistoryText.shared = true
	HistoryText.my_id = "p-me"
	assert_eq(HistoryText.who({"id": "p-other", "name": "あお", "kind": "player"}), "あおさん")
	assert_eq(HistoryText.who({"id": "p-me", "name": "みどり", "kind": "player"}), "みどり")
	assert_eq(HistoryText.who({"id": "world", "name": "世界", "kind": "world"}), "世界")
	assert_true(HistoryText.is_me({"id": "p-me", "kind": "player"}))
	assert_eq(HistoryText.is_me({"id": "p-other", "kind": "player"}), false)
	var line := HistoryText.line({"kind": "found", "subject": "moon_drop", "actor": {"id": "p-other", "name": "あお", "kind": "player"}, "data": {}})
	assert_true(line.begins_with("あおさんが"), line)
	HistoryText.shared = false
	assert_true(HistoryText.is_me({"id": "p-other", "kind": "player"}), "local: the player is me")

func test_dev_join_args() -> void:
	var a := JoinWorldMenu.dev_args(PackedStringArray(["--save=x", "--shared-name=あおいろのたびびとさんです", "--shared-code=nexus-test-1"]))
	assert_eq(a["name"], "あおいろのたびびとさんで")
	assert_eq(a["code"], "nexus-test-1")
	var none := JoinWorldMenu.dev_args(PackedStringArray(["--save=x"]))
	assert_eq(none["code"], "")
	assert_eq(none["name"], "")

## The History autoload is ready before it becomes the shared service: its _process (the pull
## every 20 s) must be switched on by hand (found on the real server: others' news never came).
func test_shared_service_pulls_on_its_own() -> void:
	var extra := {}
	WorldMode.install(h, extra)
	assert_true(WorldMode.choose(extra, WorldMode.SHARED, await _joined_dict()))
	WorldMode.install(h, extra, FakeSupabase.new(db))
	assert_true(h.is_processing(), "the shared service processes")
