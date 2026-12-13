class_name SkillMenu
extends GameMenu
## "スキル" (K): three branches side by side. Press a skill to spend a point on it.

var combat: PlayerCombat
var _points: Label
var _cols: HBoxContainer
var _desc: Label
var _focus_id: StringName = &""

func _build() -> void:
	close_action = "skills"
	panel.offset_left = -560
	panel.offset_right = 560
	panel.offset_top = -320
	panel.offset_bottom = 320
	var top := HBoxContainer.new()
	body.add_child(top)
	var h := heading("スキル")
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(h)
	_points = label("", 22, GOLD)
	top.add_child(_points)
	body.add_child(rule())
	_cols = HBoxContainer.new()
	_cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cols.add_theme_constant_override("separation", 18)
	body.add_child(_cols)
	body.add_child(rule())
	_desc = label("", 17, DIM_INK)
	_desc.custom_minimum_size = Vector2(0, 50)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_desc)

func _process(delta: float) -> void:
	super(delta)
	if not visible and combat and Input.is_action_just_pressed("skills") and not UiState.any_open() \
			and combat.player.input_enabled and not combat.stats.is_dead():
		open()

func _refresh() -> void:
	var lv := combat.stats.level
	_points.text = "Lv %d　　残りポイント %d" % [lv, combat.skills.points_available(lv)]
	clear(_cols)
	var refocus: Button = null
	var first: Button = null
	for br in SkillTree.BRANCHES:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 6)
		_cols.add_child(col)
		col.add_child(label(br[1], 22, GOLD))
		for id in SkillTree.NODES:
			var n: Dictionary = SkillTree.NODES[id]
			if n["branch"] != br[0]:
				continue
			var r := combat.skills.rank(id)
			var unlocked := _reqs_met(id)
			var mark := "★ " if n.has("active") else ""
			var right := "%d / %d" % [r, n["max"]] if n["max"] > 1 else ("習得" if r > 0 else "")
			var b := row(mark + n["name"], right, _learn.bind(id), not unlocked)
			if r > 0:
				b.add_theme_color_override("font_color", GOLD)
			b.focus_entered.connect(_describe.bind(id))
			b.mouse_entered.connect(_describe.bind(id))
			col.add_child(b)
			if first == null:
				first = b
			if id == _focus_id:
				refocus = b
	var f := refocus if refocus else first
	if f:
		f.grab_focus.call_deferred()

func _reqs_met(id: StringName) -> bool:
	for req in SkillTree.NODES[id].get("req", []):
		if combat.skills.rank(req[0]) < req[1]:
			return false
	return true

func _describe(id: StringName) -> void:
	_focus_id = id
	var n: Dictionary = SkillTree.NODES[id]
	var t: String = n["desc"]
	var reqs: Array = n.get("req", [])
	if not reqs.is_empty() and not _reqs_met(id):
		var parts: Array[String] = []
		for req in reqs:
			parts.append("%s %d" % [SkillTree.NODES[req[0]]["name"], req[1]])
		t += "\n必要：" + "、".join(parts)
	_desc.text = t

func _learn(id: StringName) -> void:
	_focus_id = id
	if combat.skills.learn(id, combat.stats.level):
		combat.reward.emit("%s を覚えた" % SkillTree.NODES[id]["name"])
	_refresh()
	_describe(id)
