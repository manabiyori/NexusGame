class_name RealmLoot
extends RefCounted
## What a realm chest holds (9-3): coins by the part's strength, healing, the realm's materials;
## the deepest chest (behind the guardian) adds an elixir, maybe a feather and maybe smithy gear.
## Deterministic per chest.

const MATERIALS := {&"sky": [&"cloud_cotton", &"gale_feather", &"sky_crystal"], &"deep": [&"thin_fin", &"lure_pearl", &"whorl_shell"],
	&"city": [&"lore_thread", &"old_gear"]}
const GEAR := {&"sky": [&"galefeather_blade", &"cloudcotton_cloak"], &"deep": [&"tidebone_sword", &"abyssscale_mail"],
	&"city": [&"weaver_needle", &"mended_mail"]}
const GEAR_COINS := 300 ## instead of gear already owned

## `owned`: Callable(id) -> bool (gear the player has), or an empty Callable.
static func roll(kind: StringName, big: bool, tier: int, seed: int, owned := Callable()) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var items: Array = []
	var coins := 0
	if big:
		coins = 50 * tier + rng.randi_range(0, 22 * tier)
		items.append(&"forest_elixir")
		if rng.randf() < 0.5:
			items.append(&"return_feather")
		var gear: Array = GEAR.get(kind, [])
		if not gear.is_empty() and rng.randf() < 0.4:
			var g: StringName = gear[rng.randi_range(0, gear.size() - 1)]
			if owned.is_valid() and owned.call(g):
				coins += GEAR_COINS
			else:
				items.append(g)
	else:
		coins = 14 * tier + rng.randi_range(0, 9 * tier)
		for i in rng.randi_range(1, 2):
			items.append(&"heal_herb")
		var mats: Array = MATERIALS.get(kind, [])
		if not mats.is_empty() and rng.randf() < 0.4:
			var m: StringName = mats[rng.randi_range(0, mats.size() - 1)]
			items.append(m)
			items.append(m)
	return {"coins": coins, "items": items}

## 編み手の書庫 (6-10): three fixed chests. a1: 1500 coins and three elixirs; a2: the city's
## materials; a3 (the deepest): 3000 coins, two elixirs and a smithy piece (800 coins when both
## are owned). `owned` as in roll().
const ARCHIVE_GEAR_COINS := 800
static func archive(id: StringName, owned := Callable()) -> Dictionary:
	match id:
		&"a1":
			return {"coins": 1500, "items": [&"forest_elixir", &"forest_elixir", &"forest_elixir"]}
		&"a2":
			return {"coins": 0, "items": [&"lore_thread", &"lore_thread", &"lore_thread", &"lore_thread", &"lore_thread", &"lore_thread", &"old_gear", &"old_gear", &"old_gear"]}
		&"a3":
			var items: Array = [&"forest_elixir", &"forest_elixir"]
			var coins := 3000
			var left: Array = GEAR[&"city"].filter(func(g): return not (owned.is_valid() and owned.call(g)))
			if left.is_empty():
				coins += ARCHIVE_GEAR_COINS
			else:
				items.append(left[0])
			return {"coins": coins, "items": items}
	return {}
