extends TestCase
## 4-4 生態系の出来事が世界年代記に載る（ecology）。

var h: LocalHistoryService

func before_each() -> void:
	h = LocalHistoryService.new()

func after_each() -> void:
	h.free()

func test_add_and_read() -> void:
	for what in ["shrunk", "grew", "tame_wild", "nushi_seen", "nushi_down"]:
		var r := h.add_ecology(what, &"mossling", &"ne", 2)
		assert_true(r["ok"], what)
		var line := HistoryText.line(r["rec"])
		assert_true(not line.contains("%") and not line.contains("{") and not line.contains("読めない"), line)
		assert_true(line.contains("苔"), line)
	var r2 := h.add_ecology("new_species", &"evemoth", &"n", 0)
	assert_true(HistoryText.line(r2["rec"]).contains("宵蛾"))
	assert_true(HistoryText.line(h.add_ecology("grew", &"thornback", &"sw", 1)["rec"]).contains("南西の里から歩いて少しの所で"))

func test_invalid_is_refused() -> void:
	assert_true(not h.add_ecology("nope", &"mossling", &"n", 0)["ok"])
	assert_true(not h.add_ecology("grew", &"nobody", &"n", 0)["ok"])
	assert_true(not h.add_ecology("grew", &"mossling", &"up", 0)["ok"])

func test_kept_and_saved() -> void:
	assert_true(&"ecology" in HistoryData.KEEP_KINDS, "never trimmed")
	h.add_ecology("grew", &"mossling", &"e", 1)
	var h2 := LocalHistoryService.new()
	assert_true(h2.from_dict(JSON.parse_string(JSON.stringify(h.to_dict()))))
	assert_eq(h2.records({"kinds": [&"ecology"]}).size(), 1)
	h2.free()
