class_name ItemDB
extends RefCounted
## Every item in the game. Names and designs are original to PROJECT: NEXUS.

static var _items := {}

static func _row(id: StringName, kind: StringName, name: String, desc: String, price: int, extra := {}) -> void:
	var it := ItemDef.new()
	it.id = id
	it.kind = kind
	it.name = name
	it.desc = desc
	it.price = price
	it.sell = extra.get("sell", price / 2)
	it.attack = extra.get("attack", 0)
	it.defense = extra.get("defense", 0)
	it.heal = extra.get("heal", 0)
	it.effect = extra.get("effect", &"")
	_items[id] = it

static func _ensure() -> void:
	if not _items.is_empty():
		return
	# Weapons
	_row(&"branch_blade", &"weapon", "枝打ちの短剣", "旅立ちのときに持たされた、細身の短剣。", 0, {"attack": 6, "sell": 2})
	_row(&"iron_sword", &"weapon", "鉄の片手剣", "里の鍛冶が打った、扱いやすい剣。", 120, {"attack": 12})
	_row(&"heartwood_sword", &"weapon", "樹鋼の剣", "古い樹の芯を鋼に鍛え込んだ剣。軽くて鋭い。", 380, {"attack": 20})
	_row(&"storm_crystal_blade", &"weapon", "雷晶の大剣", "雷を宿した結晶の刃。森の奥の魔物にも通じる。", 900, {"attack": 32})
	# Armor
	_row(&"traveler_coat", &"armor", "旅人の外套", "風を通さない厚手の外套。", 0, {"defense": 2, "sell": 2})
	_row(&"leather_vest", &"armor", "革の胴着", "なめした革を重ねた胴着。", 90, {"defense": 6})
	_row(&"scale_mail", &"armor", "鱗の鎧", "川辺の獣の鱗を綴じた鎧。", 300, {"defense": 11})
	_row(&"barkplate", &"armor", "古樹の鎧", "千年樹の樹皮を固めた、軽く硬い鎧。", 760, {"defense": 18})
	# Consumables
	_row(&"heal_herb", &"consumable", "癒し草", "かじると傷が少し癒える。HPを35回復。", 8, {"heal": 35})
	_row(&"forest_elixir", &"consumable", "森の霊薬", "森の恵みを煮詰めた薬。HPを100回復。", 40, {"heal": 100})
	_row(&"return_feather", &"consumable", "帰り鳥の羽", "空にかざすと、拠点か里へ一瞬で帰れる。", 25, {"effect": &"return"})
	# Materials (sold, used for building)
	_row(&"moss_tuft", &"material", "苔のかたまり", "苔玉が落とす、ふかふかの苔。", 0, {"sell": 3})
	_row(&"thorn", &"material", "硬い棘", "棘背猪の背から抜けた、鉄のように硬い棘。", 0, {"sell": 8})
	_row(&"glow_spore", &"material", "光る胞子", "胞子灯が落とす、ほのかに光る胞子。", 0, {"sell": 12})
	_row(&"wood", &"material", "木材", "木から切り出した材木。建築に使う。", 0, {"sell": 1})
	_row(&"stone", &"material", "石", "岩から割り取った石。建築に使う。", 0, {"sell": 1})

static func get_item(id: StringName) -> ItemDef:
	_ensure()
	return _items.get(id)

static func has(id: StringName) -> bool:
	_ensure()
	return _items.has(id)

static func ids() -> Array:
	_ensure()
	return _items.keys()

static func of_kind(kind: StringName) -> Array:
	_ensure()
	return _items.keys().filter(func(i): return _items[i].kind == kind)
