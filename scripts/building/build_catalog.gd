class_name BuildCatalog
extends RefCounted
## Everything the player can build, with names, costs and what kind of slot it takes.

## The pieces in four groups (N switches the group; 1-9,0 pick inside it).
const CATEGORIES := [
	{"name": "骨組み", "types": [&"floor", &"wall", &"door_wall", &"window_wall", &"stone_wall", &"roof", &"stairs"]},
	{"name": "暮らし", "types": [&"campfire", &"fence", &"chest", &"bed", &"torch", &"pen_hut"]},
	{"name": "設備", "types": [&"obs_tower", &"transfer_stone", &"marker_stone", &"study_desk"]},
	{"name": "建物セット", "types": [&"set_hut", &"set_hall"]},
]
## Every piece in a row (the wheel and R go through all of them): the categories one after another.
const ORDER := [&"floor", &"wall", &"door_wall", &"window_wall", &"stone_wall", &"roof", &"stairs",
	&"campfire", &"fence", &"chest", &"bed", &"torch", &"pen_hut",
	&"obs_tower", &"transfer_stone", &"marker_stone", &"study_desk",
	&"set_hut", &"set_hall"]
## What a building set is made of (placed as ordinary pieces; see BuildGrid.set_parts).
const SETS := {
	&"set_hut": {&"floor": 1, &"wall": 3, &"door_wall": 1, &"roof": 1},
	&"set_hall": {&"floor": 4, &"wall": 6, &"door_wall": 1, &"window_wall": 1, &"roof": 4},
}
const SMALL_FOOTPRINT := 0.5

const DATA := {
	&"campfire": {"name": "拠点の焚き火", "cost": {&"wood": 5, &"stone": 3}, "kind": &"object",
		"desc": "拠点になる。倒れたらここで目覚め、近くに魔物が出なくなる。ひとつだけ置ける。"},
	&"floor": {"name": "土台", "cost": {&"wood": 4}, "kind": &"floor", "desc": "3m四方の床。斜面でも柱で支える。"},
	&"wall": {"name": "木の壁", "cost": {&"wood": 3}, "kind": &"wall", "desc": "マスの縁に立てる壁。"},
	&"door_wall": {"name": "戸口の壁", "cost": {&"wood": 4}, "kind": &"wall", "desc": "出入りできる口のある壁。"},
	&"window_wall": {"name": "窓の壁", "cost": {&"wood": 3}, "kind": &"wall", "desc": "外の見える窓つきの壁。"},
	&"stone_wall": {"name": "石の壁", "cost": {&"stone": 4}, "kind": &"wall", "desc": "がっしりした石積みの壁。"},
	&"roof": {"name": "屋根", "cost": {&"wood": 3}, "kind": &"roof", "desc": "壁の上にかける傾いた屋根。Qで向きを変える。"},
	&"stairs": {"name": "階段", "cost": {&"wood": 4}, "kind": &"floor", "desc": "上の階へ上がる階段。Qで向きを変える。"},
	&"fence": {"name": "柵", "cost": {&"wood": 2}, "kind": &"object", "desc": "3mの木の柵。"},
	&"chest": {"name": "収納箱", "cost": {&"wood": 6}, "kind": &"object", "desc": "物をしまっておける。どの箱も中身はつながっている。"},
	&"bed": {"name": "寝床", "cost": {&"wood": 4, &"moss_tuft": 2}, "kind": &"object", "desc": "眠るとHPが回復して朝になる。"},
	&"torch": {"name": "松明", "cost": {&"wood": 1}, "kind": &"object", "desc": "夜を照らす明かり。"},
	# 4-3: the base devices. footprint = radius kept clear; half = half the width (slope check);
	# limit = how many (a Studies method name when it grows); in_base = inside the campfire's ward.
	&"pen_hut": {"name": "飼育小屋", "cost": {&"wood": 12, &"stone": 4, &"moss_tuft": 4}, "kind": &"object",
		"footprint": 3.8, "half": 3.0, "needs": &"pen_hut", "limit": 3, "in_base": 4.0,
		"desc": "なだめた魔物を飼う囲い。えさをやり、なでると恵みをくれる。拠点の中に3つまで。"},
	&"obs_tower": {"name": "観測塔", "cost": {&"wood": 30, &"stone": 20, &"glow_spore": 3}, "kind": &"object",
		"footprint": 2.4, "half": 1.5, "needs": &"obs_tower", "limit": &"tower_max",
		"desc": "のぼると遠くまで見渡せ、まだ見ぬ場所が地図とコンパスに出る。"},
	&"transfer_stone": {"name": "転送石", "cost": {&"wood": 24, &"stone": 24, &"wisp_ember": 4}, "kind": &"object",
		"footprint": 1.5, "needs": &"transfer_stone", "limit": 1, "in_base": 0.0,
		"desc": "拠点に置く。外に置いた標の石へ、何度でも行き来できる。"},
	&"marker_stone": {"name": "標の石", "cost": {&"stone": 10, &"glow_spore": 2}, "kind": &"object",
		"footprint": 0.8, "needs": &"transfer_stone", "limit": &"marker_max",
		"desc": "旅先に置く転送の行き先。まわり 8m に魔物が出なくなる。転送石から 60m 以上離す。"},
	&"study_desk": {"name": "研究台", "cost": {&"wood": 10, &"stone": 6, &"glow_spore": 2}, "kind": &"object",
		"footprint": 1.2, "needs": &"study_desk", "limit": 1, "in_base": 0.0,
		"desc": "素材から薬や羽を作り（調合）、落とし物を調べて技術の経験にする（解析）。"},
	&"set_hut": {"name": "小屋（セット）", "cost": {}, "kind": &"set",
		"desc": "土台・壁3・戸口の壁・屋根をまとめて置く（1マス）。材料は部品の合計。"},
	&"set_hall": {"name": "広間（セット）", "cost": {}, "kind": &"set",
		"desc": "2×2マスの建物をまとめて置く（壁6・戸口・窓・屋根4）。材料は部品の合計。"},
}

static func name_of(t: StringName) -> String:
	return DATA[t]["name"] if DATA.has(t) else ""

static func desc_of(t: StringName) -> String:
	return DATA[t]["desc"]

static func kind_of(t: StringName) -> StringName:
	return DATA[t]["kind"]

## Materials for `t`; with `studies`, after 無駄のない手 (建築 Lv4). Removing a piece refunds
## the cost at that moment, so placing and removing never makes materials.
static func cost(t: StringName, studies: Studies = null) -> Dictionary:
	if SETS.has(t):
		var sum := {}
		for part in SETS[t]:
			var c := cost(part, studies)
			for id in c:
				sum[id] = sum.get(id, 0) + c[id] * SETS[t][part]
		return sum
	var base: Dictionary = DATA[t]["cost"] if DATA.has(t) else {}
	if studies == null:
		return base
	var out := {}
	for id in base:
		out[id] = studies.cost_cut(base[id])
	return out

static func cost_text(t: StringName, studies: Studies = null) -> String:
	var parts := []
	var c := cost(t, studies)
	for id in c:
		parts.append("%s %d" % [ItemDB.get_item(id).name, c[id]])
	return "・".join(parts)

## With `store` (整った収納, near a chest) the chests' contents count too.
static func can_afford(inv: Inventory, t: StringName, studies: Studies = null, store: ItemStore = null) -> bool:
	return has_all(inv, cost(t, studies), store)

static func has_all(inv: Inventory, c: Dictionary, store: ItemStore = null) -> bool:
	for id in c:
		if inv.count(id) + (store.count(id) if store else 0) < c[id]:
			return false
	return true

## What is still missing for `c`: {id: n}.
static func missing(inv: Inventory, c: Dictionary, store: ItemStore = null) -> Dictionary:
	var out := {}
	for id in c:
		var have := inv.count(id) + (store.count(id) if store else 0)
		if have < c[id]:
			out[id] = c[id] - have
	return out

## Pays from the bag first, then (with `store`) from the chests.
static func pay(inv: Inventory, t: StringName, studies: Studies = null, store: ItemStore = null) -> void:
	pay_all(inv, cost(t, studies), store)

static func pay_all(inv: Inventory, c: Dictionary, store: ItemStore = null) -> void:
	for id in c:
		var from_bag := mini(inv.count(id), c[id])
		if from_bag > 0:
			inv.remove(id, from_bag)
		if c[id] > from_bag and store:
			store.take(id, c[id] - from_bag)

static func is_set(t: StringName) -> bool:
	return SETS.has(t)

static func footprint(t: StringName) -> float:
	return DATA[t].get("footprint", SMALL_FOOTPRINT) if DATA.has(t) else SMALL_FOOTPRINT

static func is_big(t: StringName) -> bool:
	return footprint(t) > 1.0

## Index of the category `t` is in.
static func category_of(t: StringName) -> int:
	for i in CATEGORIES.size():
		if t in CATEGORIES[i]["types"]:
			return i
	return 0

## "" when `t` may be built with these studies, else what is needed.
static func locked_reason(t: StringName, studies: Studies) -> String:
	var key: StringName = DATA[t].get("needs", &"") if DATA.has(t) else &""
	if key == &"" or studies == null or studies.unlocked(key):
		return ""
	var u := StudyData.unlock_info(key)
	return "%sの知識が必要（%s Lv%d）" % [u["name"], StudyData.name_of(u["study"]), u["lv"]]

## How many of `t` a base may have (-1: no limit).
static func limit(t: StringName, studies: Studies) -> int:
	if t == &"campfire":
		return 1
	var l = DATA[t].get("limit", -1) if DATA.has(t) else -1
	if l is StringName:
		return studies.call(l) if studies else 2
	return l

static func refund(inv: Inventory, t: StringName, studies: Studies = null) -> void:
	var c := cost(t, studies)
	for id in c:
		inv.add(id, c[id])
