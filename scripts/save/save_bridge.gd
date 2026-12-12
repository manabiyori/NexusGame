class_name SaveBridge
extends RefCounted
## Converts world state (player position, explored map, time of day) to/from JSON-safe data.
## Stored in DiscoveryService.extra["state"].

static func capture(player_pos: Vector3, grid: ExploreGrid, day: DayCycle) -> Dictionary:
	return {
		"player_pos": [player_pos.x, player_pos.y, player_pos.z],
		"map": grid.to_base64(),
		"time_of_day": day.time_of_day,
	}

## Applies map and time; returns {"player_pos": Vector3}. Missing or bad values fall back to defaults.
static func restore(data: Dictionary, grid: ExploreGrid, day: DayCycle) -> Dictionary:
	var pos := TerrainGen.SPAWN_POS
	var p = data.get("player_pos")
	if p is Array and p.size() == 3 and p.all(func(v): return v is float or v is int):
		pos = Vector3(p[0], p[1], p[2])
	var m = data.get("map")
	if m is String:
		grid.from_base64(m)
	var t = data.get("time_of_day")
	if t is float or t is int:
		day.time_of_day = fposmod(float(t), 1.0)
	return {"player_pos": pos}
