class_name Terrain
extends Node3D
## Terrain: 16x16 chunks with 3 distance-based detail levels, one heightmap collider, water plane.

const CHUNKS := 16
const LODS := [[1, 0.0, 130.0], [4, 120.0, 380.0], [8, 360.0, 0.0]] # [step, begin, end(0=inf)]

var gen: TerrainGen

## slope: 前もって作った Terrain.slope_image（null ならここで作る）。pacer: 区切って作る。
func build(p_gen: TerrainGen, pacer: Pacer = null, slope: Image = null) -> void:
	gen = p_gen
	if slope == null:
		slope = slope_image(gen.heights())
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/terrain.gdshader")
	mat.set_shader_parameter("water_level", TerrainGen.WATER_LEVEL)
	mat.set_shader_parameter("slope_tex", ImageTexture.create_from_image(slope))
	mat.set_shader_parameter("half_size", TerrainGen.HALF_SIZE)
	mat.set_shader_parameter("cell", TerrainGen.CELL)
	mat.set_shader_parameter("lite", Mobile.active())
	for layer in [["grass", "Grass004"], ["dirt", "Ground037"], ["rock", "Rock030"], ["mud", "Ground054"]]:
		mat.set_shader_parameter(layer[0] + "_albedo", Quality.texture("res://assets/textures/%s/Color.jpg" % layer[1]))
		if not Mobile.active(): # スマホは凹凸の模様を使わない（読み込まない）
			mat.set_shader_parameter(layer[0] + "_normal", Quality.texture("res://assets/textures/%s/NormalGL.jpg" % layer[1]))
	for cz in CHUNKS:
		for cx in CHUNKS:
			for lod in LODS:
				var mi := MeshInstance3D.new()
				mi.mesh = TerrainChunk.build_mesh(gen, cx, cz, lod[0])
				mi.position = TerrainChunk.center(cx, cz)
				mi.material_override = mat
				mi.visibility_range_begin = lod[1]
				mi.visibility_range_end = lod[2]
				if lod[0] > 1:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(mi)
			if pacer and pacer.due():
				await pacer.wait()
	_build_collision()
	_build_water()

## Per height texel (x = column, y = row): (h[x-1] - h[x+1], h[y-1] - h[y+1]), edges clamped.
## The terrain shader filters this once per pixel instead of fetching four heights.
static func slope_image(h: PackedFloat32Array) -> Image:
	var n := TerrainGen.RES
	var out := PackedFloat32Array()
	out.resize(n * n * 2)
	for z in n:
		var zu := maxi(z - 1, 0) * n
		var zd := mini(z + 1, n - 1) * n
		var row := z * n
		for x in n:
			var i := (row + x) * 2
			out[i] = h[row + maxi(x - 1, 0)] - h[row + mini(x + 1, n - 1)]
			out[i + 1] = h[zu + x] - h[zd + x]
	return Image.create_from_data(n, n, false, Image.FORMAT_RGF, out.to_byte_array())

func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	var shape := HeightMapShape3D.new()
	shape.map_width = TerrainGen.RES
	shape.map_depth = TerrainGen.RES
	shape.map_data = gen.heights()
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.scale = Vector3(TerrainGen.CELL, 1.0, TerrainGen.CELL)
	body.add_child(cs)
	add_child(body)

func _build_water() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Water"
	var plane := PlaneMesh.new()
	plane.size = Vector2(TerrainGen.HALF_SIZE * 2.0, TerrainGen.HALF_SIZE * 2.0)
	plane.subdivide_width = 32
	plane.subdivide_depth = 32
	mi.mesh = plane
	mi.position.y = TerrainGen.WATER_LEVEL
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/water.gdshader")
	var tex := NoiseTexture2D.new()
	tex.seamless = true
	tex.as_normal_map = true
	tex.width = 256
	tex.height = 256
	tex.noise = FastNoiseLite.new()
	tex.noise.frequency = 0.03
	mat.set_shader_parameter("wave_normal", tex)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
