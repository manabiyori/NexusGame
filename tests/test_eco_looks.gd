extends TestCase
## 4-4 宵蛾と、姿（小型・大型・人慣れ・主）の見た目。

func _count(n: Node, cls: String) -> int:
	var c := 1 if n.is_class(cls) else 0
	for ch in n.get_children():
		c += _count(ch, cls)
	return c

func _free(v: Dictionary) -> void:
	(v["root"] as Node).free()

func test_evemoth_species() -> void:
	assert_true(&"evemoth" in MonsterDB.ids())
	assert_true(not &"evemoth" in MonsterDB.OVERWORLD, "not in the camp lottery")
	var s := MonsterDB.spec(&"evemoth", 1)
	assert_eq(s.hp, 18)
	assert_eq(s.attack, 8)
	assert_true(s.speed > 0.0 and s.windup > 0.0)
	assert_eq(s.drop, &"moth_dust")
	assert_eq(MonsterDB.spec(&"evemoth", 4).hp, 37)
	assert_true(&"evemoth" in StudyData.SPECIES)
	assert_eq(ItemDB.get_item(&"moth_dust").name, "蛾の鱗粉")
	assert_eq(ItemDB.get_item(&"moth_dust").sell, 6)
	assert_true(BaseData.NOTES.has(&"evemoth"))
	assert_true(&"moth_dust" in BaseData.ANALYZE_ITEMS)

func test_evemoth_looks() -> void:
	var v := MonsterVisuals.build(&"evemoth", 2)
	for k in ["body", "wing_l", "wing_r"]:
		assert_true(v["parts"].has(k), k)
	assert_true(v["tint"].size() >= 1)
	assert_true(v["height"] > 0.0 and v["radius"] > 0.0)
	assert_eq(_count(v["root"], "OmniLight3D"), 0, "no lights")
	_free(v)

func test_no_traits_is_unchanged() -> void:
	for id in EcoData.SPECIES:
		var a := MonsterVisuals.build(id, 2)
		var b := MonsterVisuals.build(id, 2, {})
		assert_eq(_count(a["root"], "MeshInstance3D"), _count(b["root"], "MeshInstance3D"), String(id))
		_free(a)
		_free(b)

func test_forms_build_and_stay_light() -> void:
	var looks := [{"v": -1.0, "m": 0.0, "nushi": false}, {"v": 1.0, "m": 0.0, "nushi": false},
		{"v": 0.0, "m": 1.0, "nushi": false}, {"v": 1.0, "m": 0.6, "nushi": true}]
	for id in EcoData.SPECIES:
		var base := MonsterVisuals.build(id, 3)
		var meshes := _count(base["root"], "MeshInstance3D")
		var lights := _count(base["root"], "OmniLight3D")
		for t in looks:
			var v := MonsterVisuals.build(id, 3, t)
			assert_true(v.has("root") and v["parts"].has("body") and not v["tint"].is_empty(), "%s %s" % [id, t])
			assert_true(_count(v["root"], "MeshInstance3D") <= meshes + 9, "%s at most +9 meshes" % id)
			assert_eq(_count(v["root"], "OmniLight3D"), lights, "no new lights")
			for mat in v["tint"]:
				assert_true((mat as StandardMaterial3D).emission_enabled, "windup flash still works")
			if t["nushi"]:
				assert_true(v["parts"].has("crown"), "the 主 wears a crown")
			_free(v)
		_free(base)

func test_big_has_more_decor_and_other_colour() -> void:
	var a := MonsterVisuals.build(&"mossling", 3)
	var b := MonsterVisuals.build(&"mossling", 3, {"v": 1.0, "m": 0.0, "nushi": false})
	assert_true(_count(b["root"], "MeshInstance3D") > _count(a["root"], "MeshInstance3D"), "flowers")
	assert_true((a["tint"][0] as StandardMaterial3D).albedo_color != (b["tint"][0] as StandardMaterial3D).albedo_color)
	_free(a)
	_free(b)
