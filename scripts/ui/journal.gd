extends CanvasLayer
## 世界図鑑 (Tab): entries by category (undiscovered ones show as ？？？), the creatures, and the
## world chronicle (世界年代記: who did what, and when).

const TABS := [[&"plant", "植物"], [&"terrain", "地形"], [&"ruin", "遺跡"], [&"creature", "生き物"], [&"realm", "三つの地"], [&"chronicle", "年代記"]]
const DONE := Color(0.93, 0.82, 0.52)
const NOT_YET := Color(0.45, 0.48, 0.48)

var player: Player
var eco: EcoService ## 4-4: the 生態の地図 and the forms seen (set by the world)
var realms: RealmRun ## 4-5: the 三つの地 tab (set by the world)
var _tabs: TabContainer
var _summary: Label
var _filter := 0 ## 0 all / 1 the player / 2 the explorers
var _detail: Label
var _chron_list: VBoxContainer

func _ready() -> void:
	layer = 21
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 160
	box.offset_right = -160
	box.offset_top = 40
	box.offset_bottom = -40
	add_child(box)
	var head := HBoxContainer.new()
	var title := Label.new()
	title.text = "世界図鑑"
	title.add_theme_font_size_override("font_size", 30)
	head.add_child(title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	_summary = Label.new()
	_summary.add_theme_font_size_override("font_size", 18)
	head.add_child(_summary)
	box.add_child(head)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_tabs)
	var hint := Label.new()
	hint.text = "［Tab］ 閉じる　　［Q / E］ 分類を切り替え"
	hint.add_theme_font_size_override("font_size", 15)
	box.add_child(hint)

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("toggle_journal"):
		toggle()
	elif visible and Input.is_action_just_pressed("interact"):
		_tabs.current_tab = posmod(_tabs.current_tab + 1, TABS.size())

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_Q:
		_tabs.current_tab = posmod(_tabs.current_tab - 1, TABS.size())

func toggle() -> void:
	visible = not visible
	if player:
		player.input_enabled = not visible
	UiState.set_overlay(self, visible)
	if visible:
		_rebuild()

## Opens straight on the creatures (and the 生態の地図).
func open_creatures() -> void:
	if not visible:
		toggle()
	_tabs.current_tab = TABS.map(func(t): return t[0]).find(&"creature")

## Opens straight on the far realms' tab (4-5).
func open_realms() -> void:
	if not visible:
		toggle()
	_tabs.current_tab = TABS.map(func(t): return t[0]).find(&"realm")

## Opens straight on the chronicle (the lab's notice board, the record office).
func open_chronicle() -> void:
	if not visible:
		toggle()
	_tabs.current_tab = TABS.size() - 1

func _rebuild() -> void:
	var keep := _tabs.current_tab
	for c in _tabs.get_children():
		_tabs.remove_child(c)
		c.queue_free()
	for t in TABS:
		if t[0] == &"creature":
			_creature_tab(t[1])
			continue
		if t[0] == &"chronicle":
			_chronicle_tab(t[1])
			continue
		if t[0] == &"realm":
			_realm_tab(t[1])
			continue
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 10)
		scroll.add_child(list)
		var found := 0
		var total := 0
		for d in Discovery.all_defs():
			if d.category != t[0]:
				continue
			total += 1
			var known := Discovery.is_discovered(d.id)
			if known:
				found += 1
			list.add_child(_entry(d, known))
		_tabs.add_child(scroll)
		_tabs.set_tab_title(_tabs.get_tab_count() - 1, "%s（%d/%d）" % [t[1], found, total])
	_tabs.current_tab = clampi(keep, 0, TABS.size() - 1)
	var solved := 0
	for id in HistoryData.subject_ids():
		if History.is_listed(id):
			solved += 1
	var routes := 0
	for id in HistoryData.route_ids():
		if History.route_info(id)["open"]:
			routes += 1
	_summary.text = "発見 %d/%d　解明 %d/%d　ルート %d/%d" % [Discovery.count(), Discovery.total(), solved, HistoryData.SUBJECTS.size(), routes, HistoryData.ROUTES.size()]

static func _panel(known: bool) -> Array:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.11, 0.12, 0.9) if known else Color(0.05, 0.06, 0.07, 0.8)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	panel.add_child(v)
	return [panel, v]

static func _text(text: String, size: int, color: Color, wrap := true) -> Label:
	var l := Label.new()
	l.text = text
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _entry(d: DiscoveryDef, known: bool) -> Control:
	var pv := _panel(known)
	var v: VBoxContainer = pv[1]
	v.add_child(_text(d.display_name if known else "？？？", 22, Color(1, 0.95, 0.85) if known else Color(0.5, 0.55, 0.55), false))
	v.add_child(_text(d.description if known else "まだ見つけていない。", 16, Color(0.85, 0.88, 0.86) if known else Color(0.45, 0.48, 0.48)))
	if known and not HistoryData.subject(d.id).is_empty():
		_history_lines(v, d.id)
	return pv[0]

## The five stages, what was learned, and the routes this subject helps open.
func _history_lines(v: VBoxContainer, id: StringName) -> void:
	var info := History.subject_info(id)
	var listed: bool = info["stage"] >= 3
	var road := false
	var facility := false
	for r in HistoryData.routes_with(id):
		var ri := History.route_info(r["id"])
		road = road or ri["open"]
		facility = facility or ri["facility"] != ""
	var stages := [["発見", info["stage"] >= 1], ["解明", listed], ["登録", listed], ["道", road], ["施設", facility]]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	for s in stages:
		row.add_child(_text("%s %s" % [s[0], "●" if s[1] else "○"], 15, DONE if s[1] else NOT_YET, false))
	if info["studying"] != null:
		var who: Dictionary = info["studying"]["actor"]
		var left: float = info["studying"]["ready_t"] - History.now()
		row.add_child(_text("（%s研究中 あと %s）" % ["" if HistoryText.is_me(who) else HistoryText.who(who) + "が", HistoryData.mmss(left) if HistoryText.is_me(who) else HistoryData.about_min(left)], 15, DONE, false))
	v.add_child(row)
	if listed:
		v.add_child(_text(HistoryData.subject(id)["learned"], 16, Color(0.95, 0.9, 0.7)))
		var who := str(info["solver_name"])
		if str(info["solver"]).begins_with("p-"):
			who = HistoryText.who({"id": info["solver"], "name": info["solver_name"], "kind": "player"}) if HistoryText.shared else "あなた"
		v.add_child(_text("解明：%s（%s）" % [who, HistoryText.day_label(info["listed_t"])], 14, NOT_YET.lightened(0.2), false))
	for r in HistoryData.routes_with(id):
		v.add_child(_text(_route_line(r), 15, Color(0.75, 0.9, 0.95)))

static func _route_line(r: Dictionary) -> String:
	var ri := History.route_info(r["id"])
	if ri["facility"] != "":
		return "道：%s — 開いた（%sができた）" % [r["name"], r["facility_name"]]
	if ri["open"]:
		return "道：%s — 開いた" % r["name"]
	var miss := History.routes_missing_keys(r["id"])
	var names: Array[String] = []
	for k in miss:
		names.append(HistoryData.name_of(k) if History.stage_of(k) >= 1 else "？？？")
	if miss.is_empty():
		return "道：%s — まもなく開く" % r["name"]
	return "道：%s — あと %d つの記録で開く（%s）" % [r["name"], miss.size(), "・".join(names)]

func _creature_tab(title: String) -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	if eco and player:
		var mp := _panel(true)
		var map := EcoMap.new()
		var w := get_tree().get_first_node_in_group("world")
		map.setup(eco, player.combat.studies, player.global_position, w.build.base_pos() if w and w.get("build") else Vector3.INF)
		mp[1].add_child(map)
		list.add_child(mp[0])
	var met := 0
	for sp in StudyData.SPECIES:
		var stars: int = player.combat.studies.species_stars(sp) if player else 0
		var known := stars > 0 or History.stage_of(sp) >= 1
		if known:
			met += 1
		var pv := _panel(known)
		var v: VBoxContainer = pv[1]
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 16)
		head.add_child(_text(MonsterDB.BASE[sp]["name"] if known else "？？？", 22, Color(1, 0.95, 0.85) if known else Color(0.5, 0.55, 0.55), false))
		head.add_child(_text("★".repeat(stars) + "☆".repeat(3 - stars), 18, DONE, false))
		if not HistoryData.subject(sp).is_empty() and known:
			head.add_child(_text("解明済み" if History.is_listed(sp) else "まだ解明していない", 16, DONE if History.is_listed(sp) else NOT_YET, false))
		v.add_child(head)
		if not known:
			v.add_child(_text("まだ出会っていない。", 16, NOT_YET))
		elif not HistoryData.subject(sp).is_empty():
			_history_lines(v, sp)
		elif player:
			v.add_child(_text("倒した数 %d" % int(player.combat.studies.kills.get(sp, 0)), 16, Color(0.85, 0.88, 0.86)))
		if known and eco and sp in EcoData.SPECIES:
			_forms_lines(v, sp)
		list.add_child(pv[0])
	_tabs.add_child(scroll)
	_tabs.set_tab_title(_tabs.get_tab_count() - 1, "%s（%d/%d）" % [title, met, StudyData.SPECIES.size()])

## 4-4: the forms of a species seen so far (● seen / ○ not yet), with why each one comes about.
func _forms_lines(v: VBoxContainer, sp: StringName) -> void:
	var seen: Array = eco.state.forms_of(sp)
	var parts: Array[String] = []
	for f in EcoData.FORMS:
		var got: bool = f == &"base" or f in seen
		parts.append("%s %s" % ["●" if got else "○", (EcoData.FORM_LABELS[f] + ("「%s」" % EcoData.form_name(sp, f) if f != &"base" else "")) if got else EcoData.FORM_LABELS[f]])
	v.add_child(_text("見た姿　" + "　".join(parts), 15, DONE))
	for f in seen:
		if f != &"base":
			v.add_child(_text("%s %s：%s" % [EcoData.FORM_MARKS[f], EcoData.form_name(sp, f), EcoData.FORM_REASONS[f]], 14, Color(0.78, 0.82, 0.8)))

# --- 三つの地 (4-5〜4-7) ---------------------------------------------------------------------

## Per realm: its name (once the entrance is found), the mark, and its finds (？？？ until examined).
func _realm_tab(title: String) -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	var found := 0
	var total := 0
	for k in RealmData.KINDS:
		var st: Dictionary = realms.state(k) if realms else {}
		var known: bool = st.get("found", false)
		var finds := RealmFinds.of_kind(k)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 16)
		head.add_child(_text(RealmData.NAMES[k] if known else "？？？", 24, DONE if known else NOT_YET, false))
		var mark := realms != null and realms.progress.has_mark(k)
		head.add_child(_text(("◆ " + RealmData.MARK_NAMES[k]) if mark else ("入口：" + RealmData.GATE_NAMES[k] if known else "まだ見ぬ地"), 16, DONE if mark else NOT_YET, false))
		list.add_child(head)
		if not k in RealmData.ENABLED:
			list.add_child(_text("（この地の記録は、まだ図鑑にない）", 15, NOT_YET))
			continue
		if k == &"sky" and realms != null and known:
			list.add_child(_text(_sky_dungeon_line(), 16, Color(0.8, 0.9, 1.0)))
		if k == &"city" and realms != null and known:
			list.add_child(_text(_city_line(), 16, RealmData.MAP_COLORS[&"city"]))
		if k == &"deep" and realms != null and known:
			list.add_child(_text(_deep_line(), 16, RealmData.MAP_COLORS[&"deep"]))
		for f in finds:
			total += 1
			var got: bool = f["id"] in st.get("finds", [])
			if got:
				found += 1
			var pv := _panel(got)
			var v: VBoxContainer = pv[1]
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 12)
			row.add_child(_text(f["name"] if got else "？？？", 20, Color(1, 0.95, 0.85) if got else Color(0.5, 0.55, 0.55), false))
			if got:
				row.add_child(_text(RealmFinds.CATEGORY_NAMES[f["category"]], 15, NOT_YET, false))
			v.add_child(row)
			v.add_child(_text(f["desc"] if got else "まだ調べていない。", 16, Color(0.85, 0.88, 0.86) if got else NOT_YET))
			list.add_child(pv[0])
	_tabs.add_child(scroll)
	_tabs.set_tab_title(_tabs.get_tab_count() - 1, "%s（%d/%d）" % [title, found, total])

## 4-5: the great land and its dungeon, in one line under 浮遊大陸.
func _sky_dungeon_line() -> String:
	var isles: Array = realms.state(&"sky").get("isles", [])
	var land := "大地「%s」：%s" % [SkyLand.NAME, "降り立った" if SkyLand.ID in isles else "まだ降り立っていない"] if SkyLand.ID in isles else "大地：？？？"
	var dg: Dictionary = realms.world.dungeons.progress.get(DungeonSites.SKY_ID, {}) if realms.world and realms.world.dungeons else {}
	var dline := "大ダンジョン「%s」：%s" % [DungeonSites.SKY_NAME, "主を倒した" if int(dg.get("boss_kills", 0)) > 0 else "入った"] if dg.get("found", false) else "大ダンジョン：？？？"
	return "%s　　%s" % [land, dline]

## 4-6: the city's name (once chosen) and its dungeon, in one line under 忘却都市.
func _city_line() -> String:
	var nm := NameMenu.city_name(realms.progress.named)
	var name_line := "都の名：%s" % (nm if nm != "" else ("まだ呼ばれていない" if realms.progress.has_mark(&"city") else "？？？"))
	var dg: Dictionary = realms.world.dungeons.progress.get(DungeonSites.CITY_ID, {}) if realms.world and realms.world.dungeons else {}
	var dline := "大ダンジョン「%s」：%s" % [DungeonSites.CITY_NAME, "主を倒した" if int(dg.get("boss_kills", 0)) > 0 else "入った"] if dg.get("found", false) else "大ダンジョン：？？？"
	return "%s　　%s" % [name_line, dline]

## 4-7: the hall reached and the deep's dungeon, in one line under 深海領域.
func _deep_line() -> String:
	var st := realms.state(&"deep")
	var hall := "記憶の間：%s" % ("扉が開いた" if &"door" in st.get("devices", []) else "？？？")
	var dg: Dictionary = realms.world.dungeons.progress.get(DungeonSites.DEEP_ID, {}) if realms.world and realms.world.dungeons else {}
	var dline := "大ダンジョン「%s」：%s" % [DungeonSites.DEEP_NAME, "主を倒した" if int(dg.get("boss_kills", 0)) > 0 else "入った"] if dg.get("found", false) else "大ダンジョン：？？？"
	return "%s　　%s" % [hall, dline]

# --- 世界年代記 ---------------------------------------------------------------------------

func _chronicle_tab(title: String) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	v.add_child(bar)
	var group := ButtonGroup.new()
	for i in 3:
		var b := Button.new()
		b.text = ["　すべて　", "　あなた　", "　みんな　" if HistoryText.shared else "　探検家　"][i]
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == _filter
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(func():
			_filter = i
			_fill_chronicle())
		bar.add_child(b)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(sp)
	var cb := CheckBox.new()
	cb.text = "うわさを表示"
	cb.add_theme_font_size_override("font_size", 16)
	cb.button_pressed = History.rumors_on()
	cb.toggled.connect(func(on: bool):
		History.set_rumors_on(on)
		var w := get_tree().get_first_node_in_group("world")
		if w and w.has_method("save_game"):
			w.save_game()
		_fill_chronicle())
	bar.add_child(cb)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_chron_list = VBoxContainer.new()
	_chron_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chron_list.add_theme_constant_override("separation", 2)
	scroll.add_child(_chron_list)
	v.add_child(scroll)
	var dp := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.11, 0.12, 0.9)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	dp.add_theme_stylebox_override("panel", sb)
	dp.custom_minimum_size = Vector2(0, 92)
	_detail = _text("行を選ぶと、ここにくわしく出る（マウス、または ↑↓）。", 15, NOT_YET)
	dp.add_child(_detail)
	v.add_child(dp)
	_tabs.add_child(v)
	_tabs.set_tab_title(_tabs.get_tab_count() - 1, "%s（%d）" % [title, History.records({"rumors": History.rumors_on()}).size()])
	_fill_chronicle()

func _fill_chronicle() -> void:
	if _chron_list == null:
		return
	for c in _chron_list.get_children():
		_chron_list.remove_child(c)
		c.queue_free()
	var recs := History.records({"rumors": History.rumors_on()})
	recs.reverse()
	var shown := 0
	for rec in recs:
		var k: String = rec["actor"]["kind"]
		var mine := HistoryText.is_me(rec["actor"])
		var others: bool = (k == "player" and not mine) if HistoryText.shared else k == "npc" # 4-8: みんな = other players
		if (_filter == 1 and not mine) or (_filter == 2 and not others):
			continue
		_chron_list.add_child(_chron_row(rec))
		shown += 1
	if shown == 0:
		_chron_list.add_child(_text("まだ記録がない。", 16, NOT_YET))

func _chron_row(rec: Dictionary) -> Control:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 34)
	b.focus_mode = Control.FOCUS_ALL
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(1, 1, 1, 0.03)
	var focus := normal.duplicate() as StyleBoxFlat
	focus.bg_color = Color(DONE, 0.14)
	focus.border_color = DONE
	focus.border_width_left = 3
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", focus)
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_stylebox_override("pressed", focus)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 10
	h.offset_right = -8
	h.add_theme_constant_override("separation", 14)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var day := _text(HistoryText.day_label(rec["t"]), 16, NOT_YET.lightened(0.15), false)
	day.custom_minimum_size = Vector2(64, 0)
	var who := _text(HistoryText.actor_name(rec), 16, HistoryData.color_of(rec["actor"]), false)
	who.custom_minimum_size = Vector2(64, 0)
	var what := _text(HistoryText.body(rec), 16, Color(0.9, 0.92, 0.9), false)
	what.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	what.clip_text = true
	for l in [day, who, what]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size_flags_vertical = Control.SIZE_FILL
		h.add_child(l)
	var show := func(): _show_detail(rec)
	b.focus_entered.connect(show)
	b.pressed.connect(show)
	return b

func _show_detail(rec: Dictionary) -> void:
	var at := Time.get_datetime_string_from_unix_time(int(rec["at"]) + _tz_bias(), true) if int(rec["at"]) > 0 else "—"
	var text := "%s　%s\n記録 %s　（%s）" % [HistoryText.day_label(rec["t"]), HistoryText.line(rec), rec["rid"], at]
	if rec["kind"] == "listed" or rec["kind"] == "study_done":
		var s := HistoryData.subject(StringName(rec["subject"]))
		if not s.is_empty():
			text += "\n" + s["learned"]
	_detail.text = text
	_detail.add_theme_color_override("font_color", Color(0.88, 0.9, 0.88))

static func _tz_bias() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60
