class_name Quality
extends RefCounted
## Two graphics presets. LOW targets ~30fps at 720p on Intel HD 620-class GPUs.

enum Level { LOW, HIGH }

static var current: Level = Level.LOW
## Title screen: draw vegetation at full range so the forest reads from the air.
static var showcase := false
## The moon is low and its long shadows read far across the slopes at night: keep its reach.
const MOON_SHADOW_LOW := 100.0

## スマホの軽量: PC の軽量からさらに、描く解像度・影・草・見える距離を下げる（色と雰囲気は同じ）。
const MOBILE_SCALE_3D := 0.5
## スマホ: 3D を描く行数の目安（1080 行の画面なら 0.4 倍）。細かい画面ほど下げて、重さを画面に左右されにくく。
const MOBILE_TARGET_ROWS := 432.0
const MOBILE_SHADOW := 40.0
const MOBILE_SHADOW_ATLAS := 1024
const MOBILE_FOG_BEGIN := 110.0
const MOBILE_FOG_END := 230.0
const MOBILE_CAMERA_FAR := 700.0
## スマホ: 里の人（主人公と同じ細かい人形）を描く距離。影も落とさない。
const MOBILE_NPC_RANGE := 45.0
## スマホ: 地形・樹皮の模様の一辺の最大（PC は 1024 のまま）。
const MOBILE_TEX_MAX := 512
## スマホ: 細かい形の省き方（大きいほど遠くを粗く）。PC は 1.0。
const MOBILE_LOD_THRESHOLD := 4.0

## スマホの描く解像度: 画面の行数から（0.35〜0.5 倍）。
static func mobile_scale(screen_rows: int) -> float:
	if screen_rows <= 0:
		return MOBILE_SCALE_3D
	return clampf(MOBILE_TARGET_ROWS / screen_rows, 0.35, MOBILE_SCALE_3D)

## スマホで「軽量」のとき。
static func mobile_low() -> bool:
	return Mobile.active() and current == Level.LOW

## 草と花を何本に1本置くか（スマホは半分）。
static func grass_step() -> int:
	return 2 if Mobile.active() else 1

static func camera_far() -> float:
	return MOBILE_CAMERA_FAR if Mobile.active() else 1500.0

## タイトルの空からの眺め（スマホは霧の先は描かない）。
static func title_far() -> float:
	return MOBILE_CAMERA_FAR if Mobile.active() else 2000.0

static func pick_auto(adapter_name: String) -> Level:
	if Mobile.active():
		return Level.LOW
	var n := adapter_name.to_lower()
	if n == "" or n.contains("intel") or n.contains("llvmpipe") or n.contains("microsoft basic"):
		return Level.LOW
	return Level.HIGH

## 木と岩が影を落とすか（スマホは落とさない: 影の描き直しが重い）。草と花はどちらでも落とさない。
static func vegetation_shadow(kind: StringName) -> bool:
	return not Mobile.active() and not kind in [&"grass", &"flower"]

## スマホ: 里の人の人形を軽くする（影を落とさず、近くでだけ描く）。PC は何もしない。
static func lighten_npc(model: Node) -> void:
	if not Mobile.active():
		return
	for g in model.find_children("*", "GeometryInstance3D", true, false):
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visibility_range_end = MOBILE_NPC_RANGE
		g.visibility_range_end_margin = 5.0

static var _tex_cache := {}

## 模様を読む。スマホでは一辺 MOBILE_TEX_MAX まで縮める（描画のメモリが 1/4 に）。
static func texture(path: String) -> Texture2D:
	var t: Texture2D = load(path)
	if not Mobile.active() or t == null or t.get_width() <= MOBILE_TEX_MAX:
		return t
	if not _tex_cache.has(path):
		_tex_cache[path] = ImageTexture.create_from_image(shrink(t.get_image(), MOBILE_TEX_MAX))
	return _tex_cache[path]

## 一辺が `max_side` 以下になるまで縮めた画像。細かさの段（ミップマップ）があればその段をそのまま使う
## （計算しなおさないので速い）。
static func shrink(img: Image, max_side: int) -> Image:
	var level := 0
	var w := img.get_width()
	var h := img.get_height()
	while maxi(w, h) > max_side:
		w = maxi(w >> 1, 1)
		h = maxi(h >> 1, 1)
		level += 1
	if level == 0:
		return img
	if img.has_mipmaps() and level < img.get_mipmap_count() + 1:
		var data := img.get_data().slice(img.get_mipmap_offset(level))
		return Image.create_from_data(w, h, true, img.get_format(), data)
	var out := img.duplicate() as Image
	if out.is_compressed():
		out.decompress()
	out.clear_mipmaps()
	out.resize(w, h, Image.INTERPOLATE_BILINEAR)
	out.generate_mipmaps()
	return out

## Vegetation draw-distance multiplier for the current preset.
static func vegetation_range_mult(kind: StringName = &"") -> float:
	if mobile_low():
		return 0.22 if kind == &"tree" else 0.35
	if Mobile.active(): # スマホの高画質 = PC の軽量
		return 0.33 if kind == &"tree" else 0.5
	if current == Level.HIGH or showcase:
		return 1.0
	return 0.33 if kind == &"tree" else 0.5

## `moon` (optional) gets the sun's split count: left at the engine default (4 splits) it
## cost LOW about 3 ms a frame at night on HD 620.
static func apply(level: Level, viewport: Viewport, env: Environment, sun: DirectionalLight3D = null, moon: DirectionalLight3D = null) -> void:
	current = level
	var low := level == Level.LOW or Mobile.active() # スマホの高画質 = PC の軽量
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = 0.6 if low else 1.0
	viewport.msaa_3d = Viewport.MSAA_DISABLED if low else Viewport.MSAA_2X
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if low and not showcase else Viewport.SCREEN_SPACE_AA_FXAA
	env.volumetric_fog_enabled = not low
	env.ssao_enabled = not low
	env.ssr_enabled = false
	env.sdfgi_enabled = false
	env.ssil_enabled = false
	env.glow_enabled = not low
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 150.0 if low else 250.0
	env.fog_depth_end = 300.0 if low else 900.0
	RenderingServer.directional_shadow_atlas_set_size(2048 if low else 4096, true)
	for light in [sun, moon]:
		if light:
			light.shadow_enabled = true
			light.directional_shadow_max_distance = (MOON_SHADOW_LOW if light == moon else 60.0) if low else 200.0
			light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if low else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			light.shadow_blur = 1.0 if low else 1.5
	viewport.mesh_lod_threshold = MOBILE_LOD_THRESHOLD if Mobile.active() else 1.0
	if mobile_low():
		viewport.scaling_3d_scale = mobile_scale(DisplayServer.window_get_size().y)
		viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		env.fog_depth_begin = MOBILE_FOG_BEGIN
		env.fog_depth_end = MOBILE_FOG_END
		RenderingServer.directional_shadow_atlas_set_size(MOBILE_SHADOW_ATLAS, true)
		for light in [sun, moon]:
			if light:
				light.directional_shadow_max_distance = MOBILE_SHADOW * (1.5 if light == moon else 1.0)
