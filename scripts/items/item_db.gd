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
	_row(&"iron_sword", &"weapon", "鉄の片手剣", "里の鍛冶が打った、扱いやすい剣。", 90, {"attack": 12})
	_row(&"heartwood_sword", &"weapon", "樹鋼の剣", "古い樹の芯を鋼に鍛え込んだ剣。軽くて鋭い。", 380, {"attack": 20})
	_row(&"storm_crystal_blade", &"weapon", "雷晶の大剣", "雷を宿した結晶の刃。森の奥の魔物にも通じる。", 900, {"attack": 32})
	_row(&"rootfang_blade", &"weapon", "根喰いの牙剣", "根喰いの古獣の牙を削り出した剣。土の底の力が宿る。", 0, {"attack": 26, "sell": 300})
	# 4-5 浮遊大陸: the guardian's blade and the smithy's 素材で作る
	_row(&"cloudcrane_blade", &"weapon", "雲羽の大剣", "雲居の大鶴の羽から作られた、軽く長い刃。風が刃に沿って流れる。", 0, {"attack": 50, "sell": 1100})
	_row(&"galefeather_blade", &"weapon", "嵐羽の短剣", "嵐羽の羽を束ねた、鋭くよくしなる短剣。", 0, {"attack": 40, "sell": 520})
	_row(&"crystalwing_blade", &"weapon", "晶翼の剣", "晶翼の守り手の翼から生まれた、透きとおる刃。", 0, {"attack": 44, "sell": 900})
	# Armor
	_row(&"traveler_coat", &"armor", "旅人の外套", "風を通さない厚手の外套。", 0, {"defense": 2, "sell": 2})
	_row(&"leather_vest", &"armor", "革の胴着", "なめした革を重ねた胴着。", 70, {"defense": 6})
	_row(&"scale_mail", &"armor", "鱗の鎧", "川辺の獣の鱗を綴じた鎧。", 300, {"defense": 11})
	_row(&"barkplate", &"armor", "古樹の鎧", "千年樹の樹皮を固めた、軽く硬い鎧。", 760, {"defense": 18})
	_row(&"stormhide_mail", &"armor", "嵐角の皮鎧", "嵐角の大獣の毛皮を張った鎧。風をはらんで軽い。", 0, {"defense": 15, "sell": 400})
	_row(&"marshscale_mail", &"armor", "大顎の鱗鎧", "沼の大顎の硬い鱗を綴じた鎧。", 0, {"defense": 24, "sell": 700})
	_row(&"cloudcotton_cloak", &"armor", "雲綿の羽織", "雲綿を何層も重ねた羽織。軽くて、衝撃をやわらげる。", 0, {"defense": 28, "sell": 480})
	_row(&"windward_garb", &"armor", "風守の装束", "四つの力を集めた者に贈られる、風見の里の守り人の装束。", 0, {"defense": 34, "sell": 1200})
	_row(&"wyrmstone_mantle", &"armor", "石竜の鱗衣", "天蓋の石竜の、雲の色をした鱗を綴じた羽織。重さを感じないほど軽い。", 0, {"defense": 31, "sell": 900})
	# Consumables
	_row(&"heal_herb", &"consumable", "癒し草", "かじると傷が少し癒える。HPを35回復。", 8, {"heal": 35})
	_row(&"forest_elixir", &"consumable", "森の霊薬", "森の恵みを煮詰めた薬。HPを100回復。", 40, {"heal": 100})
	_row(&"return_feather", &"consumable", "帰り鳥の羽", "空にかざすと、拠点か里へ一瞬で帰れる。", 25, {"effect": &"return"})
	# Materials (sold, used for building)
	_row(&"moss_tuft", &"material", "苔のかたまり", "苔玉が落とす、ふかふかの苔。", 0, {"sell": 3})
	_row(&"thorn", &"material", "硬い棘", "棘背猪の背から抜けた、鉄のように硬い棘。", 0, {"sell": 8})
	_row(&"glow_spore", &"material", "光る胞子", "胞子灯が落とす、ほのかに光る胞子。", 0, {"sell": 12})
	_row(&"dusk_feather", &"material", "影羽の羽", "影羽が落とす、光を吸う黒い羽。", 0, {"sell": 14})
	_row(&"rock_shell", &"material", "岩殻のかけら", "岩殻蟹の甲羅のかけら。石より硬い。", 0, {"sell": 16})
	_row(&"wisp_ember", &"material", "鬼火の残り火", "鬼火が消えたあとに残る、冷たい火。", 0, {"sell": 18})
	_row(&"moth_dust", &"material", "蛾の鱗粉", "宵蛾の羽からこぼれる、淡く光る粉。", 0, {"sell": 6})
	_row(&"cloud_cotton", &"material", "雲綿の房", "雲綿が落とす、空気をたっぷり含んだ綿。", 0, {"sell": 10})
	_row(&"gale_feather", &"material", "嵐の羽", "嵐羽の翼から抜けた、風を切る羽。", 0, {"sell": 20})
	_row(&"sky_crystal", &"material", "空晶のかけら", "島亀の甲羅に育つ、空色の結晶のかけら。", 0, {"sell": 26})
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
