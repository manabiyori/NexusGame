class_name RealmFinds
extends RefCounted
## The realms' own discoveries (the 世界図鑑's 「三つの地」 tab). Kept apart from the map's 30
## discoveries. 4-5 has the six of the floating land; 4-6 / 4-7 add theirs.

const CATEGORY_NAMES := {&"plant": "植物", &"terrain": "地形", &"ruin": "遺跡"}
const FINDS := [
	{"id": &"sky_moss", "kind": &"sky", "category": &"plant", "name": "雲渡りの苔",
		"desc": "浮いた岩の裏側に群れて育つ苔。風が止むと、淡く光る。"},
	{"id": &"sky_windbell", "kind": &"sky", "category": &"plant", "name": "風鈴草",
		"desc": "細い茎の先に透きとおった鈴がつく。風が通るたび、遠くまで澄んだ音が届く。"},
	{"id": &"sky_inverse_falls", "kind": &"sky", "category": &"terrain", "name": "逆さ滝",
		"desc": "落ちずに空へ昇っていく水の筋。島の縁で、雲に溶ける。"},
	{"id": &"sky_stepstones", "kind": &"sky", "category": &"terrain", "name": "渡り石の列",
		"desc": "島と島のあいだに、かつて石の橋がかかっていた跡。いまは土台だけが浮いている。"},
	{"id": &"sky_ring_dais", "kind": &"sky", "category": &"ruin", "name": "風見の環の台座",
		"desc": "環を据えた石の台座。環はなくなり、風だけが同じ向きに回っている。"},
	{"id": &"sky_observatory", "kind": &"sky", "category": &"ruin", "name": "空の観測所",
		"desc": "雲の上に建てられた小さな円い塔。窓はすべて、島のあった方を向いている。"},
]

static func find(id: StringName) -> Dictionary:
	for f in FINDS:
		if f["id"] == id:
			return f
	return {}

static func of_kind(kind: StringName) -> Array:
	return FINDS.filter(func(f): return f["kind"] == kind)
