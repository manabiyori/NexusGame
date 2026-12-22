class_name StudyData
extends RefCounted
## Tables for the five studies (探索・生物学・技術・建築・考古学): experience per level, what each
## level unlocks, the field tools and the inscription fragments. All names and texts are original.

## [id, name, short line, colour]
const STUDIES := [
	[&"explore", "探索", "遠くの地を見つける", Color(0.55, 0.85, 1.0)],
	[&"biology", "生物学", "生き物のことを知る", Color(0.6, 0.95, 0.6)],
	[&"tech", "技術", "素材から道具を作る", Color(1.0, 0.75, 0.4)],
	[&"build", "建築", "拠点を整える", Color(0.9, 0.72, 0.5)],
	[&"archaeo", "考古学", "古代の文字を読む", Color(0.95, 0.8, 1.0)],
]
const MAX_LEVEL := 10
## Experience needed to go from level n to n+1 (index 0 = Lv1→2).
const NEED := [30, 60, 110, 170, 250, 360, 520, 750, 1050]

## Per study: [level, key, name, effect text, record only (used in a later update)]
const UNLOCKS := {
	&"explore": [
		[2, &"reveal_1", "見渡す力 I", "歩くと地図が晴れる範囲が 48m に広がる", false],
		[3, &"sense", "気配の目", "コンパスに未発見のものが 260m 先まで映る", false],
		[4, &"track", "足跡の勘", "ダンジョンの入口を 60m 先から見つけられる", false],
		[5, &"obs_tower", "観測の心得", "観測塔が作れるようになった", false],
		[6, &"transfer_stone", "転送の心得", "転送石が作れるようになった", false],
		[7, &"unknown_marks", "地図の「？」", "晴れた場所にある未発見のものが、地図に「？」で出る", false],
		[8, &"reveal_2", "見渡す力 II", "地図が晴れる範囲が 56m に広がる", false],
		[9, &"reach", "発見の手", "「調べる」が 4.5m 先まで届く", false],
		[10, &"sky_map", "空の地図欄", "領域の地図に、まだ行っていない島と上昇気流が出る", false],
	],
	&"biology": [
		[2, &"herb_1", "薬草の知識 I", "癒し草・森の霊薬の回復量 +15%", false],
		[3, &"stealth_1", "気配を消す I", "魔物が気づく距離が 9割になる", false],
		[4, &"butcher_1", "解体の心得 I", "落とし物が 10% でもう1つ手に入る", false],
		[5, &"pen_hut", "飼育の心得", "飼育小屋が作れる。弱った魔物をなだめられる。生態の地図が見られる", false],
		[6, &"herb_2", "薬草の知識 II", "回復量が +30% になる", false],
		[7, &"stealth_2", "気配を消す II", "魔物が気づく距離が 8割になる", false],
		[8, &"butcher_2", "解体の心得 II", "もう1つ手に入る確率が 20% になる", false],
		[9, &"ecosystem", "生態の観察", "飼育画面で生態が見られる。生態の地図に数と原因が出る", false],
		[10, &"rare_eye", "見分ける目", "めずらしい個体が見分けられる", false],
	],
	&"tech": [
		[2, &"lamp", "夜灯の設計", "道具「夜灯」を作れる", false],
		[3, &"scope", "遠見の設計", "道具「遠見の筒」を作れる", false],
		[4, &"bearing", "方位石の設計", "道具「方位石」を作れる", false],
		[5, &"lamp_plus", "夜灯の改良", "夜灯の光が 18m 先まで届く", false],
		[6, &"study_desk", "研究の心得", "研究台が作れるようになった", false],
		[7, &"scope_plus", "遠見の改良", "遠見の筒で、より遠く（220m）まで見通せる", false],
		[8, &"bearing_plus", "方位石の改良", "方位石が 500m 先まで探り、30秒で使える", false],
		[9, &"area_tools", "遠い地の道具", "新しい地で使う道具の知識", true],
		[10, &"device_parts", "設備の部品", "設備をもう1つ置ける（観測塔・標の石）", false],
	],
	&"build": [
		[2, &"storage_list", "整った収納", "箱の中身を材料に使える（箱から20m以内）。持ち物に「箱の中」", false],
		[3, &"free_place", "自由な造り", "自由置き（V）が使える", false],
		[4, &"wood_arm", "木こりの腕", "木を叩くと木材がもう1つ取れる", false],
		[5, &"thrift", "無駄のない手", "材料が4つ以上の部品は、1つ少なく作れる", false],
		[6, &"ward_1", "拠点の守り I", "拠点の焚き火の魔物よけが 40m に広がる", false],
		[7, &"stone_arm", "石切りの腕", "岩を叩くと石がもう1つ取れる", false],
		[8, &"ward_2", "拠点の守り II", "魔物よけが 48m に広がる", false],
		[9, &"rest", "拠点の安らぎ", "拠点があるとき、倒れて落とす晶貨が半分になる", false],
		[10, &"big_devices", "大きな設備", "大きな設備が置ける（観測塔 220m・飼育小屋 4頭）", false],
	],
	&"archaeo": [
		[2, &"ruin_sense", "遺跡の気配", "遺跡の気配がコンパスに 1.4倍遠くから映る", false],
		[3, &"appraise_1", "宝箱の鑑定 I", "ダンジョンの宝箱の晶貨 +25%", false],
		[4, &"guardian_1", "守り手の理 I", "ダンジョンの主への与ダメージ +5%", false],
		[5, &"forgotten_gate", "忘却の門", "古代都市の入口の知識", true],
		[6, &"relic_eye", "遺物の目利き", "遺跡を調べると晶貨 40 を見つける", false],
		[7, &"appraise_2", "宝箱の鑑定 II", "宝箱の晶貨 +50%", false],
		[8, &"guardian_2", "守り手の理 II", "主への与ダメージ +10%", false],
		[9, &"ancient_devices", "古代の装置", "古代の装置が動かせる（浮遊大陸の風の柱）", false],
		[10, &"deep_city", "都の最奥", "古代都市の最奥の知識", true],
	],
}

## Field tools (tech): made once, kept for good. Materials are used up.
const TOOL_ORDER := [&"lamp", &"scope", &"bearing"]
const TOOLS := {
	&"lamp": {"name": "夜灯", "lv": 2, "cost": {&"wood": 3, &"glow_spore": 4, &"moss_tuft": 2},
		"desc": "［G］で頭上に明かりをともす。夜もダンジョンの中も照らす。"},
	&"scope": {"name": "遠見の筒", "lv": 3, "cost": {&"wood": 4, &"thorn": 4, &"moss_tuft": 3},
		"desc": "［G］を押している間、遠くをのぞく。地図が晴れ、未発見の入口や発見物が見つかる。"},
	&"bearing": {"name": "方位石", "lv": 4, "cost": {&"stone": 6, &"dusk_feather": 2, &"glow_spore": 3},
		"desc": "［G］でいちばん近い未発見のものの方角を、しばらくコンパスに示す。"},
}

## Species (biology) in the order shown in the study book.
const SPECIES := [&"mossling", &"thornback", &"sporelamp", &"evemoth", &"duskwing", &"shellcrab", &"wisp",
	&"cloudpuff", &"galewing", &"isletortoise", &"nameless", &"gearwarden",
	&"needlefin", &"lanternjaw", &"whorlshell"]
## Kills for each star, and the experience each star gives (once per species).
const STAR_KILLS := [1, 10, 30]
const STAR_XP := [10.0, 15.0, 25.0]

## Inscription fragments (archaeology). Read in order they tell one story.
const FRAGMENTS := [
	{"no": 1, "id": &"frag_01", "title": "はじめの風", "need_lv": 1, "source": {"type": &"discovery", "id": &"stone_circle"},
		"text": "はじめ、風は島のどこにも留まらなかった。編み手たちは石を立て、柱を回し、風に帰る場所を与えた。"},
	{"no": 2, "id": &"frag_02", "title": "四つの息", "need_lv": 1, "source": {"type": &"discovery", "id": &"broken_tablet"},
		"text": "柱は四つの息を呼ぶ。根の息、駆ける息、水の息、結ぶ息。どれかひとつ欠ければ、風はよろめく。"},
	{"no": 3, "id": &"frag_03", "title": "預かる者", "need_lv": 2, "source": {"type": &"big", "id": &"big_forest"},
		"text": "四つの息には、それぞれ守り手を置いた。守り手は眠らず、息を抱いて待つ。柱の呼ぶ声が弱まれば、抱いたまま離さずに眠りつづける。"},
	{"no": 4, "id": &"frag_04", "title": "名を捨てた日", "need_lv": 2, "source": {"type": &"gated", "needs": &"root_climb"},
		"text": "都には名があった。いまは誰も知らない。名を捨てたのは我ら自身だ。忘れることで、あの日の痛みを軽くした。"},
	{"no": 5, "id": &"frag_05", "title": "試しの掟", "need_lv": 3, "source": {"type": &"big", "id": &"big_meadow"},
		"text": "守り手は手を試す。弱き手には渡すな。強いだけの手にも、ただ渡すな。風を愛でる手にこそ、息を返せ。"},
	{"no": 6, "id": &"frag_06", "title": "空が割れた日", "need_lv": 3, "source": {"type": &"discovery", "id": &"sky_obelisk"},
		"text": "あの日、空が割れた。島の端は雲へ浮かび、海は都の足もとへ回りこんだ。柱だけが、三日三晩、回りつづけた。"},
	{"no": 7, "id": &"frag_07", "title": "雲の上の灯", "need_lv": 4, "source": {"type": &"gated", "needs": &"wind_ride"},
		"text": "浮いた地には、いまも風の道が残る。風に乗る者は、雲の上の灯を探せ。灯は、離ればなれになった我らの子らの帰り道だ。"},
	{"no": 8, "id": &"frag_08", "title": "水の底の門", "need_lv": 4, "source": {"type": &"gated", "needs": &"water_breath"},
		"text": "水の底にも門がある。息を知る者だけが、鍵のない扉を押せる。扉の向こうに、都の記憶が眠っている。"},
	{"no": 9, "id": &"frag_09", "title": "読まれるための石", "need_lv": 5, "source": {"type": &"big", "id": &"big_river"},
		"text": "石に刻むのは、残すためではない。読まれるためだ。読む者がいるかぎり、忘却は終わりではない。"},
	{"no": 10, "id": &"frag_10", "title": "最後の言葉", "need_lv": 6, "source": {"type": &"big", "id": &"big_highland"},
		"text": "これを読む者へ。柱を回し、風を返してほしい。そして、名を持たぬ都に、もう一度、名をつけてやってほしい。"},
	# 4-5〜4-7: the three far realms answer the old stones (sources: realm finds, deepest chests, a stele)
	{"no": 11, "id": &"frag_11", "title": "数える輪", "need_lv": 5, "source": {"type": &"realm", "id": &"sky_ring_dais"},
		"text": "環は風を数える輪だった。回るたびに、離れた島にも同じ風が届いた。"},
	{"no": 12, "id": &"frag_12", "title": "灯を載せた鶴", "need_lv": 6, "source": {"type": &"realm", "id": &"realm_sky"},
		"text": "浮いた地へ渡った子らは、鶴の背に灯を載せた。灯が見えるあいだは、帰り道がある。"},
	{"no": 13, "id": &"frag_13", "title": "沈めた暦", "need_lv": 6, "source": {"type": &"realm", "id": &"deep_waterclock"},
		"text": "水は都の足もとへ回りこんだ。我らは暦を水の底へ沈め、潮が満ちるたびに読み返した。"},
	{"no": 14, "id": &"frag_14", "title": "渦の殻", "need_lv": 7, "source": {"type": &"realm", "id": &"realm_deep"},
		"text": "忘れたくないものは、殻に閉じこめて沈めた。殻は潮に磨かれて、いつか手のひらほどの渦になる。"},
	{"no": 15, "id": &"frag_15", "title": "名のない門", "need_lv": 8, "source": {"type": &"realm", "id": &"P2"},
		"text": "門に名を刻まなかったのは、戻る者が、自分の手で名づけられるようにだ。"},
	{"no": 16, "id": &"frag_16", "title": "結びの言葉", "need_lv": 10, "source": {"type": &"realm", "id": &"city_archive"},
		"text": "四つの息を結べ。結べば柱は回り、都は目を覚ます。名は、呼ばれるためにある。呼ぶ者が、ここにいる。"},
]
## Where an unfound fragment hides, shown as a hint in the study book.
const SOURCE_HINTS := {&"discovery": "遺跡の発見物", &"big": "大ダンジョンの最奥の宝箱", &"gated": "力が要る小ダンジョンの宝箱",
	&"realm": "三つの地の遺跡と宝箱"}

static func name_of(id: StringName) -> String:
	for s in STUDIES:
		if s[0] == id:
			return s[1]
	return ""

static func color_of(id: StringName) -> Color:
	for s in STUDIES:
		if s[0] == id:
			return s[3]
	return Color.WHITE

static func ids() -> Array:
	return STUDIES.map(func(s): return s[0])

## Total experience needed to reach `lv` (Lv1 = 0, Lv10 = 3300).
static func total_for(lv: int) -> float:
	var t := 0.0
	for i in clampi(lv - 1, 0, NEED.size()):
		t += NEED[i]
	return t

## Which study and level an unlock key needs: {"study", "lv", "name"} ({} when unknown).
static func unlock_info(key: StringName) -> Dictionary:
	for id in UNLOCKS:
		for row in UNLOCKS[id]:
			if row[1] == key:
				return {"study": id, "lv": row[0], "name": row[2]}
	return {}

## "探索 Lv5 で解放" for an unlock key.
static func need_text(key: StringName) -> String:
	var u := unlock_info(key)
	return "" if u.is_empty() else "%s Lv%d で解放" % [name_of(u["study"]), u["lv"]]

static func fragment(id: StringName) -> Dictionary:
	for f in FRAGMENTS:
		if f["id"] == id:
			return f
	return {}
