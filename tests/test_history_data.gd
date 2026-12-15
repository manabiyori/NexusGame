extends TestCase
## 8-1: the tables of the world history.

func test_subjects_exist_and_are_sane() -> void:
	var seen := {}
	for s in HistoryData.SUBJECTS:
		var id: StringName = s["id"]
		assert_true(not seen.has(id), "unique %s" % id)
		seen[id] = true
		if s["kind"] == &"creature":
			assert_true(MonsterDB.BASE.has(id), "%s is a species" % id)
		else:
			assert_true(HistoryData.discovery_defs().has(id), "%s is a discovery" % id)
			assert_eq(HistoryData.discovery_defs()[id].category, s["kind"], "%s kind" % id)
		for item in s["cost"]:
			assert_true(ItemDB.has(item), "%s material %s" % [id, item])
		var total := 0
		for item in s["cost"]:
			total += s["cost"][item]
		assert_true(total >= 3 and total <= 8, "%s materials 3-8 (the table gives the aqueduct 8)" % id)
		assert_true(s["lv"] >= 1 and s["lv"] <= 10)
		assert_true(s["study"] in [&"explore", &"biology", &"archaeo"])
		assert_true(s["learned"] != "")
	assert_eq(seen.size(), 9)

func test_routes_keys_and_explorers() -> void:
	var ids := {}
	for r in HistoryData.ROUTES:
		assert_true(not ids.has(r["id"]))
		ids[r["id"]] = true
		var keys := {}
		for k in r["keys"]:
			assert_true(not HistoryData.subject(k).is_empty(), "%s key %s" % [r["id"], k])
			assert_true(not keys.has(k))
			keys[k] = true
		assert_true(not HistoryData.subject(r["target"]).is_empty())
	assert_eq(ids.size(), 4)
	var names := {}
	var eids := {}
	for e in HistoryData.EXPLORERS:
		assert_true(not names.has(e["name"]) and not eids.has(e["id"]))
		names[e["name"]] = true
		eids[e["id"]] = true
		assert_eq(HistoryData.NOTES[e["id"]].size(), 3)
	assert_eq(eids.size(), 4)

func test_rumor_pool_has_no_landmarks() -> void:
	for id in HistoryData.discovery_defs():
		if HistoryData.is_landmark(id):
			assert_true(HistoryData.discovery_defs()[id].placement in Discoverable.LANDMARKS)
	assert_true(HistoryData.is_landmark(&"stone_circle"))
	assert_true(not HistoryData.is_landmark(&"broken_tablet"))

func _rec(kind: String, subject: String, actor: Dictionary, data := {}) -> Dictionary:
	return {"kind": kind, "subject": subject, "actor": actor, "data": data, "t": 10.0}

func test_every_text_is_filled() -> void:
	var me := {"id": "p-12345678", "name": "あなた", "kind": "player"}
	var npc := HistoryData.npc_actor("npc:setsu")
	var w := HistoryData.world_actor()
	var lines := []
	for s in HistoryData.SUBJECTS:
		var id := String(s["id"])
		lines.append(HistoryText.line(_rec("found", id, me)))
		lines.append(HistoryText.line(_rec("study_start", id, npc)))
		lines.append(HistoryText.line(_rec("study_yield", id, npc, {"to": me["id"]})))
		lines.append(HistoryText.line(_rec("study_done", id, me)))
		lines.append(HistoryText.line(_rec("listed", id, w, {"solver": me["id"], "solver_name": "あなた"})))
	for r in HistoryData.ROUTES:
		var id := String(r["id"])
		lines.append(HistoryText.line(_rec("route_open", id, w, {"variant": "bridge"})))
		lines.append(HistoryText.line(_rec("route_open", id, w, {"variant": "trail"})))
		lines.append(HistoryText.line(_rec("route_walked", id, npc)))
		lines.append(HistoryText.line(_rec("facility_built", id, w, {"facility": r["facility"]})))
	for d in HistoryData.DIRS:
		for b in 4:
			lines.append(HistoryText.line(_rec("rumor", "moon_drop", npc, {"dir": String(d), "band": b})))
	for e in HistoryData.EXPLORERS:
		for i in 3:
			lines.append(HistoryText.line(_rec("note", "", HistoryData.npc_actor(e["id"]), {"line": i})))
	lines.append(HistoryText.line(_rec("note", "", w, {"line": -1})))
	lines.append(HistoryText.line(_rec("milestone", "", me, {"what": "boss", "id": "big_forest"})))
	lines.append(HistoryText.line(_rec("milestone", "", me, {"what": "base", "id": ""})))
	for l in lines:
		assert_true(l.length() > 4, "filled: %s" % l)
		assert_true(not l.contains("%") and not l.contains("{") and not l.contains("読めない"), "no holes: %s" % l)
	assert_eq(HistoryText.line(_rec("note", "", w, {"line": -1})), "世界年代記が書き始められた")

func test_time_scale_and_days() -> void:
	assert_near(HistoryData.duration(&"broken_tablet"), 240.0)
	assert_near(HistoryData.duration(&"broken_tablet", true), 720.0)
	assert_near(HistoryData.duration(&"broken_tablet", false, true), 180.0)
	HistoryData.TIME_SCALE = 0.5
	assert_near(HistoryData.duration(&"broken_tablet"), 120.0)
	HistoryData.TIME_SCALE = 1.0
	assert_eq(HistoryData.day_of(0.0), 1)
	assert_eq(HistoryData.day_of(1200.0), 2)
	assert_eq(HistoryData.dir_between(Vector3.ZERO, Vector3(0, 0, -10)), &"n")
	assert_eq(HistoryData.dir_between(Vector3.ZERO, Vector3(10, 0, 0)), &"e")
	assert_eq(HistoryData.dir_between(Vector3.ZERO, Vector3(10, 0, 10)), &"se")
