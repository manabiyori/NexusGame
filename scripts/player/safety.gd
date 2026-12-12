class_name PlayerSafety
extends RefCounted
## Keeps the player inside the world and recovers from falls.

const KILL_HEIGHT := -50.0

var last_safe := Vector3.ZERO

func clamp_to_bounds(pos: Vector3, half_size: float, margin := 2.0) -> Vector3:
	var lim := half_size - margin
	return Vector3(clampf(pos.x, -lim, lim), pos.y, clampf(pos.z, -lim, lim))

func should_respawn(pos: Vector3) -> bool:
	return pos.y < KILL_HEIGHT

func record_safe(pos: Vector3, on_floor: bool) -> void:
	if on_floor:
		last_safe = pos
