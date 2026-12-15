class_name PenMenu
extends GameMenu
## 飼育小屋 (4-3): the trough, the gifts waiting, and each creature with its bond, hunger and
## the time to its next gift. 観察する gives biology experience; 逃がす lets one go (asks twice).
## 生態の観察 (biology Lv9) adds what the species is like; 見分ける目 (Lv10) marks rare ones.

var combat: PlayerCombat
var state: BaseState
var pen := 0
var _feed: Label
var _stock: Label
var _list: VBoxContainer
var _note: Label
var _confirm_id := -1

func _build() -> void:
	var top := HBoxContainer.new()
	top.add_child(heading("飼育小屋"))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	var feed_box := HBoxContainer.new()
	feed_box.add_theme_constant_override("separation", 6)
	feed_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_feed = label("", 17)
	feed_box.add_child(_feed)
	feed_box.add_child(StorageMenu.chip("1個足す", false, _add_feed.bind(1)))
	feed_box.add_child(StorageMenu.chip("10個足す", false, _add_feed.bind(10)))
	top.add_child(feed_box)
	body.add_child(top)
	var gifts := HBoxContainer.new()
	gifts.add_theme_constant_override("separation", 8)
	_stock = label("", 17, GOLD)
	_stock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gifts.add_child(_stock)
	gifts.add_child(StorageMenu.chip("受け取る", false, _collect))
	body.add_child(gifts)
	body.add_child(rule())
	var sl := scroll_list()
	body.add_child(sl[0])
	_list = sl[1]
	_list.add_theme_constant_override("separation", 10)
	body.add_child(rule())
	_note = label("", 15, DIM_INK)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_note)

func open_pen(i: int) -> void:
	pen = i
	_confirm_id = -1
	_note.text = "囲いの中の生き物に近づくと［E］でなでられる。えさは %d 秒（1日）に1個食べる。" % int(BaseData.MEAL_EVERY)
	open()

func _refresh() -> void:
	if pen < 0 or pen >= state.pens.size():
		close()
		return
	var p: Dictionary = state.pens[pen]
	_feed.text = "えさ箱　苔のかたまり %d / %d" % [p["feed"], BaseData.FEED_MAX]
	var parts := []
	for item in p["stock"]:
		parts.append("%s %d" % [ItemDB.get_item(item).name, p["stock"][item]])
	_stock.text = "貯まった恵み %d / %d" % [BaseState.stock_total(p), BaseData.STOCK_MAX] + ("（%s）" % "・".join(parts) if not parts.is_empty() else "")
	clear(_list)
	var st := combat.studies
	var first: Button = null
	for c in p["creatures"]:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 3)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		var stage := BaseData.stage(c["bond"])
		var filled := clampi(int(c["bond"] / 20.0), 0, 5)
		var name_text := "%s　強さ%d%s" % [BaseData.creature_name(c), c["tier"], "　★めずらしい" if c["rare"] and (st.unlocked(&"rare_eye") or BaseData.is_nushi(c)) else ""]
		var nl := label(name_text, 18, GOLD if c["rare"] and st.unlocked(&"rare_eye") else INK)
		nl.custom_minimum_size = Vector2(230, 0)
		line.add_child(nl)
		line.add_child(label("%s %s %d" % [BaseData.STAGE_NAMES[stage], "■".repeat(filled) + "□".repeat(5 - filled), int(c["bond"])], 17, [Color(0.85, 0.7, 0.6), INK, Color(1.0, 0.7, 0.8)][stage]))
		line.add_child(label("満腹" if c["fed"] else "空腹", 17, INK if c["fed"] else Color(1.0, 0.55, 0.45)))
		var wait := state.next_gift_in(pen, c)
		var gl := label("次の恵みまで %s" % BaseData.mmss(wait) if wait != INF else ("なれたら恵みをくれる" if stage == 0 else ("えさを待っている" if not c["fed"] else "恵みがいっぱい")), 16, DIM_INK)
		gl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(gl)
		var ob := StorageMenu.chip("観察する", false, _observe.bind(c["id"]))
		line.add_child(ob)
		line.add_child(StorageMenu.chip("本当に逃がす？" if _confirm_id == c["id"] else "逃がす", _confirm_id == c["id"], _release.bind(c["id"])))
		if first == null:
			first = ob
		box.add_child(line)
		if st.unlocked(&"ecosystem"):
			var b: Dictionary = MonsterDB.BASE[c["sp"]]
			var eco := label("体力 %d・攻撃 %d・好物 %s・落とし物 %d%%　%s" % [b["hp"], b["attack"],
				ItemDB.get_item(b["drop"]).name, roundi(b["drop_chance"] * 100.0), BaseData.NOTES.get(c["sp"], "")], 14, DIM_INK)
			eco.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			box.add_child(eco)
		_list.add_child(box)
	if st.unlocked(&"ecosystem") and not p["creatures"].is_empty():
		_list.add_child(label("（性質の変化は、今は見られない）", 14, DIM_INK))
	if p["creatures"].is_empty():
		_list.add_child(label("まだ誰もいない。弱らせた魔物に好物（その魔物の落とし物）を2つ見せて、なだめよう。", 17, DIM_INK))
	if not state.strays.is_empty():
		_list.add_child(label("行き場のない生き物が %d 頭いる（小屋に空きができると入る）" % state.strays.size(), 15, Color(1.0, 0.7, 0.5)))
	if first:
		first.grab_focus()

func _add_feed(n: int) -> void:
	var put := state.add_feed(pen, combat.inv, n)
	_note.text = "えさを %d 個入れた" % put if put > 0 else ("えさ箱はいっぱい" if state.pens[pen]["feed"] >= BaseData.FEED_MAX else "苔のかたまりを持っていない")
	_refresh()

func _collect() -> void:
	var got := state.collect(pen, combat.inv)
	var parts := []
	for item in got:
		parts.append("%s %d" % [ItemDB.get_item(item).name, got[item]])
	_note.text = "受け取った：%s" % "・".join(parts) if not parts.is_empty() else "まだ何も貯まっていない"
	_refresh()

func _observe(id: int) -> void:
	var g := state.observe(id)
	var c := state.find(id)
	_note.text = ("%sをじっくり観察した（生物学 +%s）" % [BaseData.species_name(c["sp"]), str(g)]) if g > 0.0 else "今日はもう観察した（または、この種はもう十分に観察した）"
	_refresh()

func _release(id: int) -> void:
	if _confirm_id != id:
		_confirm_id = id
		_note.text = "もう一度押すと、野に返す"
		_refresh()
		return
	var c := state.find(id)
	state.release(id)
	_confirm_id = -1
	_note.text = "%sを野に返した" % BaseData.species_name(c["sp"])
	_refresh()
