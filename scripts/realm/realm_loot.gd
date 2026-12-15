class_name RealmLoot
extends RefCounted
## What a realm chest holds (9-3): coins by the part's strength, healing, the realm's materials;
## the deepest chest (behind the guardian) adds an elixir, maybe a feather and maybe smithy gear.
## Deterministic per chest.

const MATERIALS := {&"sky": [&"cloud_cotton", &"gale_feather", &"sky_crystal"]}
const GEAR := {&"sky": [&"galefeather_blade", &"cloudcotton_cloak"]}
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
