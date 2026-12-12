extends Control
## Title screen: continue / new game / graphics quality / quit.

const WORLD := "res://scenes/world.tscn"

var _menu: VBoxContainer
var _confirm: VBoxContainer
var _loading: Label
var _quality_btn: Button

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/title_bg.gdshader")
	bg.material = mat
	add_child(bg)
	var center := VBoxContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	center.offset_left = -320
	center.offset_right = 320
	center.offset_top = -250
	center.offset_bottom = 250
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 14)
	add_child(center)
	var title := Label.new()
	title.text = "PROJECT: NEXUS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Color(0.95, 0.92, 0.8))
	center.add_child(title)
	var catch := Label.new()
	catch.text = "まだ誰も知らない世界を、発見しよう。"
	catch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	catch.add_theme_font_size_override("font_size", 22)
	catch.add_theme_color_override("font_color", Color(0.7, 0.9, 0.85))
	center.add_child(catch)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 30)
	center.add_child(gap)
	_menu = VBoxContainer.new()
	_menu.alignment = BoxContainer.ALIGNMENT_CENTER
	_menu.add_theme_constant_override("separation", 10)
	center.add_child(_menu)
	var has_save := Discovery.has_save()
	if has_save:
		_menu.add_child(_centered(MenuStyle.button("続きから", _continue)))
	_menu.add_child(_centered(MenuStyle.button("はじめから", _new_game_pressed)))
	_quality_btn = MenuStyle.button(MenuStyle.quality_label(Settings.load_quality(Settings.PATH, RenderingServer.get_video_adapter_name())), _toggle_quality)
	_menu.add_child(_centered(_quality_btn))
	_menu.add_child(_centered(MenuStyle.button("終了", func(): get_tree().quit())))
	_confirm = VBoxContainer.new()
	_confirm.visible = false
	_confirm.add_theme_constant_override("separation", 10)
	var q := Label.new()
	q.text = "これまでの発見と地図が消えます。はじめからにしますか？"
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.add_theme_font_size_override("font_size", 18)
	_confirm.add_child(q)
	_confirm.add_child(_centered(MenuStyle.button("はじめから始める", _new_game)))
	_confirm.add_child(_centered(MenuStyle.button("もどる", func(): _confirm.visible = false; _menu.visible = true)))
	center.add_child(_confirm)
	_loading = Label.new()
	_loading.text = "世界を生成しています…"
	_loading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading.add_theme_font_size_override("font_size", 22)
	_loading.visible = false
	center.add_child(_loading)
	var foot := Label.new()
	foot.text = "第1段階 試作版　｜　WASD：移動　Shift：走る　Space：ジャンプ　E：調べる　M：地図　Tab：図鑑　Esc：メニュー"
	foot.add_theme_font_size_override("font_size", 14)
	foot.add_theme_color_override("font_color", Color(0.7, 0.75, 0.75))
	foot.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	foot.offset_left = -560
	foot.offset_right = 560
	foot.offset_top = -40
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(foot)
	_menu.get_child(0).get_child(0).grab_focus()
	for a in OS.get_cmdline_user_args(): # dev: --title-action=continue|new
		if a == "--title-action=continue" and has_save:
			_continue.call_deferred()
		elif a == "--title-action=new":
			_new_game.call_deferred()

static func _centered(c: Control) -> CenterContainer:
	var cc := CenterContainer.new()
	cc.add_child(c)
	return cc

func _toggle_quality() -> void:
	var cur := Settings.load_quality(Settings.PATH, RenderingServer.get_video_adapter_name())
	var next := Quality.Level.HIGH if cur == Quality.Level.LOW else Quality.Level.LOW
	Settings.save_quality(Settings.PATH, next)
	_quality_btn.text = MenuStyle.quality_label(next)

func _new_game_pressed() -> void:
	if Discovery.has_save():
		_menu.visible = false
		_confirm.visible = true
		_confirm.get_child(1).get_child(0).grab_focus()
	else:
		_new_game()

func _new_game() -> void:
	Discovery.reset()
	_start()

func _continue() -> void:
	_start()

func _start() -> void:
	_menu.visible = false
	_confirm.visible = false
	_loading.visible = true
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file(WORLD)
