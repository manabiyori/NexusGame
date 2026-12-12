class_name InteractionPicker
extends RefCounted
## Chooses what "調べる" would examine: the nearest undiscovered thing within its radius.

static func pick(player_pos: Vector3, candidates: Array, service: DiscoveryService) -> Node:
	var best: Node = null
	var best_d := INF
	for c in candidates:
		if service.is_discovered(c.def.id):
			continue
		var d := Vector2(player_pos.x - c.world_pos.x, player_pos.z - c.world_pos.z).length()
		if d <= c.radius and d < best_d:
			best = c
			best_d = d
	return best
