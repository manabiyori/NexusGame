class_name EnvironmentController
extends WorldEnvironment
## Physical sky, sun & moon driven by DayCycle; morning mist; applies the quality preset.
## Dev args: --time=<0..1> start time, --quality=low|high, --freeze-time

@export var sun_path: NodePath
@export var moon_path: NodePath

var day := DayCycle.new()
var frozen := false
var sun: DirectionalLight3D
var moon: DirectionalLight3D

const SUN_NOON := Color(1.0, 0.97, 0.92)
const SUN_LOW := Color(1.0, 0.62, 0.35)

func _ready() -> void:
	sun = get_node(sun_path)
	moon = get_node(moon_path)
	environment = _make_environment()
	var level := Settings.load_quality(Settings.PATH, RenderingServer.get_video_adapter_name())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--time="):
			day.time_of_day = a.substr(7).to_float()
		elif a == "--quality=low":
			level = Quality.Level.LOW
		elif a == "--quality=high":
			level = Quality.Level.HIGH
		elif a == "--freeze-time":
			frozen = true
	apply_quality(level)
	_update()

func apply_quality(level: Quality.Level) -> void:
	Quality.apply(level, get_viewport(), environment, sun, moon)

func _make_environment() -> Environment:
	var sky_mat := PhysicalSkyMaterial.new()
	sky_mat.rayleigh_coefficient = 2.2
	sky_mat.mie_coefficient = 0.006
	sky_mat.turbidity = 8.0
	sky_mat.ground_color = Color(0.18, 0.2, 0.16)
	sky_mat.energy_multiplier = 1.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.2
	env.fog_enabled = true
	env.fog_sky_affect = 0.35
	env.fog_aerial_perspective = 0.6
	env.volumetric_fog_density = 0.006
	env.volumetric_fog_albedo = Color(0.9, 0.92, 0.95)
	env.volumetric_fog_length = 96.0
	env.ssao_radius = 1.5
	env.ssao_intensity = 1.6
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.04
	return env

var underground := false
var _under_tint := Color(0.2, 0.22, 0.26)

## Inside a dungeon: no sky, sun or moon; dim tinted ambient light and close dark fog.
func set_underground(on: bool, tint := Color(0.2, 0.22, 0.26)) -> void:
	underground = on
	_under_tint = tint
	var env := environment
	if on:
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.01, 0.012, 0.015)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.volumetric_fog_enabled = false
	else:
		env.background_mode = Environment.BG_SKY
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		apply_quality(Quality.current) # restores volumetric fog per preset
	_update()

var realm := &"" ## 4-5〜4-7: the far realm being shown (&"" on the map)
var _ground_col := Color(0.18, 0.2, 0.16)

## A far realm's air (&"" puts the map's back). 浮遊大陸 keeps the sky and the clock, with a
## clear pale-blue haze and the sky's lower half pale (no ground under the clouds).
func set_realm(kind: StringName) -> void:
	realm = kind
	var env := environment
	var sky_mat := env.sky.sky_material as PhysicalSkyMaterial
	if kind == &"":
		if sky_mat:
			sky_mat.ground_color = _ground_col
		env.fog_sky_affect = 0.35
		if not underground:
			env.background_mode = Environment.BG_SKY
			env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		apply_quality(Quality.current) # volumetric fog, SSAO and the fog's reach as the preset has them
	else:
		env.volumetric_fog_enabled = false
		env.ssao_enabled = false
		if sky_mat and kind == &"sky":
			sky_mat.ground_color = Color(0.62, 0.7, 0.84)
		if kind == &"city": # 忘却都市: an endless dusk, no sky (one colour), no sun
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.07, 0.07, 0.12)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		if kind == &"deep": # 深海領域: water all round (one colour), light from above fading with depth
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.01, 0.05, 0.09)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_update()

## 深海領域: the water's look (DeepRealm.water_look, eased by depth) and whether the hero stands
## in 記憶の間 (an air dome: the fog thins).
var deep_look: Array = []
var deep_hall := false

## 忘却都市: how far the hero sees (the fog of forgetting), set by RealmRun from the steles read.
var city_fog := 0.018
var city_seen := 55.0

func _process(delta: float) -> void:
	if not frozen:
		day.advance(delta)
	_update()

func _update() -> void:
	if realm == &"deep" and not underground:
		_deep()
		return
	if realm == &"city" and not underground:
		sun.visible = false
		moon.visible = true
		moon.rotation_degrees = Vector3(-38.0, 150.0, 0)
		moon.light_energy = 0.35
		var ce := environment
		ce.ambient_light_color = Color(0.34, 0.32, 0.46)
		ce.ambient_light_energy = 0.9
		ce.fog_light_color = Color(0.30, 0.28, 0.40)
		ce.fog_density = city_fog
		ce.fog_depth_begin = 6.0
		ce.fog_depth_end = city_seen
		ce.fog_sky_affect = 1.0
		return
	if underground:
		sun.visible = false
		moon.visible = false
		var e := environment
		e.ambient_light_color = _under_tint
		e.ambient_light_energy = 1.0
		e.fog_light_color = _under_tint * 0.25
		e.fog_density = 0.022
		e.fog_depth_begin = 6.0
		e.fog_depth_end = 45.0
		return
	var elev := day.sun_elevation_deg()
	var az := day.sun_azimuth_deg()
	sun.rotation_degrees = Vector3(-elev, az, 0)
	var day_k := smoothstep(-6.0, 12.0, elev) # 0 night .. 1 day
	var low_k := 1.0 - smoothstep(0.0, 25.0, elev) # warm near horizon
	sun.light_color = SUN_NOON.lerp(SUN_LOW, low_k)
	sun.light_energy = 1.25 * day_k
	sun.visible = day_k > 0.01
	# Moon: opposite the sun, cool and dim.
	moon.rotation_degrees = Vector3(-maxf(-elev, 8.0), az + 180.0, 0)
	moon.light_energy = 0.45 * (1.0 - day_k)
	moon.visible = day_k < 0.99
	var env := environment
	env.ambient_light_energy = lerpf(0.9, 1.0, day_k)
	env.background_energy_multiplier = lerpf(0.2, 1.0, day_k)
	# Fog color follows the sky; morning mist around sunrise.
	var fog_day := Color(0.72, 0.8, 0.88)
	var fog_dusk := Color(0.85, 0.62, 0.48)
	var fog_night := Color(0.05, 0.07, 0.12)
	var c := fog_day.lerp(fog_dusk, low_k * day_k)
	env.fog_light_color = fog_night.lerp(c, day_k)
	var mist := 1.0 - smoothstep(0.0, 0.07, absf(day.time_of_day - 0.27))
	env.fog_density = lerpf(0.0015, 0.012, mist)
	env.volumetric_fog_density = lerpf(0.004, 0.012, mist)
	env.fog_depth_begin = lerpf(150.0 if Quality.current == Quality.Level.LOW else 250.0, 20.0, mist)
	if realm == &"sky":
		env.fog_light_color = fog_night.lerp(Color(0.86, 0.92, 1.0).lerp(fog_dusk, low_k * day_k * 0.6), day_k)
		env.fog_density = 0.0010
		env.fog_depth_begin = 120.0
		env.fog_depth_end = 1200.0

func _deep() -> void:
	var w: Array = deep_look if deep_look.size() >= 8 else DeepRealm.water_look(0.0)
	var e := environment
	moon.visible = false
	sun.visible = float(w[5]) > 0.01
	sun.rotation_degrees = Vector3(-72.0, 30.0, 0) # from above, through the surface
	sun.light_color = Color(0.7, 0.92, 1.0)
	sun.light_energy = float(w[5])
	e.background_color = w[4]
	e.ambient_light_color = w[1]
	e.ambient_light_energy = float(w[2]) * (1.8 if deep_hall else 1.0)
	e.fog_light_color = w[3]
	# 記憶の間 is full of air: the hall is seen clearly, the water beyond its glass stays dark
	e.fog_density = 0.6 if deep_hall else float(w[0])
	e.fog_depth_begin = 14.0 if deep_hall else float(w[6])
	e.fog_depth_end = 120.0 if deep_hall else float(w[7])
	e.fog_sky_affect = 1.0
