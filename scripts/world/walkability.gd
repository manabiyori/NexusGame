class_name Walkability
extends RefCounted
## Ground the player can reach on foot from spawn: flood fill over a 4m grid of cells that are
## not deep water and not steeper than the player can climb.

const CELL := 4.0
const MAX_SLOPE := 45.0

var n: int
var _seen := PackedByteArray()

func _init(gen: TerrainGen) -> void:
	n = int(TerrainGen.HALF_SIZE * 2.0 / CELL)
	var walk := PackedByteArray()
	walk.resize(n * n)
	for j in n:
		for i in n:
			var x := -TerrainGen.HALF_SIZE + (i + 0.5) * CELL
			var z := -TerrainGen.HALF_SIZE + (j + 0.5) * CELL
			var ok := gen.height_at(x, z) >= TerrainGen.WATER_LEVEL - Player.MAX_WADE_DEPTH and gen.slope_deg_at(x, z) < MAX_SLOPE
			walk[j * n + i] = 1 if ok else 0
	_seen.resize(n * n)
	var start := _cell(TerrainGen.SPAWN_POS)
	var queue: Array[int] = [start]
	_seen[start] = 1
	while not queue.is_empty():
		var c: int = queue.pop_back()
		var ci := c % n
		var cj := c / n
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var ni: int = ci + o.x
			var nj: int = cj + o.y
			if ni < 0 or nj < 0 or ni >= n or nj >= n:
				continue
			var k: int = nj * n + ni
			if _seen[k] == 0 and walk[k] == 1:
				_seen[k] = 1
				queue.append(k)

func _cell(p: Vector3) -> int:
	var i := clampi(int((p.x + TerrainGen.HALF_SIZE) / CELL), 0, n - 1)
	var j := clampi(int((p.z + TerrainGen.HALF_SIZE) / CELL), 0, n - 1)
	return j * n + i

## True if pos is on, or within one cell of, reachable ground.
func reachable(p: Vector3) -> bool:
	var i := clampi(int((p.x + TerrainGen.HALF_SIZE) / CELL), 0, n - 1)
	var j := clampi(int((p.z + TerrainGen.HALF_SIZE) / CELL), 0, n - 1)
	for dj in range(-1, 2):
		for di in range(-1, 2):
			var a := clampi(i + di, 0, n - 1)
			var b := clampi(j + dj, 0, n - 1)
			if _seen[b * n + a] == 1:
				return true
	return false
