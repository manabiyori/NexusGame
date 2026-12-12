class_name TerrainChunk
extends RefCounted
## Builds one terrain chunk mesh from TerrainGen's height grid.

const CHUNK_CELLS := 32 # 32 cells * 2m = 64m
const SKIRT := 6.0

## World-space center of chunk (cx, cz); mesh vertices are local to it.
static func center(cx: int, cz: int) -> Vector3:
	var size := CHUNK_CELLS * TerrainGen.CELL
	return Vector3(-TerrainGen.HALF_SIZE + (cx + 0.5) * size, 0.0, -TerrainGen.HALF_SIZE + (cz + 0.5) * size)

## step: grid stride (1 = full detail, 4, 8 ...). cx, cz: chunk index 0..15.
static func build_mesh(gen: TerrainGen, cx: int, cz: int, step: int) -> ArrayMesh:
	var h := gen.heights()
	var res := TerrainGen.RES
	var n := CHUNK_CELLS / step + 1
	var x0 := cx * CHUNK_CELLS
	var z0 := cz * CHUNK_CELLS
	var c := center(cx, cz)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	verts.resize(n * n)
	norms.resize(n * n)
	for j in n:
		for i in n:
			var gx := x0 + i * step
			var gz := z0 + j * step
			var y := h[gz * res + gx]
			verts[j * n + i] = Vector3(-TerrainGen.HALF_SIZE + gx * TerrainGen.CELL - c.x, y, -TerrainGen.HALF_SIZE + gz * TerrainGen.CELL - c.z)
			var l := h[gz * res + maxi(gx - 1, 0)]
			var r := h[gz * res + mini(gx + 1, res - 1)]
			var d := h[maxi(gz - 1, 0) * res + gx]
			var u := h[mini(gz + 1, res - 1) * res + gx]
			norms[j * n + i] = Vector3(l - r, 2.0 * TerrainGen.CELL, d - u).normalized()
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			idx.append_array([a, a + 1, a + n, a + 1, a + n + 1, a + n])
	# Skirts hide cracks between chunks of different detail.
	var edges := [
		range(0, n), # top row
		range(n * (n - 1), n * n), # bottom row
		range(0, n * n, n), # left col
		range(n - 1, n * n, n), # right col
	]
	for e in edges:
		var base: int = verts.size()
		for k in e:
			verts.append(verts[k] - Vector3(0, SKIRT, 0))
			norms.append(norms[k])
		for t in e.size() - 1:
			var a: int = e[t]
			var b: int = e[t + 1]
			var a2: int = base + t
			var b2: int = base + t + 1
			idx.append_array([a, a2, b, b, a2, b2, a, b, a2, b, b2, a2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
