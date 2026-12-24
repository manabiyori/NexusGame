class_name Landmarks
extends Node3D
## Four big, far-visible landmarks. Positions are derived from the terrain deterministically.

const MIN_SPAWN_DIST := 150.0
const MIN_BETWEEN := 200.0
const ORDER := [&"lookout", &"waterfall", &"giant_tree", &"ruins"]
const SCENES := {
	&"giant_tree": "res://scenes/landmarks/giant_tree.tscn",
	&"waterfall": "res://scenes/landmarks/waterfall.tscn",
	&"ruins": "res://scenes/landmarks/ruins.tscn",
	&"lookout": "res://scenes/landmarks/lookout.tscn",
}

var positions := {}

static func compute(gen: TerrainGen, walk: Walkability = null) -> Dictionary:
	if walk == null:
		walk = Walkability.new(gen)
	var chosen := {}
	for key in ORDER:
		var best := Vector3.ZERO
		var best_score := -INF
		var x := -440.0
		while x <= 440.0:
			var z := -440.0
			while z <= 440.0:
				var p := Vector3(x, gen.height_at(x, z), z)
				if _far_enough(p, chosen) and walk.reachable(p):
					var s := _score(gen, key, p)
					if s > best_score:
						best_score = s
						best = p
				z += 16.0
			x += 16.0
		chosen[key] = best
	return chosen

static func _far_enough(p: Vector3, chosen: Dictionary) -> bool:
	if Vector2(p.x, p.z).length() < MIN_SPAWN_DIST:
		return false
	for k in chosen:
		var q: Vector3 = chosen[k]
		if Vector2(p.x - q.x, p.z - q.z).length() < MIN_BETWEEN:
			return false
	return true

static func _score(gen: TerrainGen, key: StringName, p: Vector3) -> float:
	var slope := gen.slope_deg_at(p.x, p.z)
	var dist := Vector2(p.x, p.z).length()
	match key:
		&"lookout": # high ground, but reachable (not a cliff), not at the map rim
			if slope > 30.0 or dist > 420.0:
				return -INF
			return p.y
		&"waterfall": # dry bank right next to water, with a tall drop nearby
			if gen.is_water(p.x, p.z) or slope > 35.0:
				return -INF
			var near_water := false
			var drop := 0.0
			for a in 8:
				var d := Vector3(cos(a * TAU / 8.0), 0, sin(a * TAU / 8.0))
				var q := p + d * 14.0
				if gen.is_water(q.x, q.z):
					near_water = true
				drop = maxf(drop, gen.height_at(p.x - d.x * 20.0, p.z - d.z * 20.0) - p.y)
			return drop if near_water else -INF
		&"giant_tree": # flat forest
			if gen.biome_at(p.x, p.z) != &"forest" or slope > 12.0:
				return -INF
			return 30.0 - slope - absf(dist - 260.0) * 0.02
		&"ruins": # open meadow, flat
			if gen.biome_at(p.x, p.z) != &"meadow" or slope > 10.0:
				return -INF
			return 30.0 - slope - absf(dist - 300.0) * 0.02
	return -INF

## p_positions: 前もって compute した結果（空ならここで計算する）
func build(gen: TerrainGen, walk: Walkability = null, p_positions: Dictionary = {}, pacer: Pacer = null) -> void:
	positions = p_positions if not p_positions.is_empty() else compute(gen, walk)
	for key in positions:
		var scene: PackedScene = load(SCENES[key])
		var node: Node3D = scene.instantiate()
		node.name = String(key)
		add_child(node)
		node.global_position = positions[key]
		if node.has_method("setup"):
			node.setup(gen)
		if pacer and pacer.due():
			await pacer.wait()
