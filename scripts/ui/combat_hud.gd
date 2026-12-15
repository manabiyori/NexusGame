class_name CombatHud
extends CanvasLayer
## Health, level, coins, reward toasts, hurt flash and the "力尽きた" screen.

const BAR_W := 260.0

var combat: PlayerCombat
var _hp_fill: ColorRect
var _hp_lag: ColorRect
var _hp_text: Label
var _level: Label
var _coins: Label
var _xp_fill: ColorRect
var _toasts: VBoxContainer
var _vignette: TextureRect
var _down: ColorRect
var _down_title: Label
var _down_sub: Label
var _shield_lbl: Label
var _objective: Label
var _hint: PanelContainer
var _hint_text: Label
var _boss: Node ## the Boss shown in the top bar, if any
var _boss_root: Control
var _boss_name: Label
var _boss_fill: ColorRect
var _boss_lag: ColorRect
var _banner: Control
var _banner_title: Label
var _banner_sub: Label
const BOSS_W := 620.0

func _ready() -> void:
	layer = 4
	var panel := Control.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	panel.offset_left = 28
	panel.offset_top = -118
	panel.offset_right = 28 + BAR_W
	panel.offset_bottom = -52
	add_child(panel)
	_level = _label(18, Color(1, 0.9, 0.6))
	_level.position = Vector2(0, 0)
	panel.add_child(_level)
	_coins = _label(18, Color(0.85, 0.95, 1.0))
	_coins.position = Vector2(110, 0)
	_coins.size = Vector2(BAR_W - 110, 26)
	_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel.add_child(_coins)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.5)
	bg.position = Vector2(0, 30)
	bg.size = Vector2(BAR_W, 16)
	panel.add_child(bg)
	_hp_lag = ColorRect.new()
	_hp_lag.color = Color(1, 0.85, 0.6, 0.8)
	_hp_lag.position = Vector2(2, 32)
	_hp_lag.size = Vector2(BAR_W - 4, 12)
	panel.add_child(_hp_lag)
	_hp_fill = ColorRect.new()
	_hp_fill.color = Color(0.86, 0.26, 0.24)
	_hp_fill.position = Vector2(2, 32)
	_hp_fill.size = Vector2(BAR_W - 4, 12)
	panel.add_child(_hp_fill)
	_hp_text = _label(13, Color(1, 1, 1))
	_hp_text.position = Vector2(6, 29)
	panel.add_child(_hp_text)
	var xbg := ColorRect.new()
	xbg.color = Color(0, 0, 0, 0.45)
	xbg.position = Vector2(0, 50)
	xbg.size = Vector2(BAR_W, 4)
	panel.add_child(xbg)
	_xp_fill = ColorRect.new()
	_xp_fill.color = Color(0.95, 0.85, 0.4)
	_xp_fill.position = Vector2(0, 50)
	_xp_fill.size = Vector2(0, 4)
	panel.add_child(_xp_fill)
	_shield_lbl = _label(14, Color(0.85, 0.7, 1.0))
	_shield_lbl.position = Vector2(BAR_W + 12, 28)
	_shield_lbl.visible = false
	panel.add_child(_shield_lbl)
	_toasts = VBoxContainer.new()
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	_toasts.offset_left = 28
	_toasts.offset_top = 20
	_toasts.offset_right = 600
	_toasts.offset_bottom = 260
	_toasts.add_theme_constant_override("separation", 4)
	add_child(_toasts)
	_vignette = TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.6, 0, 0, 0))
	g.add_point(0.55, Color(0.6, 0, 0, 0))
	g.set_color(g.get_point_count() - 1, Color(0.7, 0.02, 0.02, 0.85))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 0.5)
	_vignette.texture = gt
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.modulate.a = 0.0
	add_child(_vignette)
	_down = ColorRect.new()
	_down.color = Color(0, 0, 0, 1)
	_down.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_down.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_down.modulate.a = 0.0
	add_child(_down)
	_down_title = _label(48, Color(0.95, 0.85, 0.75))
	_down_title.text = "力尽きた…"
	_down_title.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_down_title.offset_left = -300
	_down_title.offset_right = 300
	_down_title.offset_top = -50
	_down_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_down.add_child(_down_title)
	_down_sub = _label(20, Color(0.8, 0.8, 0.8))
	_down_sub.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_down_sub.offset_left = -300
	_down_sub.offset_right = 300
	_down_sub.offset_top = 20
	_down_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_down.add_child(_down_sub)

	_build_boss_bar()
	_build_banner()
	_objective = _label(17, Color(1.0, 0.92, 0.72))
	_objective.position = Vector2(28, 22)
	_objective.size = Vector2(560, 26)
	add_child(_objective)
	_hint = PanelContainer.new()
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_hint.offset_left = -330
	_hint.offset_right = 330
	_hint.offset_top = 118
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var hs := StyleBoxFlat.new()
	hs.bg_color = Color(0.02, 0.04, 0.05, 0.72)
	hs.border_color = Color(0.93, 0.82, 0.52, 0.5)
	hs.set_border_width_all(1)
	hs.set_corner_radius_all(5)
	hs.content_margin_left = 18
	hs.content_margin_right = 18
	hs.content_margin_top = 8
	hs.content_margin_bottom = 8
	_hint.add_theme_stylebox_override("panel", hs)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.visible = false
	add_child(_hint)
	_hint_text = _label(18, Color(1, 1, 1))
	_hint_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_child(_hint_text)

## The current goal, always shown at the top left ("" hides it).
func set_objective(text: String) -> void:
	_objective.text = ("目的：" + text) if text != "" else ""

## A beginner hint under the compass ("" hides it). A new hint pops in.
func set_hint(text: String) -> void:
	if text == _hint_text.text and _hint.visible == (text != ""):
		return
	_hint_text.text = text
	_hint.visible = text != ""
	if _hint.visible:
		_hint.modulate.a = 0.0
		_hint.create_tween().tween_property(_hint, "modulate:a", 1.0, 0.4)

func _build_boss_bar() -> void:
	_boss_root = Control.new()
	_boss_root.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_boss_root.offset_left = -BOSS_W * 0.5
	_boss_root.offset_right = BOSS_W * 0.5
	_boss_root.offset_top = 64
	_boss_root.offset_bottom = 110
	_boss_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_root.visible = false
	add_child(_boss_root)
	_boss_name = _label(22, Color(1.0, 0.88, 0.7))
	_boss_name.size = Vector2(BOSS_W, 28)
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_root.add_child(_boss_name)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.6)
	bg.position = Vector2(0, 30)
	bg.size = Vector2(BOSS_W, 14)
	_boss_root.add_child(bg)
	_boss_lag = ColorRect.new()
	_boss_lag.color = Color(1, 0.85, 0.6, 0.85)
	_boss_lag.position = Vector2(2, 32)
	_boss_lag.size = Vector2(BOSS_W - 4, 10)
	_boss_root.add_child(_boss_lag)
	_boss_fill = ColorRect.new()
	_boss_fill.color = Color(0.78, 0.2, 0.3)
	_boss_fill.position = Vector2(2, 32)
	_boss_fill.size = Vector2(BOSS_W - 4, 10)
	_boss_root.add_child(_boss_fill)
	var notch := ColorRect.new() # marks the half-HP turn into phase two
	notch.color = Color(1, 1, 1, 0.5)
	notch.position = Vector2(BOSS_W * 0.5 - 1, 29)
	notch.size = Vector2(2, 16)
	_boss_root.add_child(notch)

func _build_banner() -> void:
	_banner = Control.new()
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_banner.offset_left = -420
	_banner.offset_right = 420
	_banner.offset_top = -170
	_banner.offset_bottom = -40
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.modulate.a = 0.0
	add_child(_banner)
	# a soft dark band behind the words, so they read over a bright sky or snow
	var band := TextureRect.new()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.42), Color(0, 0, 0, 0.42), Color(0, 0, 0, 0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 4
	band.texture = gt
	band.stretch_mode = TextureRect.STRETCH_SCALE
	band.position = Vector2(0, -6)
	band.size = Vector2(840, 130)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_child(band)
	_banner_title = _label(44, Color(1.0, 0.9, 0.6))
	_banner_title.size = Vector2(840, 60)
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_title.add_theme_constant_override("outline_size", 10)
	_banner_title.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08, 0.95))
	_banner_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_banner_title.add_theme_constant_override("shadow_offset_x", 2)
	_banner_title.add_theme_constant_override("shadow_offset_y", 3)
	_banner.add_child(_banner_title)
	_banner_sub = _label(20, Color(0.95, 0.95, 0.95))
	_banner_sub.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_banner_sub.add_theme_constant_override("shadow_offset_x", 1)
	_banner_sub.add_theme_constant_override("shadow_offset_y", 2)
	_banner_sub.position = Vector2(0, 66)
	_banner_sub.size = Vector2(840, 60)
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner.add_child(_banner_sub)

## Shows the top boss bar for `b` (a Boss) until it dies or `hide_boss` is called.
func show_boss(b: Node) -> void:
	_boss = b
	_boss_name.text = b.display_name()
	_boss_lag.size.x = (BOSS_W - 4) * b.ratio()
	_boss_root.visible = true

func hide_boss() -> void:
	_boss = null
	_boss_root.visible = false

## Big centred words that fade in and out (a power gained, a boss awakening).
func banner(title: String, sub: String, c := Color(1.0, 0.9, 0.6), hold := 3.5) -> void:
	_banner_until = _now() + 0.5 + hold + 0.9
	_banner_title.text = title
	_banner_title.add_theme_color_override("font_color", c)
	_banner_sub.text = sub
	var tw := _banner.create_tween()
	tw.tween_property(_banner, "modulate:a", 1.0, 0.5)
	tw.tween_interval(hold)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.9)

var _banner_until := 0.0
var _fade_until := 0.0

static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

## A banner is on screen (or fading).
func banner_busy() -> bool:
	return _now() < _banner_until

func boss_shown() -> bool:
	return _boss_root.visible

## The screen is going to black / is black (death, dungeon doors, sleeping).
func fading() -> bool:
	return _now() < _fade_until or _down.modulate.a > 0.01

func _label(size: int, c: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	return l

func setup(c: PlayerCombat) -> void:
	combat = c
	c.hurt.connect(func(_n): _vignette.modulate.a = 1.0)
	c.reward.connect(toast)

func toast(text: String) -> void:
	var l := _label(20, Color(1, 0.96, 0.85))
	l.text = text
	_toasts.add_child(l)
	if _toasts.get_child_count() > 6:
		_toasts.get_child(0).queue_free()
	var tw := l.create_tween()
	tw.tween_interval(3.2)
	tw.tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)

## Fades to black with a title and subtitle, calls `mid` while black, then fades back.
## `wait` is how long to linger before fading (the death pose plays during it).
func show_fade(title: String, sub: String, mid: Callable, wait := 1.2) -> void:
	_down_title.text = title
	_down_sub.text = sub
	_fade_until = _now() + wait + 1.0 + 1.6 + 1.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_interval(wait)
	tw.tween_property(_down, "modulate:a", 1.0, 1.0)
	tw.tween_interval(1.6)
	tw.tween_callback(mid)
	tw.tween_property(_down, "modulate:a", 0.0, 1.0)

## A short blink to black (climbing a tower, a transfer): `mid` runs while black.
func quick_fade(mid: Callable, hold := 0.4) -> void:
	_down_title.text = ""
	_down_sub.text = ""
	_fade_until = _now() + 0.3 + hold + 0.3
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_down, "modulate:a", 1.0, 0.3)
	tw.tween_callback(mid)
	tw.tween_interval(hold)
	tw.tween_property(_down, "modulate:a", 0.0, 0.3)

func _process(delta: float) -> void:
	if combat == null:
		return
	var s := combat.stats
	var r := float(s.hp) / s.max_hp()
	_hp_fill.size.x = (BAR_W - 4) * r
	_hp_lag.size.x = move_toward(_hp_lag.size.x, _hp_fill.size.x, delta * 120.0)
	_hp_text.text = "HP %d / %d" % [s.hp, s.max_hp()]
	_hp_fill.color = Color(0.86, 0.26, 0.24) if r > 0.3 else Color(1.0, 0.15, 0.15).lerp(Color(0.6, 0.1, 0.1), 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.01))
	_level.text = "Lv %d" % s.level
	_coins.text = "%d 晶貨" % combat.inv.coins
	_xp_fill.size.x = BAR_W * clampf(float(s.xp) / PlayerStats.exp_to_next(s.level), 0.0, 1.0)
	_vignette.modulate.a = move_toward(_vignette.modulate.a, 0.0, delta * 1.5)
	_shield_lbl.visible = combat.powers.has(&"crystal_guard")
	if _shield_lbl.visible:
		if combat.shielded():
			_shield_lbl.text = "◆ 晶護 展開中"
		elif combat.shield_cd > 0.0:
			_shield_lbl.text = "◇ 晶護 あと%d秒" % ceili(combat.shield_cd)
		else:
			_shield_lbl.text = "◆ 晶護 [F] 使える"
	if _boss_root.visible:
		if not is_instance_valid(_boss) or not _boss.alive():
			hide_boss()
		else:
			var br: float = _boss.ratio()
			_boss_fill.size.x = (BOSS_W - 4) * br
			_boss_lag.size.x = move_toward(_boss_lag.size.x, _boss_fill.size.x, delta * 160.0)
			_boss_fill.color = Color(0.78, 0.2, 0.3) if _boss.brain.phase == 1 else Color(0.95, 0.35, 0.15)
