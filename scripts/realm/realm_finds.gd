class_name RealmFinds
extends RefCounted
## The realms' own discoveries (the 世界図鑑's 「三つの地」 tab). Kept apart from the map's 30
## discoveries. 4-5 has the ten of the floating land (six on the islands, four on and around 天原);
## 4-6 / 4-7 add theirs.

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
	# 天原 (the great land) and the islet behind the clouds
	{"id": &"sky_cloudtree", "kind": &"sky", "category": &"plant", "name": "雲呑みの大樹",
		"desc": "空の森のまんなかに立つ、ひときわ太い木。朝ごとに枝で雲をすくい、昼には葉から細い霧を吐く。"},
	{"id": &"sky_rimfalls", "kind": &"sky", "category": &"terrain", "name": "雲落ちの滝",
		"desc": "大地の縁から空へこぼれ落ちる滝。下まで届く前に、水はほどけて霧になる。"},
	{"id": &"sky_star_floor", "kind": &"sky", "category": &"ruin", "name": "空図の床",
		"desc": "古の空都の広場に敷かれた石の床。光る石が、島々と大地の並びをそのまま写している。"},
	{"id": &"sky_hidden_bell", "kind": &"sky", "category": &"ruin", "name": "雲隠れの鐘楼",
		"desc": "雲の足場の先、地図にない小島に立つ小さな鐘楼。鐘は、雲を踏む者が来たときだけ鳴る。"},
	# 4-6 忘却都市
	{"id": &"city_namebloom", "kind": &"city", "category": &"plant", "name": "忘れ名草",
		"desc": "石の隙間に咲く小さな白い花。花びらに、ひとつずつ字のような刻みがある。"},
	{"id": &"city_dry_canal", "kind": &"city", "category": &"terrain", "name": "乾いた運河",
		"desc": "水を失った運河。底には、船の形をした影だけが残っている。"},
	{"id": &"city_workshop", "kind": &"city", "category": &"ruin", "name": "編み手の工房",
		"desc": "糸と針の道具が、いまも棚に並んでいる。誰かが、ほんの少し前まで使っていたように。"},
	{"id": &"city_windmill", "kind": &"city", "category": &"ruin", "name": "風車塔の跡",
		"desc": "羽根を失った風車塔。柱の回る音が、ずっと下から聞こえる。"},
	{"id": &"city_playground", "kind": &"city", "category": &"ruin", "name": "子らの遊び場",
		"desc": "小さな石の輪が並ぶ広場。かけっこの跡のような擦り減りが残っている。"},
	# 4-7 深海領域
	{"id": &"deep_lampcoral", "kind": &"deep", "category": &"plant", "name": "灯り珊瑚",
		"desc": "枝の先が淡い青に灯る珊瑚。暗い底では、道しるべになる。"},
	{"id": &"deep_kelp", "kind": &"deep", "category": &"plant", "name": "揺れ昆布の森",
		"desc": "背の高い昆布が、潮の流れの向きに合わせて一斉に傾く。"},
	{"id": &"deep_bubblespring", "kind": &"deep", "category": &"terrain", "name": "息の泡の泉",
		"desc": "海底の割れ目から、泡が絶えず立ちのぼる。泡のなかは、少しだけ息が楽になる。"},
	{"id": &"deep_whorlhill", "kind": &"deep", "category": &"terrain", "name": "鳴く貝殻の丘",
		"desc": "巨大な貝殻が積み重なった丘。耳を近づけると、遠い波の音がする。"},
	{"id": &"deep_waterclock", "kind": &"deep", "category": &"ruin", "name": "沈んだ水時計",
		"desc": "水の流れで時を測った装置。針はとうに止まり、今は魚の寝床になっている。"},
	{"id": &"deep_altar", "kind": &"deep", "category": &"ruin", "name": "記憶の祭壇",
		"desc": "底の門の手前にある小さな祭壇。刻まれた文字は、読まれるのを待っている。"},
	{"id": &"city_watchpost", "kind": &"city", "category": &"ruin", "name": "灯守りの詰所",
		"desc": "灯を守る者が夜を明かした小屋。壁に、灯の数を数えた線が無数に刻まれている。"},
]

static func find(id: StringName) -> Dictionary:
	for f in FINDS:
		if f["id"] == id:
			return f
	return {}

static func of_kind(kind: StringName) -> Array:
	return FINDS.filter(func(f): return f["kind"] == kind)
