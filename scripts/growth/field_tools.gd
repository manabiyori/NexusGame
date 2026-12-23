class_name FieldTools
extends Node
## The three tools made with 技術 (made once, kept for good). [T] picks the next one, [G] uses it.
##   夜灯 (lamp): a warm light over the hero's head, on / off.
##   遠見の筒 (scope): hold [G] to look far: the map clears ahead, unfound entrances and
##     discoveries get a gold mark; an entrance watched for 1 s counts as found.
##   方位石 (bearing): points the compass at the nearest undiscovered thing for 20 s.
## Logic runs through tick() / handle_input() so tests can drive it without the scene.

signal toast(text: String)

const LAMP_COLOR := Color(1.0, 0.82, 0.55)
const LAMP_ENERGY := 1.6
const LAMP_HEIGHT := 2.5
const SCOPE_FOV := 0.35 ## share of the normal field of view while looking
const SCOPE_EASE := 0.25 ## s to zoom in / out
const SCOPE_WARMUP := 0.5
const SCOPE_STEP := 0.5
const SCOPE_LOCK := 1.0 ## s an entrance must stay marked to count as found
const SCOPE_REVEAL_R := 24.0
const SCOPE_MARKS := 3
const SCOPE_WALK := 0.4
const BEARING_TIME := 20.0
const BEARING_FOUND_CD := 10.0

var studies: Studies
var player: Player ## null in tests
var camera: Camera3D
var rig: FollowCamera ## pulled in to the eyes while looking (null in tests)
var compass: Compass
var world_map: Node ## shows the bearing ring (has a `beacon` property)
## Hooks set by the world (tests set them directly).
var view_pos: Callable ## -> Vector3: where the hero stands
var view_dir: Callable ## -> Vector3: where the camera looks
var on_screen: Callable ## (pos) -> bool
var reveal: Callable ## (pos, radius): clears the map, giving 探索 experience
var spot_targets: Callable ## -> [{id, pos, kind (&"dungeon"/&"discovery"), name}], unfound only
var bearing_targets: Callable ## -> [{id, pos}], undiscovered only
var dungeon_found: Callable ## (site id)

var in_dungeon := false
var riding := false
var blocked := false ## a menu or talk is open, the hero is down, ...

var lamp_on := false
var light: OmniLight3D
var scoping := false
var scope_k := 0.0
var marks: Array = [] ## [{id, pos, kind, name, dist}]
var bearing_cd := 0.0
var bearing_left := 0.0
var bearing_target := {}

var _base_fov := 0.0
var _held_prev := false
var _denied := false
var _scope_t := 0.0
var _next_step := 0.0
var _seen := {} ## id -> seconds marked without a break
var _locked := {} ## entrances found through the tube
var _t := 0.0
var _layer: CanvasLayer
var _vignette: ColorRect
var _marks_view: Control
var _hud: Label

func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 3
	add_child(_layer)
	_vignette = ColorRect.new() # a round eyepiece: dark outside a circle
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
void fragment() {
	vec2 d = (SCREEN_UV - 0.5) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float r = length(d);
	COLOR = vec4(0.0, 0.0, 0.0, mix(0.0, 0.96, smoothstep(0.40, 0.47, r)) + 0.1 * smoothstep(0.30, 0.42, r));
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_vignette.material = mat
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.modulate.a = 0.0
	_layer.add_child(_vignette)
	_marks_view = Control.new()
	_marks_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks_view.draw.connect(_draw_marks)
	_layer.add_child(_marks_view)
	_hud = Label.new()
	_hud.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_hud.offset_left = -720
	_hud.offset_right = -220 # left of the minimap
	_hud.offset_top = -62
	_hud.offset_bottom = -34
	if Mobile.active(): # スマホ: 右下は指のボタン。右上の地図の下へ
		_hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		_hud.offset_left = -520
		_hud.offset_right = -20
		_hud.offset_top = 292
		_hud.offset_bottom = 320
	_hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hud.add_theme_font_size_override("font_size", 18)
	_hud.add_theme_color_override("font_color", Color(1.0, 0.92, 0.75))
	_hud.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_hud.add_theme_constant_override("outline_size", 6)
	_layer.add_child(_hud)
	if not on_screen.is_valid():
		on_screen = _camera_sees

func _process(delta: float) -> void:
	if player == null or studies == null:
		return
	in_dungeon = player.in_dungeon
	riding = player.riding()
	blocked = UiState.any_open() or not player.input_enabled or player.combat.stats.is_dead() or player.building
	var held := Input.is_action_pressed("tool_use")
	handle_input(Input.is_action_just_pressed("tool_use"), held, Input.is_action_just_pressed("tool_next"))
	tick(delta, held and not blocked)
	player.speed_mult = SCOPE_WALK if scoping else 1.0
	if rig:
		rig.close_up = scope_k
	player.model.visible = scope_k < 0.5 # the camera is in the hero's head
	if compass:
		compass.beacon = bearing_target.get("pos", Vector3.INF)
	if world_map:
		world_map.beacon = bearing_target.get("pos", Vector3.INF)
	_update_hud()

## Key presses: [G] just pressed, [G] held, [T] just pressed.
func handle_input(use_pressed: bool, _use_held: bool, next_pressed: bool) -> void:
	if blocked:
		return
	if next_pressed and studies.tools.size() > 1:
		studies.next_tool()
	if use_pressed:
		use()

## [G]: lamp on/off, bearing stone. The scope works while held (tick).
func use() -> void:
	if studies.tools.is_empty() or studies.tool_sel == &"":
		toast.emit("道具を持っていない（［L］学問帳の技術で作れる）")
		return
	match studies.tool_sel:
		&"lamp":
			set_lamp(not lamp_on)
			toast.emit("夜灯をともした" if lamp_on else "夜灯を消した")
		&"bearing":
			_use_bearing()

func set_lamp(on: bool) -> void:
	lamp_on = on
	if light == null:
		light = OmniLight3D.new()
		light.name = "NightLamp"
		light.light_color = LAMP_COLOR
		light.light_energy = LAMP_ENERGY
		light.shadow_enabled = false
		light.omni_attenuation = 0.9
		if player:
			player.add_child(light)
			light.position = Vector3(0, LAMP_HEIGHT, 0)
		else:
			add_child(light)
	light.omni_range = studies.lamp_range()
	light.visible = on

func tick(delta: float, held: bool) -> void:
	_t += delta
	bearing_cd = maxf(bearing_cd - delta, 0.0)
	if bearing_left > 0.0:
		bearing_left -= delta
		if bearing_left <= 0.0:
			bearing_target = {}
	if light:
		light.omni_range = studies.lamp_range()
		light.light_energy = LAMP_ENERGY * (1.0 + 0.08 * sin(_t * 9.0) * sin(_t * 5.3 + 1.0))
	_tick_scope(delta, held)

# --- 遠見の筒 -----------------------------------------------------------------------

func _tick_scope(delta: float, held: bool) -> void:
	var want := held and studies.tool_sel == &"scope" and studies.has_tool(&"scope")
	if want and not _held_prev:
		_denied = in_dungeon or riding
		if in_dungeon:
			toast.emit("ここでは使えない")
		elif riding:
			toast.emit("馬を降りて使う")
	_held_prev = want
	var active := want and not _denied and not in_dungeon and not riding
	if active and not scoping:
		_scope_t = 0.0
		_next_step = 0.0
	if not active and scoping:
		marks = []
		_seen = {}
	scoping = active
	if camera:
		if active and scope_k <= 0.0:
			_base_fov = camera.fov
		scope_k = move_toward(scope_k, 1.0 if active else 0.0, delta / SCOPE_EASE)
		if _base_fov > 0.0:
			camera.fov = _base_fov * lerpf(1.0, SCOPE_FOV, smoothstep(0.0, 1.0, scope_k))
			if scope_k <= 0.0:
				camera.fov = _base_fov
				_base_fov = 0.0
	if _vignette:
		_vignette.modulate.a = scope_k
		_marks_view.queue_redraw()
	if not active:
		return
	_scope_t += delta
	if _scope_t < SCOPE_WARMUP:
		return
	_next_step -= delta
	if _next_step <= 0.0:
		_next_step += SCOPE_STEP
		_scope_step()

## Flat points ahead of `from` along `fwd` at each distance.
static func scope_points(from: Vector3, fwd: Vector3, dists: Array) -> Array:
	var f := Vector3(fwd.x, 0, fwd.z).normalized()
	var out := []
	for d in dists:
		out.append(from + f * float(d))
	return out

func _scope_step() -> void:
	var from: Vector3 = view_pos.call()
	var fwd: Vector3 = view_dir.call()
	if reveal.is_valid():
		for p in scope_points(from, fwd, studies.scope_dists()):
			reveal.call(p, SCOPE_REVEAL_R)
	if not spot_targets.is_valid():
		return
	var seen_now := []
	var rng := studies.scope_spot_range()
	for t in spot_targets.call():
		if _locked.has(t["id"]):
			continue
		var d := Vector2(t["pos"].x - from.x, t["pos"].z - from.z).length()
		if d <= rng and on_screen.call(t["pos"]):
			var m: Dictionary = t.duplicate()
			m["dist"] = d
			seen_now.append(m)
	seen_now.sort_custom(func(a, b): return a["dist"] < b["dist"])
	seen_now = seen_now.slice(0, SCOPE_MARKS)
	var seen := {}
	for m in seen_now:
		var id: StringName = m["id"]
		seen[id] = _seen.get(id, -SCOPE_STEP) + SCOPE_STEP
		studies.on_scoped(id)
		if m["kind"] == &"dungeon" and seen[id] >= SCOPE_LOCK - 0.001:
			_locked[id] = true
			if dungeon_found.is_valid():
				dungeon_found.call(id)
			toast.emit("%s を見つけた（地図に記した）" % m["name"])
	_seen = seen
	marks = seen_now.filter(func(m): return not _locked.has(m["id"]))

func _camera_sees(pos: Vector3) -> bool:
	if camera == null or not camera.is_inside_tree() or camera.is_position_behind(pos):
		return false
	var sp := camera.unproject_position(pos + Vector3.UP * 1.5)
	return camera.get_viewport().get_visible_rect().grow(-20.0).has_point(sp)

func _draw_marks() -> void:
	if not scoping or camera == null or not camera.is_inside_tree():
		return
	var font := ThemeDB.fallback_font
	for m in marks:
		var p: Vector3 = m["pos"] + Vector3.UP * 3.0
		if camera.is_position_behind(p):
			continue
		var sp := camera.unproject_position(p)
		var s := 9.0 + 2.0 * sin(_t * 6.0)
		var c := Color(1.0, 0.82, 0.3)
		_marks_view.draw_colored_polygon(PackedVector2Array([sp + Vector2(0, -s), sp + Vector2(s, 0), sp + Vector2(0, s), sp + Vector2(-s, 0)]), c)
		var txt := "約%dm" % (roundi(m["dist"] / 10.0) * 10)
		_marks_view.draw_string_outline(font, sp + Vector2(-30, -16), txt, HORIZONTAL_ALIGNMENT_CENTER, 60, 16, 5, Color(0, 0, 0, 0.9))
		_marks_view.draw_string(font, sp + Vector2(-30, -16), txt, HORIZONTAL_ALIGNMENT_CENTER, 60, 16, c)

# --- 方位石 -------------------------------------------------------------------------

## The nearest candidate within `max_d` of `from` (flat distance), or {}.
static func nearest(from: Vector3, candidates: Array, max_d: float) -> Dictionary:
	var best := {}
	var best_d := max_d
	for c in candidates:
		var d := Vector2(c["pos"].x - from.x, c["pos"].z - from.z).length()
		if d <= best_d:
			best = c
			best_d = d
	return best

func _use_bearing() -> void:
	if in_dungeon:
		toast.emit("ここでは使えない")
		return
	if bearing_cd > 0.0:
		toast.emit("方位石はまだ使えない（あと%d秒）" % ceili(bearing_cd))
		return
	var cands: Array = bearing_targets.call() if bearing_targets.is_valid() else []
	if cands.is_empty():
		toast.emit("この島の発見は、すべて集めた")
		return
	var n := nearest(view_pos.call(), cands, studies.bearing_range())
	if n.is_empty():
		toast.emit("近くには、まだ見つけていないものがない")
		return
	bearing_target = n
	bearing_left = BEARING_TIME
	bearing_cd = studies.bearing_cooldown()
	toast.emit("方位石が、まだ見ぬものの方角を指している")

## A discovery was registered: the bearing stone answers if it was the one it pointed at.
func on_registered(id: StringName) -> void:
	if not bearing_target.is_empty() and bearing_target["id"] == id:
		bearing_target = {}
		bearing_left = 0.0
		bearing_cd = minf(bearing_cd, BEARING_FOUND_CD)
		toast.emit("方位石が応えた")

# --- small display at the bottom right -------------------------------------------------

func hud_text() -> String:
	match studies.tool_sel:
		&"lamp":
			return "［T］夜灯　［G］%s" % ("消す" if lamp_on else "ともす")
		&"scope":
			return "［T］遠見の筒　［G］押している間のぞく"
		&"bearing":
			return "［T］方位石　［G］使う" + ("（待ち時間 あと%d秒）" % ceili(bearing_cd) if bearing_cd > 0.0 else "")
	return ""

func _update_hud() -> void:
	if _hud:
		_hud.text = hud_text()
		_hud.visible = not studies.tools.is_empty() and not UiState.any_open() and not player.building
