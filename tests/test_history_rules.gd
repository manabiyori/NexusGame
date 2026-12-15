extends TestCase
## 8-4: when research can start, and what an explorer takes up.

var h: LocalHistoryService

func before_each() -> void:
	h = LocalHistoryService.new()

func after_each() -> void:
	h.free()

func _ctx(lv := 5, items := {&"moss_tuft": 9, &"stone": 9, &"glow_spore": 9, &"wood": 9, &"dusk_feather": 9}, where := &"site", near := &"broken_tablet") -> Dictionary:
	return {"levels": {&"archaeo": lv, &"explore": lv, &"biology": lv}, "items": items, "in_dungeon": false, "where": where, "near": near}

func test_can_start_reasons() -> void:
	h.record_found(&"broken_tablet")
	h.record_found(&"stone_circle")
	h.record_found(&"sporelamp")
	var reasons := {}
	reasons["ok"] = HistoryRules.can_start(h, &"broken_tablet", _ctx())
	assert_true(reasons["ok"]["ok"])
	reasons["lv"] = HistoryRules.can_start(h, &"broken_tablet", _ctx(1))
	assert_eq(reasons["lv"]["reason"], "考古学 Lv2 で解明できる")
	reasons["items"] = HistoryRules.can_start(h, &"broken_tablet", _ctx(5, {&"moss_tuft": 1, &"stone": 2}))
	assert_eq(reasons["items"]["reason"], "素材が足りない（苔のかたまり あと2）")
	reasons["far"] = HistoryRules.can_start(h, &"broken_tablet", _ctx(5, _ctx()["items"], &"office", &""))
	assert_eq(reasons["far"]["reason"], "現地で始める（欠けた石板の近くへ）")
	reasons["office"] = HistoryRules.can_start(h, &"sporelamp", _ctx(5, _ctx()["items"], &"site", &"broken_tablet"))
	assert_eq(reasons["office"]["reason"], "里の記録所で始める")
	assert_true(HistoryRules.can_start(h, &"sporelamp", _ctx(5, _ctx()["items"], &"office", &""))["ok"])
	var dctx := _ctx()
	dctx["in_dungeon"] = true
	reasons["dungeon"] = HistoryRules.can_start(h, &"broken_tablet", dctx)
	assert_eq(reasons["dungeon"]["reason"], "ダンジョンの中では始められない")
	reasons["unfound"] = HistoryRules.can_start(h, &"old_aqueduct", _ctx(5, _ctx()["items"], &"site", &"old_aqueduct"))
	h.start_study(&"stone_circle")
	reasons["seat"] = HistoryRules.can_start(h, &"broken_tablet", _ctx())
	assert_eq(reasons["seat"]["reason"], "研究席がいっぱい（環状列石の祭壇を研究中）")
	h.advance(300.0)
	reasons["done"] = HistoryRules.can_start(h, &"stone_circle", _ctx(5, _ctx()["items"], &"site", &"stone_circle"))
	assert_eq(reasons["done"]["reason"], "もう解明した")
	h.start_study(&"broken_tablet", HistoryData.npc_actor("npc:setsu"))
	reasons["npc"] = HistoryRules.can_start(h, &"broken_tablet", _ctx())
	assert_true(reasons["npc"]["ok"] and reasons["npc"]["yield"])
	assert_true(reasons["npc"]["reason"].begins_with("セツが研究中（あと 約12分）"), reasons["npc"]["reason"])
	var texts := {}
	for k in reasons:
		if k != "ok":
			texts[reasons[k]["reason"]] = true
	assert_eq(texts.size(), reasons.size() - 1, "every reason reads differently")

func test_npc_waits_for_grace() -> void:
	h.record_found(&"broken_tablet")
	var poor := _ctx(1, {})
	assert_eq(HistoryRules.npc_pick(h, "npc:setsu", poor), &"")
	h.dev_advance(3599.0)
	assert_eq(HistoryRules.npc_pick(h, "npc:setsu", poor), &"")
	h.dev_advance(2.0)
	assert_eq(HistoryRules.npc_pick(h, "npc:setsu", poor), &"broken_tablet")
	assert_eq(HistoryRules.npc_pick(h, "npc:setsu", _ctx()), &"", "the player is ready: twice the grace")
	h.dev_advance(3600.0)
	assert_eq(HistoryRules.npc_pick(h, "npc:setsu", _ctx()), &"broken_tablet")

func test_npc_picks_hardest_and_limits() -> void:
	for id in [&"broken_tablet", &"stone_circle", &"old_aqueduct", &"sky_obelisk", &"giant_tree", &"singing_sandbar", &"firefly_bulb", &"sporelamp"]:
		h.record_found(id)
	h.dev_advance(3700.0)
	var poor := _ctx(1, {})
	assert_eq(HistoryRules.npc_pick(h, "npc:setsu", poor), &"sky_obelisk", "highest level first")
	assert_eq(HistoryRules.npc_pick(h, "npc:yorune", poor), &"firefly_bulb", "same level: smaller number")
	h.start_study(&"sky_obelisk", HistoryData.npc_actor("npc:setsu"))
	assert_eq(HistoryRules.npc_pick(h, "npc:mirma", poor), &"", "one at a time")
	h.dev_advance(1500.0)
	h.start_study(&"old_aqueduct", HistoryData.npc_actor("npc:setsu"))
	h.dev_advance(1100.0)
	h.start_study(&"firefly_bulb", HistoryData.npc_actor("npc:yorune"))
	h.dev_advance(800.0)
	assert_eq(h.npc_solves(), 3)
	assert_eq(HistoryRules.npc_pick(h, "npc:mirma", poor), &"", "at most a third")
	assert_eq(h.start_study(&"giant_tree", HistoryData.npc_actor("npc:mirma"))["reason"], "busy")

func test_npc_skips_what_the_player_started() -> void:
	h.record_found(&"broken_tablet")
	h.record_found(&"stone_circle")
	h.start_study(&"stone_circle")
	h.dev_advance(3700.0)
	assert_eq(HistoryRules.npc_pick(h, "npc:setsu", _ctx(1, {})), &"broken_tablet")

func test_npc_never_picks_unfound() -> void:
	h.dev_advance(20000.0)
	for e in HistoryData.EXPLORERS:
		assert_eq(HistoryRules.npc_pick(h, e["id"], _ctx(1, {})), &"")

func test_player_takes_over() -> void:
	h.record_found(&"broken_tablet")
	h.dev_advance(3700.0)
	h.start_study(&"broken_tablet", HistoryData.npc_actor("npc:setsu"))
	var r := h.start_study(&"broken_tablet")
	assert_true(r["ok"])
	assert_eq(h.records({"kinds": [&"study_yield"]}).size(), 1)
	h.dev_advance(250.0)
	assert_eq(h.subject_info(&"broken_tablet")["solver"], h.me()["id"])
	assert_eq(h.npc_solves(), 0)
