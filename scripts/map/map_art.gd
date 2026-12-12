class_name MapArt
extends RefCounted
## Paints the map base image (biome colors + hill shading) from the terrain, once.

const COLORS := {
	&"meadow": Color(0.62, 0.7, 0.42),
	&"forest": Color(0.3, 0.45, 0.25),
	&"riverbank": Color(0.68, 0.64, 0.46),
	&"highland": Color(0.58, 0.54, 0.46),
}
const WATER := Color(0.22, 0.42, 0.55)

static func base_image(gen: TerrainGen, px := 256) -> Image:
	var img := Image.create(px, px, false, Image.FORMAT_RGB8)
	var step := TerrainGen.HALF_SIZE * 2.0 / px
	var light := Vector3(-0.6, 0.7, -0.4).normalized()
	for j in px:
		for i in px:
			var x := -TerrainGen.HALF_SIZE + (i + 0.5) * step
			var z := -TerrainGen.HALF_SIZE + (j + 0.5) * step
			var c: Color
			if gen.is_water(x, z):
				c = WATER.darkened(clampf((TerrainGen.WATER_LEVEL - gen.height_at(x, z)) * 0.04, 0.0, 0.3))
			else:
				c = COLORS[gen.biome_at(x, z)]
				var shade := clampf(gen.normal_at(x, z).dot(light), 0.0, 1.0)
				c = c * (0.55 + 0.6 * shade)
				var h := gen.height_at(x, z)
				if fposmod(h, 10.0) < 0.6: # contour lines every 10m
					c = c.darkened(0.12)
			img.set_pixel(i, j, Color(c.r, c.g, c.b))
	return img
