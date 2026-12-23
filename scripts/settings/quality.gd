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
const MOBILE_SHADOW := 40.0
const MOBILE_SHADOW_ATLAS := 1024
const MOBILE_FOG_BEGIN := 110.0
const MOBILE_FOG_END := 230.0
const MOBILE_CAMERA_FAR := 700.0

## スマホで「軽量」のとき。
static func mobile_low() -> bool:
	return Mobile.active() and current == Level.LOW

## 草と花を何本に1本置くか（スマホは半分）。
static func grass_step() -> int:
	return 2 if Mobile.active() else 1

static func camera_far() -> float:
	return MOBILE_CAMERA_FAR if Mobile.active() else 1500.0

static func pick_auto(adapter_name: String) -> Level:
	if Mobile.active():
		return Level.LOW
	var n := adapter_name.to_lower()
	if n == "" or n.contains("intel") or n.contains("llvmpipe") or n.contains("microsoft basic"):
		return Level.LOW
	return Level.HIGH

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
	if mobile_low():
		viewport.scaling_3d_scale = MOBILE_SCALE_3D
		viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		env.fog_depth_begin = MOBILE_FOG_BEGIN
		env.fog_depth_end = MOBILE_FOG_END
		RenderingServer.directional_shadow_atlas_set_size(MOBILE_SHADOW_ATLAS, true)
		for light in [sun, moon]:
			if light:
				light.directional_shadow_max_distance = MOBILE_SHADOW * (1.5 if light == moon else 1.0)
