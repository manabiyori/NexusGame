class_name TitleScreen
extends CanvasLayer
## Title shown over the live world: the camera circles the forest at dawn while the menu waits.
## Continue / new game descend into play without reloading; a new game over an existing save
## wipes it and rebuilds the world. Dev: --skip-title, --title-action=continue|new|worlds|join|pick-local|pick-shared.

signal play_started

const DAWN := 0.34
const DESCEND_SEC := 2.2
const GOLD := Color(1.0, 0.86, 0.52)
const INK := Color(0.93, 0.94, 0.9)
const GAME_UI := ["HUD", "Minimap", "WorldMap", "Journal", "PauseMenu", "CombatHud", "Monsters", "BuildBar"]
## Hidden (not just paused) while the title shows.
const HIDE_IN_TITLE := ["HUD", "Minimap", "CombatHud", "Monsters"]

## Set before a reload to go straight into play (new game over an old save).
static var skip_next := false

var world: Node3D
var _cam: Camera3D
var _t := 0.0
var _center := Vector3.ZERO
var _saved_time := 0.3
var _saved_frozen := false
var _root: Control
var _menu: VBoxContainer
var _confirm: VBoxContainer
var _loading: Label
var _fade: ColorRect
var _quality_btn: Button
var _busy := false
var _world_label: Label
var _worlds: WorldSelectMenu
var _join: JoinWorldMenu
var _column: VBoxContainer
var _kb_shift := 0.0 ## スマホ: キーボードが出ている間、入力欄が隠れないよう上へずらす量

static func should_show(args: PackedStringArray) -> bool:
	for a in args:
		if a == "--skip-title" or a.begins_with("--tour=") or a.begins_with("--cam") or a.begins_with("--teleport-to="):
			return false
	return true

func _ready() -> void:
	layer = 40
	visible = false

## 画面は初めて開くときに作る（起動の止まりを短く）
func _ensure_ui() -> void:
	if _root == null:
		_build_ui()

## Shows the title over `p_world`. Called at boot (at_boot = true) and from the pause menu.
func open(p_world: Node3D, at_boot := false) -> void:
	_ensure_ui()
	world = p_world
	_busy = false
	visible = true
	world.in_title = true
	world.player.input_enabled = false
	world.build.set_active(false)
	_set_game_ui(false)
	UiState.set_overlay(self, true)
	var env: EnvironmentController = world.env
	_saved_time = env.day.time_of_day
	_saved_frozen = env.frozen
	env.day.time_of_day = DAWN
	for a in OS.get_cmdline_user_args(): # dev: try other title light
		if a.begins_with("--title-time="):
			env.day.time_of_day = a.substr(13).to_float()
	env.frozen = true
	_set_showcase(true)
	_center = world.get_node("Landmarks").positions.get(&"giant_tree", Vector3.ZERO)
	_t = randf() * TitleFlyover.PERIOD
	_cam = Camera3D.new()
	_cam.far = Quality.title_far()
	_cam.fov = 60.0
	world.add_child(_cam)
	_cam.global_transform = TitleFlyover.pose(world.gen, _t, _center)
	_cam.current = true
	_show_menu()
	_root.visible = true
	_root.modulate.a = 0.0
	_fade.color.a = 1.0
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.0, 1.6)
	tw.parallel().tween_property(_root, "modulate:a", 1.0, 1.2).set_delay(0.7)
	for a in OS.get_cmdline_user_args() if at_boot else PackedStringArray():
		if a == "--title-action=continue" and Discovery.has_save():
			_continue.call_deferred()
		elif a == "--title-action=new":
			_new_game.call_deferred()
		elif a == "--title-action=worlds": # dev: the world choice (4-8)
			_open_worlds.call_deferred()
		elif a == "--title-action=join":
			_open_join.call_deferred()
		elif a == "--title-action=pick-local" or a == "--title-action=pick-shared":
			_pick_world.call_deferred(WorldMode.LOCAL if a.ends_with("local") else WorldMode.SHARED)

func _process(delta: float) -> void:
	if _cam and not _busy:
		_t += delta
		_cam.global_transform = TitleFlyover.pose(world.gen, _t, _center)
	if Mobile.active() and visible:
		_follow_keyboard()

## スマホ: 名前・合言葉の欄を押してキーボードが出たら、欄がキーボードの上に来るまで画面をずらす。
func _follow_keyboard() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		return
	var kb_px := DisplayServer.virtual_keyboard_get_height()
	var focus := get_viewport().gui_get_focus_owner()
	var want := 0.0
	if kb_px > 0 and focus is LineEdit:
		var view_h := get_viewport().get_visible_rect().size.y
		var kb := kb_px * view_h / maxf(DisplayServer.window_get_size().y, 1.0)
		want = keyboard_shift(focus.get_global_rect().end.y + _kb_shift, view_h - kb - 12.0)
	if want != _kb_shift:
		_kb_shift = want
		_column.offset_top = -want
		_column.offset_bottom = -want

## 欄の下の端（ずらす前）と、キーボードの上の端から、上へずらす量。
static func keyboard_shift(field_bottom: float, kb_top: float) -> float:
	return maxf(field_bottom - kb_top, 0.0)

func _set_game_ui(on: bool) -> void:
	for n in GAME_UI:
		var node := world.get_node(n)
		if not on:
			node.process_mode = Node.PROCESS_MODE_DISABLED
		else:
			node.process_mode = Node.PROCESS_MODE_ALWAYS if n == "PauseMenu" else Node.PROCESS_MODE_INHERIT
		if n in HIDE_IN_TITLE:
			node.visible = on

func _set_showcase(on: bool) -> void:
	Quality.showcase = on
	world.call("_on_quality_changed", Quality.current)

# --- flow -----------------------------------------------------------------

func _continue() -> void:
	_descend()

func _new_game_pressed() -> void:
	BootTrace.mark("new_game")
	if Discovery.has_save():
		_menu.visible = false
		_confirm.visible = true
		_confirm.get_child(1).grab_focus()
	else:
		_new_game()

func _new_game() -> void:
	if not Discovery.has_save():
		_descend()
		return
	_busy = true
	Discovery.reset()
	skip_next = true
	_menu.visible = false
	_confirm.visible = false
	_loading.visible = true
	UiState.set_overlay(self, false)
	await get_tree().process_frame
	await get_tree().process_frame
	BootTrace.mark("reload")
	await world.dismantle()
	get_tree().reload_current_scene()

## Glides the camera down behind the player, then hands control over.
func _descend() -> void:
	if _busy:
		return
	_busy = true
	BootTrace.mark("descend")
	var rig_cam: Camera3D = world.get_node("CameraRig/SpringArm3D/Camera3D")
	var from := _cam.global_transform
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.5)
	tw.parallel().tween_method(func(k: float):
		_cam.global_transform = from.interpolate_with(rig_cam.global_transform, k), 0.0, 1.0, DESCEND_SEC)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	_root.visible = false
	var env: EnvironmentController = world.env
	var jump := absf(env.day.time_of_day - _saved_time) > 0.03
	if jump: # hide the change of light behind a short fade
		var fade_out := create_tween()
		fade_out.tween_property(_fade, "color:a", 1.0, 0.35)
		await fade_out.finished
	env.day.time_of_day = _saved_time
	env.frozen = _saved_frozen
	_set_showcase(false)
	rig_cam.current = true
	_cam.queue_free()
	_cam = null
	if jump:
		var fade_in := create_tween()
		fade_in.tween_property(_fade, "color:a", 0.0, 0.6)
		await fade_in.finished
	visible = false
	world.in_title = false
	world.player.input_enabled = true
	_set_game_ui(true)
	UiState.set_overlay(self, false)
	BootTrace.mark("play")
	play_started.emit()

func _toggle_quality() -> void:
	var next := Quality.Level.HIGH if Quality.current == Quality.Level.LOW else Quality.Level.LOW
	Settings.save_quality(Settings.PATH, next)
	world.call("_on_quality_changed", next)
	_quality_btn.text = MenuStyle.quality_label(next)

# --- 4-8: which world's history ----------------------------------------------

func _small(text: String, size: int) -> Label:
	var l := _label(text, size, Color(INK, 0.85), 1, 0.0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(480, 0)
	return l

func _open_worlds() -> void:
	if _busy:
		return
	_menu.visible = false
	_join.visible = false
	_worlds.build(_item, _small, Discovery.extra)
	_worlds.visible = true

func _open_join() -> void:
	_menu.visible = false
	_worlds.visible = false
	_join.build(_item, _small, Discovery.extra)
	_join.visible = true

func _pick_world(mode: int) -> void:
	if mode == WorldMode.mode_of(Discovery.extra):
		_show_menu()
	elif mode == WorldMode.SHARED and not WorldMode.joined(Discovery.extra):
		_open_join()
	else:
		_switch_world(mode, {})

## Saves the history being played into its own place, chooses the other world, and rebuilds
## the world with it (the title shows again).
func _switch_world(mode: int, shared: Dictionary) -> void:
	if _busy:
		return
	_busy = true
	var env: EnvironmentController = world.env
	var title_time := env.day.time_of_day
	env.day.time_of_day = _saved_time
	world.in_title = false
	world.save_game()
	world.in_title = true
	env.day.time_of_day = title_time
	WorldMode.choose(Discovery.extra, mode, shared)
	Discovery.save_state()
	_worlds.visible = false
	_join.visible = false
	_loading.visible = true
	UiState.set_overlay(self, false)
	await get_tree().create_timer(0.6).timeout
	await world.dismantle()
	get_tree().reload_current_scene()

# --- look -----------------------------------------------------------------

func _show_menu() -> void:
	for c in _menu.get_children():
		_menu.remove_child(c)
		c.queue_free()
	if Discovery.has_save():
		_menu.add_child(_item("続きから", _continue))
	_menu.add_child(_item("はじめから", _new_game_pressed))
	_menu.add_child(_item("世界を選ぶ", _open_worlds))
	_quality_btn = _item(MenuStyle.quality_label(Quality.current), _toggle_quality)
	_menu.add_child(_quality_btn)
	_menu.add_child(_item("終了", func(): get_tree().quit()))
	_menu.visible = true
	_confirm.visible = false
	_loading.visible = false
	_worlds.visible = false
	_join.visible = false
	_world_label.text = WorldMode.label(Discovery.extra)
	_menu.get_child(0).grab_focus.call_deferred()

var crash_note: Label

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	# Darken the left side so the text reads over any sky or forest.
	var shade := TextureRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	var grad := Gradient.new()
	grad.set_color(0, Color(0.01, 0.03, 0.04, 0.82))
	grad.set_color(1, Color(0.01, 0.03, 0.04, 0.0))
	grad.add_point(0.32, Color(0.01, 0.03, 0.04, 0.55))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_to = Vector2(0.62, 0.0)
	shade.texture = gt
	_root.add_child(shade)

	var column := VBoxContainer.new()
	_column = column
	column.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	column.offset_left = 96
	column.offset_right = 600
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 0)
	_root.add_child(column)

	column.add_child(_label("PROJECT", 20, GOLD, 10, 0.0))
	column.add_child(_label("NEXUS", 64 if Mobile.active() else 104, INK, 16, 0.9)) # スマホは低い画面に入れる
	var rule := ColorRect.new()
	rule.color = Color(GOLD, 0.8)
	rule.custom_minimum_size = Vector2(72, 2)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(rule)
	column.add_child(_gap(16))
	column.add_child(_label("まだ誰も知らない世界を、発見しよう。", 19, Color(INK, 0.82), 2, 0.0))
	column.add_child(_gap(10))
	_world_label = _label("", 15, Color(GOLD, 0.8), 1, 0.0)
	column.add_child(_world_label)
	column.add_child(_gap(12 if Mobile.active() else 30))

	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 6)
	column.add_child(_menu)

	_confirm = VBoxContainer.new()
	_confirm.add_theme_constant_override("separation", 6)
	_confirm.visible = false
	_confirm.add_child(_label("これまでの発見と地図が消えます。はじめからにしますか？", 18, Color(INK, 0.9), 0, 0.0))
	_confirm.add_child(_item("はじめから始める", _new_game))
	_confirm.add_child(_item("もどる", _show_menu))
	column.add_child(_confirm)

	_worlds = WorldSelectMenu.new()
	_worlds.visible = false
	_worlds.picked.connect(_pick_world)
	_worlds.join_requested.connect(_open_join)
	_worlds.back.connect(_show_menu)
	column.add_child(_worlds)
	_join = JoinWorldMenu.new()
	_join.visible = false
	_join.joined.connect(func(d: Dictionary): _switch_world(WorldMode.SHARED, d))
	_join.back.connect(_open_worlds)
	column.add_child(_join)

	_loading = _label("世界を生成しています…", 20, Color(INK, 0.9), 2, 0.0)
	_loading.visible = false
	column.add_child(_loading)

	var keys := "WASD 移動　左クリック 攻撃　右クリック 回避　E 調べる・話す　1/2/3 技　K スキル　J 旅の目的　F 晶護　H 馬　I 持ち物　B 建築　M 地図　Esc メニュー"
	if Mobile.active():
		keys = "左半分をなぞって歩く　右半分をなぞって見回す　右下のボタンで攻撃・ジャンプ・調べる　右上のメニューから持ち物・地図など"
	var hint := _label(keys, 13, Color(INK, 0.5), 1, 0.0)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	hint.offset_left = 96
	hint.offset_right = 1000
	hint.offset_top = -52
	hint.offset_bottom = -28
	_root.add_child(hint)
	var ver := _label("第2段階 試作版", 13, Color(INK, 0.5), 1, 0.0)
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.offset_left = -240
	ver.offset_right = -40
	ver.offset_top = -52
	ver.offset_bottom = -28
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_root.add_child(ver)
	# スマホ: 前回が途中で止まっていたら、どこで止まったかを右上に小さく（実機でログが取れないため）
	crash_note = _label(BootTrace.previous_failure(), 13, Color(1.0, 0.8, 0.6, 0.75), 0, 0.0)
	crash_note.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	crash_note.offset_left = -640
	crash_note.offset_right = -24
	crash_note.offset_top = 16
	crash_note.offset_bottom = 40
	crash_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	crash_note.visible = crash_note.text != ""
	_root.add_child(crash_note)

	_fade = ColorRect.new()
	_fade.color = Color(0.01, 0.02, 0.03, 0.0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)

func _label(text: String, size: int, color: Color, spacing: int, embolden: float) -> Label:
	var l := Label.new()
	l.text = text
	var fv := FontVariation.new()
	fv.base_font = load(ProjectSettings.get_setting("gui/theme/custom_font")) as Font
	fv.spacing_glyph = spacing
	fv.variation_embolden = embolden
	l.add_theme_font_override("font", fv)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 6)
	return l

func _gap(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c

## Flat text item: dim at rest; gold with a left bar when hovered or focused.
func _item(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(300, 56 if Mobile.active() else 46)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_size_override("font_size", 24)
	b.add_theme_color_override("font_color", Color(INK, 0.72))
	for c in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, GOLD)
	var rest := StyleBoxFlat.new()
	rest.bg_color = Color(0, 0, 0, 0)
	rest.content_margin_left = 20
	rest.content_margin_right = 20
	rest.border_color = Color(GOLD, 0.0)
	rest.border_width_left = 3
	var on := rest.duplicate() as StyleBoxFlat
	on.bg_color = Color(GOLD, 0.09)
	on.border_color = GOLD
	for s in ["normal", "disabled"]:
		b.add_theme_stylebox_override(s, rest)
	for s in ["hover", "focus", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(s, on)
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(cb)
	return b
