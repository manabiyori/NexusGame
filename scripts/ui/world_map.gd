extends CanvasLayer
## Full map (M): explored areas, found discoveries and landmarks, player marker, exploration %.

const MAP_PX := 600.0
const CAT_COLORS := {&"plant": Color(0.55, 0.95, 0.6), &"terrain": Color(0.6, 0.8, 1.0), &"ruin": Color(1.0, 0.8, 0.5)}

var exploration: Exploration
var player: Player
var discoveries: DiscoveryWorld
## Returns [[world pos, name, colour], ...] for the village and the base. Set by the world.
var places: Callable
## 観測塔: positions of undiscovered things within a standing tower's range (shown as 「？」).
var tower_marks: Callable
## 方位石: where the stone points (Vector3.INF when idle). Set by FieldTools.
var beacon := Vector3.INF
var _map: ColorRect
var _marks: Control
var _arrow: Polygon2D
var _ratio: Label

func setup(p_exploration: Exploration, p_player: Player, p_discoveries: DiscoveryWorld) -> void:
	exploration = p_exploration
	player = p_player
	discoveries = p_discoveries

func _ready() -> void:
	layer = 20
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	holder.offset_left = -MAP_PX * 0.5
	holder.offset_top = -MAP_PX * 0.5 + 10
	if Mobile.active(): # スマホの低い画面に入るよう少し小さく
		holder.scale = Vector2(0.84, 0.84)
		holder.offset_left = -MAP_PX * 0.42
		holder.offset_top = -MAP_PX * 0.42 + 22
	add_child(holder)
	_map = ColorRect.new()
	_map.size = Vector2(MAP_PX, MAP_PX)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/map_view.gdshader")
	_map.material = mat
	holder.add_child(_map)
	_marks = Control.new()
	holder.add_child(_marks)
	_arrow = preload("res://scripts/ui/minimap.gd")._make_arrow(11.0)
	holder.add_child(_arrow)
	var title := Label.new()
	title.text = "原初の森林"
	title.add_theme_font_size_override("font_size", 28)
	title.position = Vector2(0, -48)
	holder.add_child(title)
	_ratio = Label.new()
	_ratio.add_theme_font_size_override("font_size", 18)
	_ratio.position = Vector2(MAP_PX - 220, -40)
	_ratio.size = Vector2(220, 30)
	_ratio.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	holder.add_child(_ratio)
	var hint := Label.new()
	hint.text = "［M］ 閉じる"
	hint.add_theme_font_size_override("font_size", 16)
	hint.position = Vector2(0, MAP_PX + 10)
	holder.add_child(hint)


## 4-5: asked first when [M] is pressed; true = handled elsewhere (the realm sketch map).
var alt_toggle: Callable

func toggle() -> void:
	visible = not visible
	if player:
		player.input_enabled = not visible
	UiState.set_overlay(self, visible)
	if visible:
		_refresh()

func _refresh() -> void:
	var mat := _map.material as ShaderMaterial
	mat.set_shader_parameter("base_tex", exploration.base_tex)
	mat.set_shader_parameter("fog_tex", exploration.fog_tex)
	for c in _marks.get_children():
		c.queue_free()
	var unknown_marks: bool = player != null and player.combat != null and player.combat.studies.show_unknown_marks()
	var names := [] # [[Label, wanted top-left]]; places first, so they keep their spot
	var landmark_names := []
	var icons := [] # place icons; names keep off them
	var seen := {} # 「？」 already put (the tower's and Lv7's are not doubled)
	if tower_marks.is_valid():
		for at in tower_marks.call():
			_question(at)
			seen[Vector2i(roundi(at.x), roundi(at.z))] = true
	for d in discoveries.discoverables():
		if not Discovery.is_discovered(d.def.id):
			if unknown_marks and exploration.grid.is_revealed(d.world_pos) and not seen.has(Vector2i(roundi(d.world_pos.x), roundi(d.world_pos.z))): # 地図の「？」 (探索 Lv7)
				_question(d.world_pos)
			continue
		var at := Exploration.to_uv(d.world_pos) * MAP_PX
		var landmark: bool = d.radius > Discoverable.RADIUS
		var dot := ColorRect.new()
		var s := 12.0 if landmark else 7.0
		dot.size = Vector2(s, s)
		dot.position = at - dot.size * 0.5
		dot.color = CAT_COLORS.get(d.def.category, Color.WHITE)
		dot.rotation = PI / 4 if landmark else 0.0
		dot.pivot_offset = dot.size * 0.5
		_marks.add_child(dot)
		if landmark:
			var l := Label.new()
			l.text = d.def.display_name
			l.add_theme_font_size_override("font_size", 14)
			l.add_theme_color_override("font_outline_color", Color.BLACK)
			l.add_theme_constant_override("outline_size", 4)
			landmark_names.append([l, at + Vector2(10, -10)])
	if places.is_valid():
		for pl in places.call():
			var at2 := Exploration.to_uv(pl[0]) * MAP_PX
			var house := Polygon2D.new()
			house.polygon = PackedVector2Array([Vector2(-8, 2), Vector2(0, -8), Vector2(8, 2), Vector2(6, 2), Vector2(6, 8), Vector2(-6, 8), Vector2(-6, 2)])
			house.color = pl[2]
			house.position = at2
			var same_spot := icons.any(func(r: Rect2): return r.get_center().distance_to(at2) < 9.0)
			icons.append(Rect2(at2 - Vector2(8, 8), Vector2(16, 16)))
			_marks.add_child(house)
			var l2 := Label.new()
			l2.text = pl[1]
			l2.add_theme_font_size_override("font_size", 15)
			l2.add_theme_color_override("font_color", pl[2])
			l2.add_theme_color_override("font_outline_color", Color.BLACK)
			l2.add_theme_constant_override("outline_size", 4)
			if same_spot: # e.g. the 転送石 inside the 拠点: the first name is enough
				l2.free()
				continue
			names.append([l2, at2 + Vector2(11, -11)])
	_place_names(names + landmark_names, icons)
	if beacon != Vector3.INF:
		var ring := Line2D.new()
		ring.width = 3.0
		ring.default_color = Color(1.0, 0.8, 0.25, 0.9)
		for i in 33:
			var a := TAU * i / 32.0
			ring.add_point(Vector2(cos(a), sin(a)) * 14.0)
		ring.position = Exploration.to_uv(beacon) * MAP_PX
		_marks.add_child(ring)
	_ratio.text = "探索率 %d%%　図鑑 %d / %d" % [roundi(exploration.grid.revealed_ratio() * 100.0), Discovery.count(), Discovery.total()]

## Names near each other are moved apart (or left out) so they never overlap.
func _place_names(names: Array, icons: Array) -> void:
	var items := []
	for n in names:
		var l: Label = n[0]
		var f := l.get_theme_font("font")
		var fs := l.get_theme_font_size("font_size")
		items.append([n[1], Vector2(f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 6.0, fs * 1.3)])
	var spots := MapLabels.place(items, icons)
	for i in names.size():
		var l: Label = names[i][0]
		if spots[i] == null:
			l.free()
			continue
		l.position = spots[i]
		_marks.add_child(l)

func _question(at: Vector3) -> void:
	var q := Label.new()
	q.text = "？"
	q.add_theme_font_size_override("font_size", 14)
	q.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55))
	q.add_theme_color_override("font_outline_color", Color.BLACK)
	q.add_theme_constant_override("outline_size", 4)
	q.position = Exploration.to_uv(at) * MAP_PX - Vector2(7, 10)
	_marks.add_child(q)

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("toggle_map"):
		if visible or not (alt_toggle.is_valid() and alt_toggle.call()):
			toggle()
	if visible and player:
		_arrow.position = Exploration.to_uv(player.global_position) * MAP_PX
		_arrow.rotation = -player.model.rotation.y
