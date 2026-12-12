class_name TitleFlyover
extends RefCounted
## Title-screen camera path: a slow circle over the forest, always looking at `center`.
## Flies at a constant height above the highest ground near its circle, so it never clips hills.

const PERIOD := 150.0 ## seconds per full circle
const RADIUS := 160.0
const CLEARANCE := 40.0
const RING_SAMPLES := 96

static func pose(gen: TerrainGen, t: float, center: Vector3) -> Transform3D:
	var a := TAU * t / PERIOD
	var pos := Vector3(center.x + cos(a) * RADIUS, _ring_height(gen, center), center.z + sin(a) * RADIUS)
	return Transform3D(Basis.looking_at(look_target(gen, center) - pos, Vector3.UP), pos)

static func look_target(gen: TerrainGen, center: Vector3) -> Vector3:
	return Vector3(center.x, gen.height_at(center.x, center.z) + 25.0, center.z)

static func _ring_height(gen: TerrainGen, center: Vector3) -> float:
	var top := gen.height_at(center.x, center.z) + 30.0
	for i in RING_SAMPLES:
		var a := TAU * i / RING_SAMPLES
		for r in [RADIUS - 30.0, RADIUS, RADIUS + 30.0]:
			top = maxf(top, gen.height_at(center.x + cos(a) * r, center.z + sin(a) * r))
	return top + CLEARANCE
