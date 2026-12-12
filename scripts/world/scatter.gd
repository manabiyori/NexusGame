class_name Scatter
extends RefCounted
## Deterministic jittered-grid placement of vegetation and rocks by biome rules.

## Trees and rocks keep this distance (m) from the spawn point.
const SPAWN_CLEAR := 9.0
const _BLOCKERS := [&"tree", &"rock"]

## kind -> [spacing m, max slope deg, {biome: probability}]
const RULES := {
	&"tree": [7.0, 30.0, {&"forest": 0.55, &"meadow": 0.04, &"riverbank": 0.12, &"highland": 0.08}],
	&"rock": [14.0, 90.0, {&"forest": 0.08, &"meadow": 0.08, &"riverbank": 0.2, &"highland": 0.5}],
	&"grass": [3.0, 35.0, {&"forest": 0.3, &"meadow": 0.8, &"riverbank": 0.55, &"highland": 0.25}],
	&"flower": [6.0, 30.0, {&"forest": 0.04, &"meadow": 0.3, &"riverbank": 0.1, &"highland": 0.05}],
	&"glowplant": [12.0, 35.0, {&"forest": 0.25, &"riverbank": 0.35}],
}

static func points(gen: TerrainGen, kind: StringName, seed: int) -> PackedVector3Array:
	var rule: Array = RULES[kind]
	var spacing: float = rule[0]
	var max_slope: float = rule[1]
	var probs: Dictionary = rule[2]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([gen.seed, kind, seed])
	var out := PackedVector3Array()
	var lim := TerrainGen.HALF_SIZE - 4.0
	var x := -lim
	while x < lim:
		var z := -lim
		while z < lim:
			var px := x + rng.randf() * spacing
			var pz := z + rng.randf() * spacing
			var roll := rng.randf()
			z += spacing
			if gen.is_water(px, pz):
				continue
			if kind in _BLOCKERS and Vector2(px - TerrainGen.SPAWN_POS.x, pz - TerrainGen.SPAWN_POS.z).length() < SPAWN_CLEAR:
				continue
			var p: float = probs.get(gen.biome_at(px, pz), 0.0)
			if roll >= p:
				continue
			if gen.slope_deg_at(px, pz) >= max_slope:
				continue
			out.append(Vector3(px, gen.height_at(px, pz), pz))
		x += spacing
	return out
