extends CanvasLayer
## Bottom-right circular minimap, north-up, centered on the player.

const SIZE := 190.0
const ZOOM := 0.2 # fraction of the world shown across

var exploration: Exploration
var player: Player
var _map: ColorRect
var _arrow: Polygon2D

func setup(p_exploration: Exploration, p_player: Player) -> void:
	exploration = p_exploration
	player = p_player

func _ready() -> void:
	layer = 4
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	root.offset_left = -SIZE - 24
	root.offset_top = -SIZE - 24
	root.offset_right = -24
	root.offset_bottom = -24
	add_child(root)
	_map = ColorRect.new()
	_map.size = Vector2(SIZE, SIZE)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/map_view.gdshader")
	mat.set_shader_parameter("circle", true)
	mat.set_shader_parameter("zoom", ZOOM)
	_map.material = mat
	root.add_child(_map)
	_arrow = _make_arrow(9.0)
	_arrow.position = Vector2(SIZE, SIZE) * 0.5
	root.add_child(_arrow)
	var n := Label.new()
	n.text = "N"
	n.add_theme_font_size_override("font_size", 16)
	n.add_theme_color_override("font_outline_color", Color.BLACK)
	n.add_theme_constant_override("outline_size", 4)
	n.position = Vector2(SIZE * 0.5 - 6, -4)
	root.add_child(n)

static func _make_arrow(s: float) -> Polygon2D:
	var a := Polygon2D.new()
	a.polygon = PackedVector2Array([Vector2(0, -s * 1.3), Vector2(s * 0.8, s), Vector2(0, s * 0.45), Vector2(-s * 0.8, s)])
	a.color = Color(1.0, 0.92, 0.5)
	return a

func _process(_delta: float) -> void:
	if exploration == null or exploration.base_tex == null:
		return
	var mat := _map.material as ShaderMaterial
	mat.set_shader_parameter("base_tex", exploration.base_tex)
	mat.set_shader_parameter("fog_tex", exploration.fog_tex)
	mat.set_shader_parameter("center", Exploration.to_uv(player.global_position))
	_arrow.rotation = -player.model.rotation.y

## スマホ: 右下は指のボタンなので、小さくして右上（メニューの下）へ。
func move_for_touch() -> void:
	var root: Control = get_node("Root")
	var k := 0.7
	root.scale = Vector2(k, k)
	root.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	root.offset_left = -SIZE * k - 20
	root.offset_right = -20
	root.offset_top = 150
	root.offset_bottom = 150 + SIZE * k
