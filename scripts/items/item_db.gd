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
	# 4-6 忘却都市: the guardian's blade, the smithy's blade
	_row(&"namegiver_blade", &"weapon", "名づけの剣", "名なしの守衛が守っていた、編み目の刃。名を呼ぶ者の手に、いちばん軽い。", 0, {"attack": 62, "sell": 1800})
	_row(&"weaver_needle", &"weapon", "編み針の剣", "古い歯車と編み糸で作った、細身の剣。", 0, {"attack": 55, "sell": 950})
	# 4-7 深海領域: the smithy's blade, the reward of 沈み灯の塔
	_row(&"tidebone_sword", &"weapon", "潮骨の剣", "潮針魚と渦殻の骨で打った剣。刃がかすかに青い。", 0, {"attack": 47, "sell": 700})
	_row(&"mioakari_blade", &"weapon", "澪灯の剣", "潮翼の大鱏が抱いていた灯を、刃に封じた剣。振るうたび、水の筋のような光が残る。", 0, {"attack": 52, "sell": 1000})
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
	# 4-7 深海領域: the guardian's mail, the smithy's mail
	_row(&"tidewarden_mail", &"armor", "潮守りの鎧", "深淵の渦殻の殻をつなぎ合わせた鎧。水の底の記憶が、微かに響く。", 0, {"defense": 42, "sell": 1400})
	_row(&"abyssscale_mail", &"armor", "深鱗の鎧", "渦殻のかけらと灯の真珠を綴じた鎧。暗い所で静かに光る。", 0, {"defense": 36, "sell": 640})
	# 4-6 忘却都市: the guardian's robe, the smithy's mail, the reward of 忘れ路の地下
	_row(&"weaver_robe", &"armor", "編み手の外衣", "編み手たちが着ていたと伝わる外衣。糸のほつれが、そのまま模様になっている。", 0, {"defense": 48, "sell": 1600})
	_row(&"mended_mail", &"armor", "継ぎ糸の鎧", "ほつれた糸を継ぎ合わせて作った鎧。", 0, {"defense": 40, "sell": 800})
	_row(&"threadbound_mail", &"armor", "綴じ糸の帷子", "千糸の綴じ手の糸を、真鍮の輪で綴じ合わせた帷子。動くたびに、かすかに糸が鳴る。", 0, {"defense": 44, "sell": 1000})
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
	_row(&"thin_fin", &"material", "細い鰭", "潮針魚の背から抜けた、針のような鰭。", 0, {"sell": 16})
	_row(&"lure_pearl", &"material", "灯の真珠", "灯もらいの誘いの灯に宿る、淡く光る真珠。", 0, {"sell": 34})
	_row(&"whorl_shell", &"material", "渦殻", "渦殻のかけら。耳を当てると波の音がする。", 0, {"sell": 30})
	_row(&"lore_thread", &"material", "ほつれた編み糸", "名なしの影のローブからほどけた、古い編み糸。", 0, {"sell": 28})
	_row(&"old_gear", &"material", "古い歯車", "歯車番の背中で回っていた、真鍮の歯車。", 0, {"sell": 40})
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
