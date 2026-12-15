class_name RealmHud
extends CanvasLayer
## Inside a far realm: the place name at the top right (large for two seconds when it changes)
## and the height above the clouds (浮遊大陸). Hidden on the map.

var _box: VBoxContainer
var _realm: Label
var _place: Label
var _info: Label
var _big_t := 0.0

func _ready() -> void:
	layer = 4
	visible = false
	_box = VBoxContainer.new()
	_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_box.offset_left = -420
	_box.offset_right = -24
	_box.offset_top = 48
	_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_box.add_theme_constant_override("separation", 0)
	add_child(_box)
	_realm = _label(16, Color(0.75, 0.88, 1.0))
	_place = _label(22, Color(1.0, 0.96, 0.86))
	_info = _label(17, Color(0.85, 0.92, 1.0))
	for l in [_realm, _place, _info]:
		_box.add_child(l)

func _label(size: int, c: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 5)
	return l

func show_realm(run: RealmRun) -> void:
	_realm.text = RealmData.NAMES.get(run.kind, "")
	_place.text = ""
	_info.text = ""
	visible = true

func hide_realm() -> void:
	visible = false

## A new part of the realm: its name large for 2 s.
func announce(place: String) -> void:
	_place.text = place
	_big_t = 2.0
	_place.add_theme_font_size_override("font_size", 34)

func set_height(h: float) -> void:
	_info.text = "雲の上 %d m" % maxi(0, roundi(h))

## 忘却都市: the steles read (記憶 n/12) and the seals of breath held (four rings).
func set_city(city: CityRealm) -> void:
	var st := city.state()
	var n: int = st["steles"].size()
	var rings := ""
	for i in 4:
		rings += "●" if i < st["seals"].size() else "○"
	_info.text = "記憶 %d/%d　息の印 %s" % [n, CityLayout.STELES.size(), rings]

func _process(delta: float) -> void:
	if _big_t > 0.0:
		_big_t -= delta
		if _big_t <= 0.0:
			_place.add_theme_font_size_override("font_size", 22)
