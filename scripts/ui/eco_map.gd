class_name EcoMap
extends VBoxContainer
## 生態の地図 (4-4), inside the world guide's 生き物 tab: the 8×8 regions coloured by how many of
## the chosen species live there (dark = few, green = usual, yellow-green = many), with marks for
## big ▲ / small ▼ / used to people ♥ (and the 主 ★ with 生態の観察). Regions never entered are fog.
## Opens with 飼育の心得 (biology Lv5); numbers and causes come with 生態の観察 (Lv9).

const CELL := 34
const INK := Color(0.9, 0.92, 0.88)
const DIM := Color(0.6, 0.64, 0.62)
const GOLD := Color(1.0, 0.82, 0.3)

var eco: EcoService
var studies: Studies
var player_pos := Vector3.ZERO
var base_pos := Vector3.INF
var _sp := 0
var _sel := -1
var _grid: GridContainer
var _info: Label
var _detail: Label
var _season: Label
var _buttons: Array[Button] = []

func setup(p_eco: EcoService, p_studies: Studies, p_player: Vector3, p_base: Vector3) -> void:
	eco = p_eco
	studies = p_studies
	player_pos = p_player
	base_pos = p_base
	_sel = EcoData.region(p_player.x, p_player.z)

func _ready() -> void:
	add_theme_constant_override("separation", 6)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	add_child(head)
	head.add_child(_label("生態の地図", 22, Color(1, 0.95, 0.85)))
	if not studies.unlocked(&"pen_hut"):
		add_child(_label("生物学 Lv5『飼育の心得』で見られる", 16, DIM))
		return
	_season = _label("", 16, GOLD)
	_season.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_season.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(_season)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	add_child(bar)
	var group := ButtonGroup.new()
	for i in EcoData.SPECIES.size():
		var b := Button.new()
		b.text = "　%s　" % MonsterDB.BASE[EcoData.SPECIES[i]]["name"]
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == _sp
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(func():
			_sp = i
			_refresh())
		bar.add_child(b)
	bar.add_child(_label("　▲大きい　▼小さい　♥人慣れ" + ("　★主" if studies.unlocked(&"ecosystem") else ""), 14, DIM))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	add_child(row)
	_grid = GridContainer.new()
	_grid.columns = EcoData.GRID
	_grid.add_theme_constant_override("h_separation", 2)
	_grid.add_theme_constant_override("v_separation", 2)
	row.add_child(_grid)
	for r in 64:
		var c := Button.new()
		c.custom_minimum_size = Vector2(CELL, CELL)
		c.focus_mode = Control.FOCUS_NONE
		c.add_theme_font_size_override("font_size", 13)
		c.pressed.connect(func():
			_sel = r
			_refresh())
		_grid.add_child(c)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 8)
	row.add_child(side)
	_info = _label("", 17, INK)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(_info)
	_detail = _label("", 15, Color(0.75, 0.9, 0.8))
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(_detail)
	side.add_child(_label("升目を選ぶと、その土地のようすが出る。枠はあなたのいる所。", 13, DIM))
	_refresh()

static func _label(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

## Colour of a region by its number: few = dark grey, usual = green, many = bright yellow-green.
static func cell_color(p: float) -> Color:
	if p <= 1.0:
		return Color(0.2, 0.21, 0.2).lerp(Color(0.24, 0.52, 0.26), clampf((p - 0.1) / 0.9, 0.0, 1.0))
	return Color(0.24, 0.52, 0.26).lerp(Color(0.66, 0.86, 0.3), clampf((p - 1.0) / 0.5, 0.0, 1.0))

## The marks of a region for a species (the 主 only when `deep`).
static func marks(st: EcoState, r: int, s: int, deep: bool) -> String:
	var t := ""
	var vv := st.vv(r, s, EcoData.region_tier(r))
	if vv >= EcoData.FORM_AT:
		t += "▲"
	elif vv <= -EcoData.FORM_AT:
		t += "▼"
	if st.m_of(r, s) >= EcoData.FORM_AT:
		t += "♥"
	if deep and st.nushi_ready(r, s):
		t += "★"
	return t

func _refresh() -> void:
	var st := eco.state
	var deep := studies.unlocked(&"ecosystem")
	var ph := st.season()
	var sp_in: StringName = EcoData.SEASON_SPECIES[ph]
	_season.text = "いまは『%s』（あと %.1f日）%s" % [EcoData.SEASONS[ph], st.season_left() / EcoData.DAY,
		("。%sが多い季節" % MonsterDB.BASE[sp_in]["name"]) if sp_in != &"" else "。生き物がひっそりする季節"]
	var here := EcoData.region(player_pos.x, player_pos.z)
	var home := EcoData.region(base_pos.x, base_pos.z) if base_pos != Vector3.INF else -1
	for r in 64:
		var c: Button = _grid.get_child(r)
		var seen := st.visited.has(r)
		var sb := StyleBoxFlat.new()
		sb.bg_color = cell_color(st.p_of(r, _sp)) if seen else Color(0.04, 0.05, 0.06)
		sb.set_corner_radius_all(3)
		var border := Color(1, 1, 1, 0.95) if r == here else (GOLD if r == _sel else Color(0, 0, 0, 0))
		sb.border_color = border
		sb.set_border_width_all(2 if border.a > 0.0 else 0)
		for k in ["normal", "hover", "pressed", "focus"]:
			c.add_theme_stylebox_override(k, sb)
		var tag := "里" if r == EcoData.region(Village.CENTER.x, Village.CENTER.z) else ("拠" if r == home else "")
		c.text = (marks(st, r, _sp, deep) + tag) if seen else (tag if tag != "" else "？") # a place name replaces the fog mark
		c.add_theme_color_override("font_color", GOLD if deep and seen and st.nushi_ready(r, _sp) else (INK if seen else DIM))
		c.add_theme_color_override("font_hover_color", c.get_theme_color("font_color"))
		c.add_theme_color_override("font_pressed_color", c.get_theme_color("font_color"))
	if _sel >= 0:
		_info.text = "%s\n%s" % [EcoData.region_words(_sel), EcoService.describe(st, _sel, _sp)]
		_detail.text = EcoService.detail(st, _sel, _sp) if deep else "（生物学 Lv9『生態の観察』で、数と原因が分かる）"
