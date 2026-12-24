class_name CharacterCreate
extends CanvasLayer
## Character creation: choose a young traveler (male / female), hairstyle and hair colour.
## Shown once, on a new game or the first load of a save from before phase 3.

signal chosen(look: HeroLook)

const GOLD := Color(0.93, 0.82, 0.52)
const INK := Color(0.93, 0.95, 0.92)
const HAIR_NAMES := {"Hair_SimpleParted": "分け髪", "Hair_Buzzed": "短髪", "Hair_Long": "肩までの髪", "Hair_Buns": "お団子"}

var look := HeroLook.new()
var _model: HeroModel
var _pivot: Node3D
var _sex_btns: Array[Button] = []
var _hair_label: Label
var _color_btns: Array[Button] = []
var _ok: Button

func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

func open() -> void:
	if visible:
		return
	_build()
	visible = true
	get_tree().paused = true
	if Mobile.active(): # スマホ: 後ろの世界は見えないので描かない
		get_viewport().disable_3d = true
	UiState.set_overlay(self, true)
	_ok.grab_focus()

func _build() -> void:
	for c in get_children():
		c.queue_free()
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.05, 0.06, 0.96)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 40)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(row)
	row.add_child(_preview())
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.custom_minimum_size = Vector2(380, 0)
	col.add_theme_constant_override("separation", 14)
	row.add_child(col)
	col.add_child(_label("旅立ちの前に", 34, GOLD))
	col.add_child(_label("あなたの姿を決めてください。あとからは変えられません。", 16, Color(INK, 0.75)))
	col.add_child(_label("性別", 20, INK))
	var sexes := HBoxContainer.new()
	sexes.add_theme_constant_override("separation", 10)
	col.add_child(sexes)
	_sex_btns.clear()
	for s in [[&"male", "男性"], [&"female", "女性"]]:
		var b := _button(s[1], func(): _set_sex(s[0]))
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(150, 44)
		var on := StyleBoxFlat.new()
		on.bg_color = Color(GOLD, 0.25)
		on.border_color = GOLD
		on.set_border_width_all(2)
		on.set_corner_radius_all(5)
		b.add_theme_stylebox_override("pressed", on)
		b.add_theme_color_override("font_pressed_color", GOLD)
		sexes.add_child(b)
		_sex_btns.append(b)
	col.add_child(_label("髪型", 20, INK))
	var hair := HBoxContainer.new()
	hair.add_theme_constant_override("separation", 10)
	col.add_child(hair)
	hair.add_child(_button("◀", func(): _step_hair(-1)))
	_hair_label = _label("", 20, INK)
	_hair_label.custom_minimum_size = Vector2(170, 0)
	_hair_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hair.add_child(_hair_label)
	hair.add_child(_button("▶", func(): _step_hair(1)))
	col.add_child(_label("髪の色", 20, INK))
	var colors := HBoxContainer.new()
	colors.add_theme_constant_override("separation", 8)
	col.add_child(colors)
	_color_btns.clear()
	for i in HeroLook.HAIR_COLORS.size():
		var b := _button("", func(): _set_color(i))
		b.custom_minimum_size = Vector2(52, 40)
		b.tooltip_text = HeroLook.HAIR_COLOR_NAMES[i]
		var sb := StyleBoxFlat.new()
		sb.bg_color = HeroLook.HAIR_COLORS[i]
		sb.set_corner_radius_all(5)
		b.add_theme_stylebox_override("normal", sb)
		var sf := sb.duplicate() as StyleBoxFlat
		sf.set_border_width_all(3)
		sf.border_color = GOLD
		b.add_theme_stylebox_override("hover", sf)
		b.add_theme_stylebox_override("focus", sf)
		b.add_theme_stylebox_override("pressed", sf)
		colors.add_child(b)
		_color_btns.append(b)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 16)
	col.add_child(gap)
	_ok = _button("この姿で旅立つ", _confirm)
	_ok.custom_minimum_size = Vector2(0, 52)
	_ok.add_theme_font_size_override("font_size", 22)
	col.add_child(_ok)
	_refresh()

func _preview() -> Control:
	var box := SubViewportContainer.new()
	box.stretch = true
	box.custom_minimum_size = Vector2(460, 640)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_DISABLED if Mobile.active() else Viewport.MSAA_4X
	box.add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.6, 0.68)
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	vp.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-30, 35, 0)
	key.light_energy = 1.2
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 200, 0)
	rim.light_color = Color(0.7, 0.85, 1.0)
	rim.light_energy = 0.8
	vp.add_child(rim)
	_pivot = Node3D.new()
	vp.add_child(_pivot)
	var cam := Camera3D.new()
	cam.fov = 30
	cam.position = Vector3(0, 1.05, 5.6)
	vp.add_child(cam)
	cam.look_at_from_position(cam.position, Vector3(0, 0.92, 0))
	return box

func _process(delta: float) -> void:
	if visible and _pivot:
		_pivot.rotation.y += delta * 0.5

func _rebuild_model() -> void:
	if _model:
		_model.queue_free()
	_model = HeroModel.new()
	_pivot.add_child(_model)
	_model.build(look)
	_model.set_outfit(OutfitDb.parts(look.sex, &"traveler_coat"), Color.WHITE, OutfitDb.skin(look.sex, &"traveler_coat"))
	_model.anim.play("Idle")

func _set_sex(s: StringName) -> void:
	look.sex = s
	look.hair = 0
	_refresh()

func _step_hair(d: int) -> void:
	var n := HeroLook.hair_options(look.sex).size()
	look.hair = posmod(look.hair + d, n)
	_refresh()

func _set_color(i: int) -> void:
	look.hair_color = i
	_refresh()

func _refresh() -> void:
	for i in _sex_btns.size():
		_sex_btns[i].button_pressed = HeroLook.SEXES[i] == look.sex
	var stem: String = HeroLook.hair_options(look.sex)[look.hair]
	_hair_label.text = HAIR_NAMES.get(stem, stem)
	_rebuild_model()

func _confirm() -> void:
	visible = false
	get_tree().paused = false
	get_viewport().disable_3d = false
	UiState.set_overlay(self, false)
	if _model:
		_model.queue_free()
		_model = null
	chosen.emit(look)

func _label(t: String, size: int, c: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _button(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(cb)
	return b
