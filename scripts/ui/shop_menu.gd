class_name ShopMenu
extends GameMenu
## Talking to a shopkeeper: buy / sell at the smithy, armorer and general store; rest at the inn.

signal rested

var combat: PlayerCombat
var _shop: StringName
var _title: Label
var _greet: Label
var _coins: Label
var _tabs: HBoxContainer
var _list: VBoxContainer
var _desc: Label
var _selling := false
var realms: RealmRun ## 4-5: the 「素材で作る」 tab appears once a realm with recipes here was entered
var _crafting := false

func _build() -> void:
	var top := HBoxContainer.new()
	body.add_child(top)
	_title = heading("")
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	_coins = label("", 20, GOLD)
	top.add_child(_coins)
	_greet = label("", 18, DIM_INK)
	_greet.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_greet)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 10)
	body.add_child(_tabs)
	body.add_child(rule())
	var sl := scroll_list()
	body.add_child(sl[0])
	_list = sl[1]
	body.add_child(rule())
	_desc = label("", 17, INK)
	_desc.custom_minimum_size = Vector2(0, 52)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_desc)
	body.add_child(label("Enter / クリック：決定　　Esc：店を出る", 14, DIM_INK))

func open_shop(shop: StringName, title: String, greeting: String) -> void:
	_shop = shop
	_title.text = title
	_greet.text = greeting
	_selling = false
	_crafting = false
	open()

## Opens on the 「素材で作る」 tab (when the shop has one).
func show_craft() -> void:
	if _craft_ids().is_empty():
		return
	_selling = false
	_crafting = true
	_refresh()

## Recipes this shop shows: only those of a realm already entered.
func _craft_ids() -> Array:
	var st := func(k): return realms.state(k) if realms else {}
	return RealmCraft.for_shop(_shop).filter(func(id): return st.call(RealmCraft.RECIPES[id]["kind"]).get("entered", false))

func _refresh() -> void:
	_coins.text = "%d 晶貨" % combat.inv.coins
	clear(_tabs)
	clear(_list)
	if _shop == &"inn":
		_refresh_inn()
		return
	var buy_tab := row("買う", "", func(): _selling = false; _crafting = false; _refresh())
	var sell_tab := row("売る", "", func(): _selling = true; _crafting = false; _refresh())
	var tabs := [buy_tab, sell_tab]
	var craft_tab: Button = null
	var crafts := _craft_ids()
	if crafts.is_empty():
		_crafting = false
	else:
		craft_tab = row("素材で作る", "", func(): _selling = false; _crafting = true; _refresh())
		tabs.append(craft_tab)
	for t in tabs:
		t.custom_minimum_size = Vector2(170 if t == craft_tab else 140, 36)
		_tabs.add_child(t)
	(craft_tab if _crafting else (sell_tab if _selling else buy_tab)).add_theme_color_override("font_color", GOLD)
	var first: Button = null
	if _crafting:
		for id in crafts:
			var it := ItemDB.get_item(id)
			var why := RealmCraft.why_not(id, combat.inv)
			var b := row(it.name, "%d 晶貨" % RealmCraft.RECIPES[id]["coins"], _craft.bind(id), why != "")
			b.focus_entered.connect(_describe_craft.bind(id))
			b.mouse_entered.connect(_describe_craft.bind(id))
			_list.add_child(b)
			if first == null:
				first = b
	elif _selling:
		var ids := combat.inv.items.keys().filter(func(i): return ItemDB.get_item(i).sell > 0)
		for id in ids:
			var it := ItemDB.get_item(id)
			var b := row("%s　× %d" % [it.name, combat.inv.count(id)], "%d 晶貨" % it.sell, _sell.bind(id))
			b.focus_entered.connect(_describe.bind(id))
			b.mouse_entered.connect(_describe.bind(id))
			_list.add_child(b)
			if first == null:
				first = b
		if ids.is_empty():
			_list.add_child(label("売れる物を持っていない。", 18, DIM_INK))
	else:
		for id in Shop.stock(_shop):
			var it := ItemDB.get_item(id)
			var owned := combat.inv.count(id) + (1 if id in [combat.inv.weapon, combat.inv.armor] else 0)
			var cost := Shop.price(id, combat.skills.bonus(&"shop_discount"))
			var b := row(it.name + ("　（所持 %d）" % owned if owned > 0 else ""), "%d 晶貨" % cost, _buy.bind(id), cost > combat.inv.coins)
			b.focus_entered.connect(_describe.bind(id))
			b.mouse_entered.connect(_describe.bind(id))
			_list.add_child(b)
			if first == null:
				first = b
	if first:
		first.grab_focus()
		first.focus_entered.emit()
	else:
		sell_tab.grab_focus()

func _refresh_inn() -> void:
	var price := Shop.inn_price(combat.stats)
	var stay := row("泊まる", "%d 晶貨" % price, _rest, price > combat.inv.coins)
	_list.add_child(stay)
	if combat.skills.spent() > 0:
		var rp := Shop.respec_price(combat.stats)
		var re := row("スキルを振り直す", "%d 晶貨" % rp, _respec, rp > combat.inv.coins)
		re.focus_entered.connect(func(): _desc.text = "宿の主人の昔話を聞きながら一晩考え直す。覚えたスキルをすべて忘れ、ポイントが戻る。")
		_list.add_child(re)
	_list.add_child(row("やめておく", "", close))
	_desc.text = "ひと晩ぐっすり眠ると、HPがすべて回復して朝になる。"
	stay.grab_focus()

func _describe(id: StringName) -> void:
	var it := ItemDB.get_item(id)
	var stat := ""
	match it.kind:
		&"weapon":
			stat = "攻撃力 %d　（いま %d → %+d）\n" % [it.attack, combat.inv.attack_bonus(), it.attack - combat.inv.attack_bonus()]
		&"armor":
			stat = "守備力 %d　（いま %d → %+d）\n" % [it.defense, combat.inv.defense_bonus(), it.defense - combat.inv.defense_bonus()]
	_desc.text = stat + it.desc

func _describe_craft(id: StringName) -> void:
	_describe(id)
	var why := RealmCraft.why_not(id, combat.inv)
	_desc.text = "素材：%s\n%s" % [RealmCraft.cost_text(id), why if why != "" else _desc.text]

func _craft(id: StringName) -> void:
	var it := ItemDB.get_item(id)
	if RealmCraft.make(id, combat.inv, combat.studies):
		combat.inv.equip(id)
		_greet.text = "ほらよ、%s だ。遠い地の素材は手になじむな。さっそく装備しておいた。" % it.name
	else:
		_greet.text = "素材がそろったら、また来な。"
	_refresh()

func _buy(id: StringName) -> void:
	match Shop.buy(combat.inv, id, combat.skills.bonus(&"shop_discount")):
		Shop.OK:
			var it := ItemDB.get_item(id)
			_greet.text = "まいどあり！　%s だね。" % it.name
			if it.kind in [&"weapon", &"armor"]:
				combat.inv.equip(id)
				_greet.text += "　さっそく装備しておいたよ。"
		Shop.NO_MONEY:
			_greet.text = "おっと、晶貨が足りないようだ。"
	_refresh()

func _sell(id: StringName) -> void:
	var it := ItemDB.get_item(id)
	if Shop.sell(combat.inv, id) == Shop.OK:
		_greet.text = "%s を %d 晶貨で引き取ったよ。" % [it.name, it.sell]
	_refresh()

func _respec() -> void:
	if Shop.respec(combat.inv, combat.stats, combat.skills) == Shop.OK:
		_greet.text = "さあ、まっさらな気持ちで。ポイントは全部戻ったよ。"
	else:
		_greet.text = "すまないね、晶貨が足りないよ。"
	_refresh()

func _rest() -> void:
	if Shop.rest(combat.inv, combat.stats) == Shop.NO_MONEY:
		_greet.text = "すまないね、晶貨が足りないよ。"
		_refresh()
		return
	close()
	rested.emit()
