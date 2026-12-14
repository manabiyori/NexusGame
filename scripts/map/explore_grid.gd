class_name ExploreGrid
extends RefCounted
## Which parts of the world the player has seen. 128x128 cells of 8m; values 0..255 (soft edges).

signal changed

var half_size: float
var cell: float
var size: int
var _cells := PackedByteArray()
var _revealed := 0

func _init(p_half_size := 512.0, p_cell := 8.0) -> void:
	half_size = p_half_size
	cell = p_cell
	size = int(half_size * 2.0 / cell)
	_cells.resize(size * size)
	_cells.fill(0)

func _index(pos: Vector3) -> int:
	var ix := int(floor((pos.x + half_size) / cell))
	var iz := int(floor((pos.z + half_size) / cell))
	if ix < 0 or iz < 0 or ix >= size or iz >= size:
		return -1
	return iz * size + ix

func reveal(pos: Vector3, radius := 40.0) -> void:
	var r := int(ceil(radius / cell)) + 1
	var cx := int(floor((pos.x + half_size) / cell))
	var cz := int(floor((pos.z + half_size) / cell))
	var any := false
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var ix := cx + dx
			var iz := cz + dz
			if ix < 0 or iz < 0 or ix >= size or iz >= size:
				continue
			var center := Vector2(-half_size + (ix + 0.5) * cell, -half_size + (iz + 0.5) * cell)
			var d := center.distance_to(Vector2(pos.x, pos.z))
			# full inside the radius, soft fade over one more cell
			var v := int(clampf(1.0 - (d - radius) / cell, 0.0, 1.0) * 255.0)
			var i := iz * size + ix
			if v > _cells[i]:
				if _cells[i] < 128 and v >= 128:
					_revealed += 1
				_cells[i] = v
				any = true
	if any:
		changed.emit()

func is_revealed(pos: Vector3) -> bool:
	var i := _index(pos)
	return i >= 0 and _cells[i] >= 128

## How many cells are revealed (at least half visible).
func revealed_count() -> int:
	return _revealed

func revealed_ratio() -> float:
	return float(_revealed) / float(size * size)

## L8 image of the grid (for map rendering).
func image() -> Image:
	return Image.create_from_data(size, size, false, Image.FORMAT_L8, _cells)

func to_base64() -> String:
	return Marshalls.raw_to_base64(_cells.compress(FileAccess.COMPRESSION_DEFLATE))

func from_base64(s: String) -> void:
	var raw := Marshalls.base64_to_raw(s)
	if raw.is_empty():
		return
	var data := raw.decompress(size * size, FileAccess.COMPRESSION_DEFLATE)
	if data.size() != size * size:
		return
	_cells = data
	_revealed = 0
	for v in _cells:
		if v >= 128:
			_revealed += 1
	changed.emit()
