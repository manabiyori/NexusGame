extends TestCase
## 8-7: saving and loading the world history.

var h: LocalHistoryService

func before_each() -> void:
	h = LocalHistoryService.new()

func after_each() -> void:
	h.free()

func test_round_trip() -> void:
	h.record_found(&"broken_tablet")
	h.record_found(&"stone_circle")
	h.start_study(&"broken_tablet")
	h.advance(100.0)
	h.npc["turn"] = 3
	h.set_rumors_on(false)
	var d := h.to_dict()
	var text := JSON.stringify(d)
	var h2 := LocalHistoryService.new()
	assert_true(h2.from_dict(JSON.parse_string(text)))
	assert_eq(h2.records().size(), h.records().size())
	assert_near(h2.now(), 100.0)
	assert_eq(h2.me()["id"], h.me()["id"])
	assert_eq(int(h2.npc["turn"]), 3)
	assert_eq(h2.rumors_on(), false)
	assert_true(h2.subject_info(&"broken_tablet")["studying"] != null)
	h2.advance(139.0)
	assert_eq(h2.stage_of(&"broken_tablet"), 1)
	h2.advance(2.0)
	assert_eq(h2.stage_of(&"broken_tablet"), 3)
	assert_true(h2.record_found(&"moon_drop")["ok"])
	var rids := {}
	for r in h2.records():
		assert_true(not rids.has(r["rid"]), "rid unique after reload")
		rids[r["rid"]] = true
	h2.free()

func test_broken_values() -> void:
	h.record_found(&"broken_tablet")
	var good: Dictionary = h.records()[0]
	var bad := [42, "x", {"kind": "found"}, good.duplicate(true), good.duplicate(true)]
	bad[3]["kind"] = "magic"
	var neg := good.duplicate(true)
	neg["rid"] = "zz-1"
	neg["t"] = -5
	var actor := good.duplicate(true)
	actor["rid"] = "zz-2"
	actor["actor"] = {"id": "npc:nobody", "name": "?", "kind": "npc"}
	var strt := good.duplicate(true)
	strt["rid"] = "zz-3"
	strt["t"] = "soon"
	var log := [good] + bad + [neg, actor, strt, good.duplicate(true)]
	assert_true(h.from_dict({"world": GameConfig.NEXUS_SEED, "clock": "late", "log": log, "npc": [], "me": 5}))
	assert_eq(h.records().size(), 1, "only the one good record (once)")
	assert_true(h.me()["id"].begins_with("p-"))
	assert_true(h.from_dict({"world": GameConfig.NEXUS_SEED}))
	assert_eq(h.records().size(), 0)
	assert_eq(h.from_dict({}), false)
	assert_eq(h.from_dict(null), false)

func test_other_world_not_used() -> void:
	h.record_found(&"broken_tablet")
	var d := h.to_dict()
	d["world"] = 123
	assert_eq(h.from_dict(d), false)
	assert_eq(h.records().size(), 0)

func test_backfill_once() -> void:
	var found := [[&"moon_drop", 1700000000], [&"broken_tablet", 1700000100], [&"mossling", 0]]
	assert_eq(h.backfill(found), 3)
	var recs := h.records()
	assert_eq(recs.size(), 4)
	assert_eq(recs.filter(func(r): return r["kind"] == "found").size(), 3)
	assert_eq(recs[0]["at"], 1700000000)
	assert_near(recs[1]["t"], 1.0)
	assert_eq(HistoryText.line(recs[3]), "世界年代記が書き始められた")
	assert_eq(h.records({"kinds": [&"study_done", &"listed", &"route_open"]}).size(), 0)
	assert_near(float(h.npc["start_t"]), 3.0 + 1800.0)
	assert_eq(h.backfill(found), 0, "never twice")
	var h2 := LocalHistoryService.new()
	h2.from_dict(JSON.parse_string(JSON.stringify(h.to_dict())))
	assert_eq(h2.backfill(found), 0)
	assert_eq(h2.records().size(), 4)
	h2.free()

func test_trim_keeps_important() -> void:
	h.record_found(&"broken_tablet")
	for i in 450:
		h.add_note(HistoryData.world_actor(), -1)
	assert_eq(h.records().size(), 400)
	assert_eq(h.records({"kinds": [&"found"]}).size(), 1)
