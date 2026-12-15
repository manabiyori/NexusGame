class_name HistoryData
extends RefCounted
## Tables for the world history (4-2): the nine subjects, four routes, their facilities, the four
## explorers and their lines. Texts are original. Every duration goes through TIME_SCALE.

## One knob for every research time (QA tunes it after play-testing).
static var TIME_SCALE := 1.0

const RECORD_VERSION := 1
const SAVE_VERSION := 1
const DAY_LENGTH := 1200.0 ## = DayCycle.DAY_LENGTH (one in-game day, 20 real minutes)
const ROUTE_OPEN_DELAY := 120.0
const FACILITY_DELAY := 180.0
const NPC_TIME_MULT := 3.0
const LAB_TIME_MULT := 0.75
const PLAYER_XP := 25.0
const READ_XP := 10.0
const WALK_XP := 15.0
const LAB_XP := 30.0
const MAX_LOG := 400
const SITE_RADIUS := 12.0
const LANDMARK_SITE_RADIUS := 30.0
const END_RADIUS := 12.0
const REST_COOLDOWN := 600.0
const REST_SAFE := 14.0
const APPEAR_DIST := 25.0

## Explorer pace
const NPC_PERIOD := 300.0
const NPC_START := 1800.0
const NPC_GRACE := 3600.0
const NPC_MAX_SOLVES := 3
const NPC_MAX_WALKS := 2
const NPC_WALK_AFTER := 3600.0
const NPC_WALK_KEEP_AWAY := 150.0
const RUMOR_MAX := 12
const RUMOR_GAP := 900.0
const RUMOR_MIN_FOUND := 6
const NOTE_MAX := 3

## The nine subjects: [id, kind, study, need lv, materials, seconds, where, learned text]
## kind: ruin / terrain / plant / creature. where: site (現地) / office (里の記録所・研究所).
const SUBJECTS := [
	{"id": &"stone_circle", "kind": &"ruin", "study": &"archaeo", "lv": 2, "cost": {&"glow_spore": 2, &"moss_tuft": 2}, "time": 240.0, "where": &"site",
		"learned": "九本の石は、風が吹く九つの向きを指している。中央の台に立つと、遠くの道しるべが読める。"},
	{"id": &"broken_tablet", "kind": &"ruin", "study": &"archaeo", "lv": 2, "cost": {&"moss_tuft": 3, &"stone": 2}, "time": 240.0, "where": &"site",
		"learned": "拓本を重ねると、石板は「編み手の道しるべ」の一部だと分かった。欠けた所には、風の道の絵がある。"},
	{"id": &"old_aqueduct", "kind": &"ruin", "study": &"archaeo", "lv": 3, "cost": {&"wood": 4, &"stone": 4}, "time": 360.0, "where": &"site",
		"learned": "水路の石組みは、水を運ぶだけでなく、川の浅い所へ人を導く目印でもあった。"},
	{"id": &"sky_obelisk", "kind": &"ruin", "study": &"archaeo", "lv": 4, "cost": {&"dusk_feather": 2, &"glow_spore": 3}, "time": 480.0, "where": &"site",
		"learned": "結晶は風の柱の方角を指す。島のどこからでも帰り道が分かるようにするための灯だった。"},
	{"id": &"giant_tree", "kind": &"terrain", "study": &"explore", "lv": 3, "cost": {&"wood": 3, &"moss_tuft": 4}, "time": 360.0, "where": &"site",
		"learned": "始祖の樹の根は、里の風見の柱まで地下でつながっている。根の流れに沿えば、迷わない。"},
	{"id": &"singing_sandbar", "kind": &"terrain", "study": &"explore", "lv": 3, "cost": {&"stone": 3, &"wood": 2}, "time": 300.0, "where": &"site",
		"learned": "砂が鳴る所は、川底が硬くて浅い。鈴の音をたどれば、安全に渡れる。"},
	{"id": &"firefly_bulb", "kind": &"plant", "study": &"biology", "lv": 2, "cost": {&"glow_spore": 3}, "time": 240.0, "where": &"site",
		"learned": "ホタルダマの樹液を煮出すと、昼でも淡い光が残る。夜道の目印になる。"},
	{"id": &"sporelamp", "kind": &"creature", "study": &"biology", "lv": 2, "cost": {&"glow_spore": 4}, "time": 300.0, "where": &"office",
		"learned": "胞子灯は光る胞子を風上へ飛ばして仲間を呼ぶ。胞子の列は、森の迷い道の目印になる。"},
	{"id": &"duskwing", "kind": &"creature", "study": &"biology", "lv": 3, "cost": {&"dusk_feather": 3}, "time": 360.0, "where": &"office",
		"learned": "影羽は暗がりでも決まった風の道を飛ぶ。その飛び方から、空の向きが読める。"},
]

## Routes: keys, where they lead (`target`: the subject whose place they lead to), the facility.
const ROUTES := [
	{"id": &"wind_road", "name": "風の道", "keys": [&"stone_circle", &"broken_tablet"], "target": &"stone_circle", "dest": "祭壇",
		"variant": "trail", "facility": "rest_hut", "facility_name": "風読みの屋根", "glow": false},
	{"id": &"old_tree_road", "name": "古樹の道", "keys": [&"giant_tree", &"firefly_bulb", &"sporelamp"], "target": &"giant_tree", "dest": "始祖の樹",
		"variant": "trail", "facility": "rest_hut", "facility_name": "根かげの宿り", "glow": true},
	{"id": &"aqueduct_bridge", "name": "水路の橋", "keys": [&"old_aqueduct", &"singing_sandbar"], "target": &"old_aqueduct", "dest": "向こう岸",
		"variant": "bridge", "facility": "rest_hut", "facility_name": "渡し場の小屋", "glow": false},
	{"id": &"sky_road", "name": "天指しの道", "keys": [&"sky_obelisk", &"duskwing"], "target": &"sky_obelisk", "dest": "高台",
		"variant": "trail", "facility": "lab", "facility_name": "天指しの研究所", "glow": false},
]

const FACILITY_LINES := {"rest_hut": "ここで休める。まわりは魔物が出ない", "lab": "研究席が2つになった"}

## Explorers: id, name, title, chance to act on a turn, colour, what they do (in order),
## which kinds of subject they study / hear rumours of.
const EXPLORERS := [
	{"id": "npc:tobi", "name": "トビ", "title": "走り屋のトビ", "chance": 0.6, "color": Color(0.55, 0.85, 1.0),
		"order": [&"rumor", &"walk", &"note"], "study": [], "rumor": [&"terrain", &"ruin"]},
	{"id": "npc:setsu", "name": "セツ", "title": "碑文読みのセツ", "chance": 0.4, "color": Color(0.95, 0.8, 1.0),
		"order": [&"study", &"rumor", &"note"], "study": [&"ruin"], "rumor": [&"ruin"]},
	{"id": "npc:yorune", "name": "ヨルネ", "title": "夜歩きのヨルネ", "chance": 0.5, "color": Color(0.6, 0.95, 0.6),
		"order": [&"study", &"rumor", &"note"], "study": [&"plant", &"creature"], "rumor": [&"plant"]},
	{"id": "npc:mirma", "name": "ミルマ", "title": "橋かけのミルマ", "chance": 0.5, "color": Color(1.0, 0.75, 0.4),
		"order": [&"study", &"walk", &"rumor", &"note"], "study": [&"terrain"], "rumor": [&"plant", &"terrain", &"ruin"]},
]
const PLAYER_COLOR := Color(0.93, 0.82, 0.52)
const WORLD_COLOR := Color(0.7, 0.74, 0.72)

## 口ぐせ (Appendix C)
const NOTES := {
	"npc:tobi": ["今日もいい風だ。地図の端まで走ってくる", "道に迷った。いや、迷ったことにしておこう", "里の灯がまだ見える。もう少し先まで"],
	"npc:setsu": ["文字は急がない。石が待ってくれる", "欠けた所に、昔の人の息づかいがある", "読めた、とは言わない。読ませてもらった、と言う"],
	"npc:yorune": ["夜は草が正直だ", "あの獣は、こちらを見ていた", "光る胞子が、足もとで鳴いた気がした"],
	"npc:mirma": ["橋は渡る人の数だけ強くなる", "釘が足りない。木は余っている", "川は、どこで渡ってほしいか教えてくれる"],
}

const KINDS := [&"found", &"study_start", &"study_yield", &"study_done", &"listed", &"route_open", &"route_walked",
	&"facility_built", &"rumor", &"note", &"milestone", &"ecology"]
## Kinds that are never dropped when the log is trimmed.
const KEEP_KINDS := [&"found", &"study_start", &"study_yield", &"study_done", &"listed", &"route_open", &"route_walked", &"facility_built", &"milestone", &"ecology"]
## 4-4: what the ecosystem records.
const ECO_WHATS := ["shrunk", "grew", "tame_wild", "nushi_seen", "nushi_down", "new_species"]

const DIRS := [&"n", &"ne", &"e", &"se", &"s", &"sw", &"w", &"nw"]
const DIR_NAMES := {&"n": "北", &"ne": "北東", &"e": "東", &"se": "南東", &"s": "南", &"sw": "南西", &"w": "西", &"nw": "北西"}
const BAND_NAMES := ["里のすぐ近く", "里から歩いて少しの所", "里から歩いてだいぶ遠く", "島の果てに近い所"]
const KIND_PHRASES := {&"plant": "見慣れない草花", &"terrain": "奇妙な地形", &"ruin": "古い石の跡"}

static var _disc_cache := {}

static func subject(id: StringName) -> Dictionary:
	for s in SUBJECTS:
		if s["id"] == id:
			return s
	return {}

static func subject_ids() -> Array:
	return SUBJECTS.map(func(s): return s["id"])

static func subject_index(id: StringName) -> int:
	for i in SUBJECTS.size():
		if SUBJECTS[i]["id"] == id:
			return i
	return -1

static func route(id: StringName) -> Dictionary:
	for r in ROUTES:
		if r["id"] == id:
			return r
	return {}

static func route_ids() -> Array:
	return ROUTES.map(func(r): return r["id"])

## Routes that need `subject` as one of their keys.
static func routes_with(subject_id: StringName) -> Array:
	return ROUTES.filter(func(r): return subject_id in r["keys"])

static func explorer(id: String) -> Dictionary:
	for e in EXPLORERS:
		if e["id"] == id:
			return e
	return {}

static func npc_actor(id: String) -> Dictionary:
	var e := explorer(id)
	return {"id": id, "name": e.get("name", "?"), "kind": "npc"}

static func world_actor() -> Dictionary:
	return {"id": "world", "name": "世界", "kind": "world"}

static func color_of(actor: Dictionary) -> Color:
	match str(actor.get("kind", "")):
		"player":
			return PLAYER_COLOR
		"npc":
			return explorer(str(actor.get("id", ""))).get("color", WORLD_COLOR)
	return WORLD_COLOR

## Discovery definitions by id ({id: DiscoveryDef}), read once from data/discoveries.
static func discovery_defs() -> Dictionary:
	if _disc_cache.is_empty():
		var dir := "res://data/discoveries"
		var files := DirAccess.get_files_at(dir)
		files.sort()
		for f in files:
			var n := f.trim_suffix(".remap")
			if n.ends_with(".tres"):
				var d: DiscoveryDef = load(dir + "/" + n)
				if d:
					_disc_cache[d.id] = d
	return _disc_cache

static func is_species(id: StringName) -> bool:
	return MonsterDB.BASE.has(id)

## Something that can be found: a discovery or a species.
static func is_findable(id: StringName) -> bool:
	return discovery_defs().has(id) or is_species(id)

static func name_of(id: StringName) -> String:
	var d = discovery_defs().get(id)
	if d:
		return d.display_name
	if MonsterDB.BASE.has(id):
		return MonsterDB.BASE[id]["name"]
	var r := route(id)
	if not r.is_empty():
		return r["name"]
	return String(id)

## The category of a subject or discovery: plant / terrain / ruin / creature.
static func kind_of(id: StringName) -> StringName:
	var d = discovery_defs().get(id)
	if d:
		return d.category
	if MonsterDB.BASE.has(id):
		return &"creature"
	return &""

static func is_landmark(id: StringName) -> bool:
	var d = discovery_defs().get(id)
	return d != null and d.placement in Discoverable.LANDMARKS

## Research seconds. `npc`: explorers take 3x; `lab`: the player with the lab takes 0.75x.
static func duration(id: StringName, npc := false, lab := false) -> float:
	var s := subject(id)
	if s.is_empty():
		return 0.0
	var t: float = s["time"] * TIME_SCALE
	if npc:
		t *= NPC_TIME_MULT
	elif lab:
		t *= LAB_TIME_MULT
	return t

static func day_of(t: float) -> int:
	return floori(t / DAY_LENGTH) + 1

## 8-way direction from `from` to `to` (north = -Z).
static func dir_between(from: Vector3, to: Vector3) -> StringName:
	var deg := rad_to_deg(atan2(to.x - from.x, -(to.z - from.z)))
	return DIRS[posmod(roundi(deg / 45.0), 8)]

static func band_for(dist: float) -> int:
	if dist < 150.0:
		return 0
	if dist < 300.0:
		return 1
	if dist < 450.0:
		return 2
	return 3

static func mmss(sec: float) -> String:
	var s := maxi(ceili(sec), 0)
	return "%d:%02d" % [s / 60, s % 60]

## "約12分" style for the explorers' slow research.
static func about_min(sec: float) -> String:
	return "約%d分" % maxi(1, roundi(sec / 60.0))
