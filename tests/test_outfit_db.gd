extends TestCase

func test_every_armor_has_existing_parts_for_both_sexes() -> void:
	for id in ItemDB.of_kind(&"armor"):
		for s in [&"male", &"female"]:
			var parts := OutfitDb.parts(s, id)
			assert_true(parts.size() >= 4, "%s %s has a full outfit" % [s, id])
			for p in parts:
				assert_true(FileAccess.file_exists(HeroModel.OUTFIT_DIR % p), p)

func test_unknown_armor_falls_back_to_starter() -> void:
	assert_eq(OutfitDb.parts(&"female", &"nope"), OutfitDb.parts(&"female", &"traveler_coat"))
	assert_eq(OutfitDb.tint(&"nope"), Color.WHITE)
