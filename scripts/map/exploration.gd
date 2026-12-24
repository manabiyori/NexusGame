class_name Exploration
extends Node
## Owns the fog-of-war grid; reveals around the player and keeps map textures up to date.

const REVEAL_RADIUS := 40.0 ## before 探索 Lv2 (see Studies.reveal_radius)
const STEP := 4.0

signal ring_entered(tier: int)

var grid := ExploreGrid.new()
var studies: Studies
var player: Player
var base_tex: ImageTexture
var fog_tex: ImageTexture
var _last := Vector3.INF

## base: 前もって作った MapArt.base_image（null ならここで作る）
func build(gen: TerrainGen, p_player: Player, base: Image = null) -> void:
	base_tex = ImageTexture.create_from_image(base if base != null else MapArt.base_image(gen))
	fog_tex = ImageTexture.create_from_image(grid.image())
	grid.changed.connect(_on_changed)
	p_player.moved.connect(_on_moved)
	player = p_player
	studies = p_player.combat.studies

func _on_moved(pos: Vector3) -> void:
	if player and player.in_dungeon:
		return # far outside the map
	if _last == Vector3.INF or pos.distance_to(_last) >= STEP:
		_last = pos
		reveal_at(pos, studies.reveal_radius() if studies else REVEAL_RADIUS)
		if studies and studies.on_ring(MonsterDB.tier_at(pos)):
			ring_entered.emit(studies.max_ring)

## Clears the fog around `pos`; each newly revealed cell is experience for 探索.
func reveal_at(pos: Vector3, radius: float) -> void:
	var before := grid.revealed_count()
	grid.reveal(pos, radius)
	if studies:
		studies.on_cells(grid.revealed_count() - before)

func _on_changed() -> void:
	if fog_tex:
		fog_tex.update(grid.image())

## World position -> map UV (0..1).
static func to_uv(pos: Vector3) -> Vector2:
	return Vector2((pos.x + TerrainGen.HALF_SIZE) / (TerrainGen.HALF_SIZE * 2.0), (pos.z + TerrainGen.HALF_SIZE) / (TerrainGen.HALF_SIZE * 2.0))
