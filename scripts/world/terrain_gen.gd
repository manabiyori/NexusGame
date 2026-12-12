class_name TerrainGen
extends RefCounted
## Deterministic height/biome field for the 1024m x 1024m Primeval Forest.
## Heights are computed once into a 2m grid and sampled bilinearly.

const HALF_SIZE := 512.0
const MAX_HEIGHT := 120.0
const WATER_LEVEL := 8.0
const SPAWN_POS := Vector3(0, 0, 0)
const CELL := 2.0
const RES := int(HALF_SIZE * 2.0 / CELL) + 1 # 513

const _SPAWN_FLAT_RADIUS := 45.0
const _SPAWN_HEIGHT := 22.0
const _HIGHLAND_MIN := 62.0

var seed: int
var _base := FastNoiseLite.new()
var _mask := FastNoiseLite.new()
var _ridge := FastNoiseLite.new()
var _river := FastNoiseLite.new()
var _forest := FastNoiseLite.new()
var _ford := FastNoiseLite.new()
var _heights := PackedFloat32Array()

func _init(p_seed: int) -> void:
	seed = p_seed
	_setup(_base, p_seed, 0.0028, 5, FastNoiseLite.FRACTAL_FBM)
	_setup(_mask, p_seed + 1, 0.0016, 2, FastNoiseLite.FRACTAL_FBM)
	_setup(_ridge, p_seed + 2, 0.0045, 4, FastNoiseLite.FRACTAL_RIDGED)
	_setup(_river, p_seed + 3, 0.0019, 2, FastNoiseLite.FRACTAL_FBM)
	_setup(_forest, p_seed + 4, 0.006, 3, FastNoiseLite.FRACTAL_FBM)
	_setup(_ford, p_seed + 5, 0.012, 1, FastNoiseLite.FRACTAL_NONE)

static func _setup(n: FastNoiseLite, s: int, freq: float, octaves: int, fractal: int) -> void:
	n.seed = s
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_type = fractal
	n.fractal_octaves = octaves

## Raw (uncached) height formula.
func _compute(x: float, z: float) -> float:
	var h := 12.0 + (_base.get_noise_2d(x, z) * 0.5 + 0.5) * 42.0
	var m := clampf((_mask.get_noise_2d(x, z) * 0.5 + 0.5 - 0.48) * 3.0, 0.0, 1.0)
	var r := _ridge.get_noise_2d(x, z) * 0.5 + 0.5
	h += m * r * r * 70.0
	var riv := absf(_river.get_noise_2d(x, z))
	var bank := smoothstep(0.02, 0.4, riv)
	# Fords: stretches where the river bed rises to wading depth so the map stays connected.
	var bed := lerpf(3.0, WATER_LEVEL - 0.7, smoothstep(0.25, 0.45, _ford.get_noise_2d(x, z)))
	h = lerpf(bed, h, bank * bank * (3.0 - 2.0 * bank))
	var edge := maxf(absf(x), absf(z)) / HALF_SIZE
	h += smoothstep(0.86, 1.0, edge) * 45.0
	var d := Vector2(x - SPAWN_POS.x, z - SPAWN_POS.z).length()
	var f := 1.0 - smoothstep(_SPAWN_FLAT_RADIUS * 0.6, _SPAWN_FLAT_RADIUS * 1.6, d)
	h = lerpf(h, _SPAWN_HEIGHT, f)
	return clampf(h, 0.0, MAX_HEIGHT)

func _ensure_grid() -> void:
	if not _heights.is_empty():
		return
	_heights.resize(RES * RES)
	for iz in RES:
		var z := -HALF_SIZE + iz * CELL
		for ix in RES:
			_heights[iz * RES + ix] = _compute(-HALF_SIZE + ix * CELL, z)

## Height grid (RES x RES, row-major by z) for mesh/collision building.
func heights() -> PackedFloat32Array:
	_ensure_grid()
	return _heights

func height_at(x: float, z: float) -> float:
	_ensure_grid()
	var gx := clampf((x + HALF_SIZE) / CELL, 0.0, RES - 1.001)
	var gz := clampf((z + HALF_SIZE) / CELL, 0.0, RES - 1.001)
	var ix := int(gx)
	var iz := int(gz)
	var fx := gx - ix
	var fz := gz - iz
	var i := iz * RES + ix
	var a := lerpf(_heights[i], _heights[i + 1], fx)
	var b := lerpf(_heights[i + RES], _heights[i + RES + 1], fx)
	return lerpf(a, b, fz)

func normal_at(x: float, z: float) -> Vector3:
	var e := CELL
	var dx := height_at(x - e, z) - height_at(x + e, z)
	var dz := height_at(x, z - e) - height_at(x, z + e)
	return Vector3(dx, 2.0 * e, dz).normalized()

func slope_deg_at(x: float, z: float) -> float:
	return rad_to_deg(acos(clampf(normal_at(x, z).y, -1.0, 1.0)))

func is_water(x: float, z: float) -> bool:
	return height_at(x, z) < WATER_LEVEL

func biome_at(x: float, z: float) -> StringName:
	var h := height_at(x, z)
	if h < WATER_LEVEL + 2.5:
		return &"riverbank"
	if h > _HIGHLAND_MIN:
		return &"highland"
	if _forest.get_noise_2d(x, z) > -0.12:
		return &"forest"
	return &"meadow"
