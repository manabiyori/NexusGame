class_name Exploration
extends Node
## Owns the fog-of-war grid; reveals around the player and keeps map textures up to date.

const REVEAL_RADIUS := 40.0
const STEP := 4.0

var grid := ExploreGrid.new()
var base_tex: ImageTexture
var fog_tex: ImageTexture
var _last := Vector3.INF

func build(gen: TerrainGen, player: Player) -> void:
	base_tex = ImageTexture.create_from_image(MapArt.base_image(gen))
	fog_tex = ImageTexture.create_from_image(grid.image())
	grid.changed.connect(_on_changed)
	player.moved.connect(_on_moved)

func _on_moved(pos: Vector3) -> void:
	if _last == Vector3.INF or pos.distance_to(_last) >= STEP:
		_last = pos
		grid.reveal(pos, REVEAL_RADIUS)

func _on_changed() -> void:
	fog_tex.update(grid.image())

## World position -> map UV (0..1).
static func to_uv(pos: Vector3) -> Vector2:
	return Vector2((pos.x + TerrainGen.HALF_SIZE) / (TerrainGen.HALF_SIZE * 2.0), (pos.z + TerrainGen.HALF_SIZE) / (TerrainGen.HALF_SIZE * 2.0))
