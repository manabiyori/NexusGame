extends CanvasLayer
## In-game HUD: compass, discovery counter, stamina bar (only while not full).

var player: Player
var _compass: Compass
var _count: Label
var _stamina_bg: ColorRect
var _stamina: ColorRect

func setup(p_player: Player, rig: FollowCamera, discoveries: DiscoveryWorld) -> void:
	player = p_player
	_compass.player = p_player
	_compass.camera_rig = rig
	_compass.discoveries = discoveries
	Discovery.discovered.connect(func(_d): _update_count())
	_update_count()

func _ready() -> void:
	layer = 3
	_compass = Compass.new()
	_compass.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_compass.offset_left = -300
	_compass.offset_right = 300
	_compass.offset_top = 14
	_compass.offset_bottom = 50
	add_child(_compass)
	_count = Label.new()
	_count.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_count.offset_left = -260
	_count.offset_right = -24
	_count.offset_top = 16
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count.add_theme_font_size_override("font_size", 20)
	_count.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_count.add_theme_constant_override("outline_size", 5)
	add_child(_count)
	_stamina_bg = ColorRect.new()
	_stamina_bg.color = Color(0, 0, 0, 0.45)
	_stamina_bg.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_stamina_bg.offset_left = 28
	_stamina_bg.offset_top = -44
	_stamina_bg.offset_right = 248
	_stamina_bg.offset_bottom = -34
	add_child(_stamina_bg)
	_stamina = ColorRect.new()
	_stamina.color = Color(0.55, 0.95, 0.75)
	_stamina.size = Vector2(220, 10)
	_stamina_bg.add_child(_stamina)

func compass() -> Compass:
	return _compass

func _update_count() -> void:
	_count.text = "図鑑  %d / %d" % [Discovery.count(), Discovery.total()]

func _process(delta: float) -> void:
	if player == null:
		return
	var r := player.stamina.ratio()
	_stamina.size.x = 220.0 * r
	_stamina.color = Color(0.95, 0.45, 0.35) if not player.stamina.can_sprint() else Color(0.55, 0.95, 0.75)
	var target_a := 0.0 if r >= 0.999 else 1.0
	_stamina_bg.modulate.a = move_toward(_stamina_bg.modulate.a, target_a, delta * 3.0)
