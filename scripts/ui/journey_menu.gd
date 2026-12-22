class_name JourneyMenu
extends GameMenu
## "旅の目的" (J): what to do next, the story so far, and the four powers.

var combat: PlayerCombat
var story: Story
var dungeons: DungeonRun
var realms: RealmRun ## 4-5: 「ほかの地」 and the three marks
var _realms: VBoxContainer
var _objective: Label
var _tale: Label
var _powers: VBoxContainer
var _research: Label

func _build() -> void:
	close_action = "journey"
	panel.offset_left = -500
	panel.offset_right = 500
	panel.offset_top = -350
	panel.offset_bottom = 350
	body.add_child(heading("旅の目的"))
	body.add_child(rule())
	_objective = label("", 24, GOLD)
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_objective)
	_tale = label("", 17, DIM_INK)
	_tale.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tale.custom_minimum_size = Vector2(0, 70)
	body.add_child(_tale)
	body.add_child(rule())
	body.add_child(label("授かった力", 20, GOLD))
	_powers = VBoxContainer.new()
	_powers.add_theme_constant_override("separation", 8)
	body.add_child(_powers)
	body.add_child(rule())
	_realms = VBoxContainer.new()
	_realms.add_theme_constant_override("separation", 2)
	body.add_child(_realms)
	body.add_child(rule())
	body.add_child(label("いまの研究", 20, GOLD))
	_research = label("", 17, INK)
	_research.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_research)

func _process(delta: float) -> void:
	super(delta)
	if not visible and combat and Input.is_action_just_pressed("journey") and not UiState.any_open() \
			and combat.player.input_enabled and not combat.stats.is_dead():
		open()

func _refresh() -> void:
	_research.text = research_lines()
	var n := combat.powers.count()
	_objective.text = "▶ " + story.objective(n, realms.left_count() if realms else 0)
	var next := Story.next_site(combat.powers.owned)
	if not story.talked_elder:
		_tale.text = "里の真ん中の風見の柱が、近ごろ弱々しくしか回らない。広場にいる長老なら、わけを知っているかもしれない。"
	elif next != &"":
		var s := dungeons.site(next)
		_tale.text = "島の四つの地の大ダンジョン、その奥に棲む主たちが風の力を抱えこんでいる。主を倒して力を取り戻し、風見の柱に風を返そう。\n次の目当て：%s（%s）" % [s.get("name", "?"), "地図に印あり" if dungeons.state(next)["found"] else "まだ見つけていない"]
	elif not story.finale_seen:
		_tale.text = "四つの力がそろった。風見の里に戻り、長老に知らせよう。"
	else:
		_tale.text = "風見の柱に風が戻った。島にはまだ見ぬ場所がたくさんある。"
	clear(_powers)
	for o in Story.ORDER:
		var pw: StringName = o[1]
		var site := dungeons.site(o[0])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		_powers.add_child(row)
		var owned := combat.powers.has(pw)
		var name_l := label(("◆ " if owned else "◇ ") + (Powers.NAMES[pw] if owned else "？？？"), 20, GOLD if owned else DIM_INK)
		name_l.custom_minimum_size = Vector2(150, 0)
		row.add_child(name_l)
		var desc := label(Powers.DESCS[pw] if owned else "%sの主が持つ力" % site.get("name", "?"), 16, INK if owned else DIM_INK)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(desc)
	_sky_power_row()
	_realm_rows()

## 4-5: the fifth power, 雲踏み, once 浮遊大陸 has been entered (its dungeon lies under 天原).
func _sky_power_row() -> void:
	var pw := &"cloud_step"
	var owned := combat.powers.has(pw)
	if not owned and (realms == null or not realms.state(&"sky").get("entered", false)):
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_powers.add_child(row)
	var name_l := label(("◆ " if owned else "◇ ") + (Powers.NAMES[pw] if owned else "？？？"), 20, GOLD if owned else DIM_INK)
	name_l.custom_minimum_size = Vector2(150, 0)
	row.add_child(name_l)
	var desc := label(Powers.DESCS[pw] if owned else "%sの主が持つ力（浮遊大陸・天原の古の空都）" % DungeonSites.SKY_NAME, 16, INK if owned else DIM_INK)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(desc)

## 「◆ 浮遊大陸　主を倒した」 per realm (no name until its entrance is found) and 「三つの印 ●○○」.
func _realm_rows() -> void:
	clear(_realms)
	if realms == null:
		return
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 24)
	_realms.add_child(head)
	head.add_child(label("ほかの地", 20, GOLD))
	var dots := ""
	for k in RealmData.KINDS:
		dots += "●" if realms.progress.has_mark(k) else "○"
	head.add_child(label("三つの印　" + dots, 17, GOLD if realms.progress.marks.size() > 0 else DIM_INK))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_realms.add_child(row)
	for k in RealmData.KINDS:
		var st := realms.state(k)
		var known: bool = st.get("found", false)
		var done := int(st.get("boss_kills", 0)) > 0
		var what := "主を倒した" if done else ("入口に入った" if st.get("entered", false) else ("入口を見つけた" if known else ""))
		if not k in RealmData.ENABLED:
			what = "まだ道が見えない"
		elif known and not st.get("entered", false):
			var why: String = RealmRules.can_enter(k, combat.powers, combat.studies)["reason"]
			if why != "":
				what = why
		var nm: String = RealmData.NAMES[k]
		if k == &"city" and realms.progress.named != "":
			nm += "（%s）" % NameMenu.city_name(realms.progress.named)
		var t := label(("◆ " if done else "◇ ") + (nm if known else "？？？") + ("　" + what if what != "" else ""), 17,
				GOLD if done else (INK if known else DIM_INK))
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(t)

## "◆ 欠けた石板　あと 3:20" for the player's research (at most 2), the explorers' in small
## words, and the route that is closest to opening (without naming what is missing).
static func research_lines() -> String:
	var lines: Array[String] = []
	var npcs: Array[String] = []
	for r in History.studies_running():
		var left: float = r["ready_t"] - History.now()
		if HistoryText.is_me(r["actor"]):
			lines.append("◆ %s　あと %s" % [HistoryData.name_of(r["subject"]), HistoryData.mmss(left)])
		else:
			npcs.append("%s：%s（あと %s）" % [HistoryText.who(r["actor"]), HistoryData.name_of(r["subject"]), HistoryData.about_min(left)])
	if lines.is_empty():
		lines.append("◇ 研究はしていない（里の記録所、または現地で）")
	if not npcs.is_empty():
		lines.append("　" + "　".join(npcs))
	var best := {}
	var best_n := 99
	for r in HistoryData.ROUTES:
		if History.route_info(r["id"])["open"]:
			continue
		var n := History.routes_missing_keys(r["id"]).size()
		if n < best_n:
			best_n = n
			best = r
	if not best.is_empty():
		lines.append("次に開きそうな道：%s — %s" % [best["name"], "まもなく開く" if best_n == 0 else "あと %d つの知識で開く" % best_n])
	return "\n".join(lines)
