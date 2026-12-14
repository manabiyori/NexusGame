class_name InteractionPicker
extends RefCounted
## Chooses what "調べる" would examine: the nearest undiscovered thing within its radius.

## `reach`: how far "調べる" reaches for small things (探索 Lv6: 4.5 m). Landmarks keep their own radius.
static func pick(player_pos: Vector3, candidates: Array, service: DiscoveryService, reach := Discoverable.RADIUS) -> Object:
	var best: Object = null
	var best_d := INF
	for c in candidates:
		if service.is_discovered(c.def.id):
			continue
		var d := Vector2(player_pos.x - c.world_pos.x, player_pos.z - c.world_pos.z).length()
		var r: float = c.radius if c.radius > Discoverable.RADIUS else maxf(c.radius, reach)
		if d <= r and d < best_d:
			best = c
			best_d = d
	return best
