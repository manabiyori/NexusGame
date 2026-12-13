class_name DungeonLoot
extends RefCounted
## What a dungeon chest holds: coins scaled by the dungeon's tier, healing items, and in the
## goal chest a chance of gear suited to that depth. Deterministic per chest.

const GEAR_BY_TIER := {
	2: [&"iron_sword", &"leather_vest"],
	3: [&"heartwood_sword", &"scale_mail"],
	4: [&"storm_crystal_blade", &"barkplate"],
	5: [&"storm_crystal_blade", &"barkplate"],
}

static func roll(site: Dictionary, goal: bool, seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var tier: int = site.get("tier", 1)
	var items: Array = []
	var coins := 0
	if goal:
		coins = 45 * tier + rng.randi_range(0, 20 * tier)
		items.append(&"forest_elixir")
		if rng.randf() < 0.5:
			items.append(&"return_feather")
		var gear: Array = GEAR_BY_TIER.get(clampi(tier, 2, 5), [])
		if not gear.is_empty() and rng.randf() < 0.55:
			items.append(gear[rng.randi_range(0, gear.size() - 1)])
	else:
		coins = 12 * tier + rng.randi_range(0, 8 * tier)
		for i in rng.randi_range(1, 2):
			items.append(&"heal_herb")
	return {"coins": coins, "items": items}
