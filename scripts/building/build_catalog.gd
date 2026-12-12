class_name BuildCatalog
extends RefCounted
## Everything the player can build, with names, costs and what kind of slot it takes.

const ORDER := [&"campfire", &"floor", &"wall", &"door_wall", &"window_wall", &"stone_wall",
	&"roof", &"stairs", &"fence", &"chest", &"bed", &"torch"]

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
}

static func name_of(t: StringName) -> String:
	return DATA[t]["name"] if DATA.has(t) else ""

static func desc_of(t: StringName) -> String:
	return DATA[t]["desc"]

static func kind_of(t: StringName) -> StringName:
	return DATA[t]["kind"]

static func cost(t: StringName) -> Dictionary:
	return DATA[t]["cost"] if DATA.has(t) else {}

static func cost_text(t: StringName) -> String:
	var parts := []
	for id in cost(t):
		parts.append("%s %d" % [ItemDB.get_item(id).name, cost(t)[id]])
	return "・".join(parts)

static func can_afford(inv: Inventory, t: StringName) -> bool:
	for id in cost(t):
		if inv.count(id) < cost(t)[id]:
			return false
	return true

static func pay(inv: Inventory, t: StringName) -> void:
	for id in cost(t):
		inv.remove(id, cost(t)[id])

static func refund(inv: Inventory, t: StringName) -> void:
	for id in cost(t):
		inv.add(id, cost(t)[id])
