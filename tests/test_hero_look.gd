extends TestCase

func test_defaults_and_round_trip() -> void:
	var a := HeroLook.new()
	assert_eq(a.sex, &"male")
	a.sex = &"female"
	a.hair = 2
	a.hair_color = 3
	var b := HeroLook.new()
	b.from_dict(a.to_dict())
	assert_eq(b.sex, &"female")
	assert_eq(b.hair, 2)
	assert_eq(b.hair_color, 3)

func test_bad_dict_falls_back_to_defaults() -> void:
	var b := HeroLook.new()
	b.from_dict({"sex": "dragon", "hair": 99, "hair_color": -4})
	assert_eq(b.sex, &"male")
	assert_eq(b.hair, 0)
	assert_eq(b.hair_color, 0)

func test_hair_options_exist_for_both() -> void:
	for s in [&"male", &"female"]:
		assert_true(HeroLook.hair_options(s).size() >= 3, "three styles each")
		for h in HeroLook.hair_options(s):
			assert_true(FileAccess.file_exists("res://assets/characters/hero/hair/%s.gltf" % h), h)
	assert_true(HeroLook.HAIR_COLORS.size() >= 5)
