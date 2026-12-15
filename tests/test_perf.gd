extends TestCase
## Speed-ups that must not change what is drawn.

## The terrain shader reads one pre-differenced texel instead of four heights. Bilinear
## filtering is linear, so filtering the differences equals differencing the filtered heights.
func test_slope_image_equals_four_height_fetches() -> void:
	var n := TerrainGen.RES
	var h := PackedFloat32Array()
	h.resize(n * n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in h.size():
		h[i] = rng.randf_range(0.0, 60.0)
	var img := Terrain.slope_image(h)
	assert_eq(img.get_width(), n)
	assert_eq(img.get_format(), Image.FORMAT_RGF)
	for p in [Vector2i(10, 20), Vector2i(300, 7), Vector2i(n - 2, n - 3)]:
		var c := img.get_pixel(p.x, p.y)
		assert_near(c.r, h[p.y * n + p.x - 1] - h[p.y * n + p.x + 1], 0.0001)
		assert_near(c.g, h[(p.y - 1) * n + p.x] - h[(p.y + 1) * n + p.x], 0.0001)
	# a point between texels: filtered differences == difference of filtered heights
	var hb := func(x: float, y: float) -> float:
		var x0 := int(floor(x)); var y0 := int(floor(y)); var fx := x - x0; var fy := y - y0
		return lerpf(lerpf(h[y0 * n + x0], h[y0 * n + x0 + 1], fx), lerpf(h[(y0 + 1) * n + x0], h[(y0 + 1) * n + x0 + 1], fx), fy)
	var x := 123.3
	var y := 77.6
	var x0 := int(floor(x)); var y0 := int(floor(y)); var fx := x - x0; var fy := y - y0
	var s := func(ix: int, iy: int) -> Color: return img.get_pixel(ix, iy)
	var g: Color = s.call(x0, y0).lerp(s.call(x0 + 1, y0), fx).lerp(s.call(x0, y0 + 1).lerp(s.call(x0 + 1, y0 + 1), fx), fy)
	assert_near(g.r, hb.call(x - 1.0, y) - hb.call(x + 1.0, y), 0.001)
	assert_near(g.g, hb.call(x, y - 1.0) - hb.call(x, y + 1.0), 0.001)

## The moon used the engine's shadow defaults (4 splits, 100 m) while the sun followed the preset.
func test_moon_shadows_follow_the_preset_like_the_sun() -> void:
	var vp := SubViewport.new()
	var env := Environment.new()
	var sun := DirectionalLight3D.new()
	var moon := DirectionalLight3D.new()
	Quality.apply(Quality.Level.LOW, vp, env, sun, moon)
	assert_eq(moon.directional_shadow_mode, sun.directional_shadow_mode)
	assert_near(moon.directional_shadow_max_distance, Quality.MOON_SHADOW_LOW, 0.01)
	vp.free()
	sun.free()
	moon.free()

## A placed piece draws its plain parts as one shared mesh (one surface per material) with the
## same triangles in the same places; lights, particles and the body stay.
func test_baked_piece_keeps_every_triangle() -> void:
	for t in [&"pen_hut", &"obs_tower", &"wall", &"campfire", &"transfer_stone"]:
		var plain := BuildPieces.make(t)
		var baked := BuildPieces.make(t)
		BuildPieces.bake(baked, t)
		var tris := 0
		var mats := {}
		var box := AABB()
		var first := true
		for mi in plain.get_children():
			if mi is MeshInstance3D and mi.get_meta_list().is_empty():
				tris += (mi.mesh as Mesh).get_faces().size()
				mats[mi.material_override] = true
				var b: AABB = mi.transform * mi.mesh.get_aabb()
				box = b if first else box.merge(b)
				first = false
		var joined := baked.get_node("Baked") as MeshInstance3D
		assert_eq(joined.mesh.get_faces().size(), tris, str(t))
		assert_eq(joined.mesh.get_surface_count(), mats.size(), str(t))
		assert_true(joined.mesh.get_aabb().position.distance_to(box.position) < 0.01, str(t))
		assert_true(joined.mesh.get_aabb().size.distance_to(box.size) < 0.01, str(t))
		assert_eq(baked.find_children("*", "OmniLight3D", true, false).size(), plain.find_children("*", "OmniLight3D", true, false).size())
		assert_true(baked.get_node_or_null("Body") != null)
		var again := BuildPieces.make(t)
		BuildPieces.bake(again, t)
		assert_true(again.get_node("Baked").mesh == joined.mesh, "shared")
		for n in [plain, baked, again]:
			n.free()
