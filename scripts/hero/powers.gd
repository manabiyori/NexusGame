class_name Powers
extends RefCounted
## Powers granted by dungeon bosses. Kept for good; saved with the hero.

const NAMES := {
	&"root_climb": "根渡り",
	&"wind_ride": "風乗り",
	&"water_breath": "水息",
	&"crystal_guard": "晶護",
	&"cloud_step": "雲踏み",
}
const DESCS := {
	&"root_climb": "急な崖や岩壁をよじ登れる（スタミナを使う）。",
	&"wind_ride": "空中でもう一度跳べる。跳んだまま跳ぶボタンを押し続けると滑空する。",
	&"water_breath": "泳いでもスタミナが減らない。［前転］で水に潜り、［跳ぶ］で浮かぶ。",
	&"crystal_guard": "［F］で結晶の盾を張り、少しの間どんな攻撃も受け付けない。",
	&"cloud_step": "落ちていても、空中でもう一度だけ雲を踏んで跳べる（地面に降りるまで一回）。浮遊大陸では、雲の足場の上を少しの間だけ歩ける。",
}
## The four powers of the four big dungeons on the map (the story and 風守の装束 count these).
## 雲踏み (the sky dungeon) is a fifth power of its own.
const CORE := [&"root_climb", &"wind_ride", &"water_breath", &"crystal_guard"]

signal changed

var owned := {}

func has(id: StringName) -> bool:
	return owned.has(id)

func grant(id: StringName) -> void:
	if NAMES.has(id) and not owned.has(id):
		owned[id] = true
		changed.emit()

func count() -> int:
	return CORE.filter(func(id): return owned.has(id)).size()

func to_dict() -> Dictionary:
	var d := {}
	for id in owned:
		d[String(id)] = true
	return d

func from_dict(d: Dictionary) -> void:
	owned.clear()
	for k in d:
		if NAMES.has(StringName(k)) and d[k] == true:
			owned[StringName(k)] = true
	changed.emit()

static func has_power(p: Player, id: StringName) -> bool:
	return p != null and p.combat != null and p.combat.powers.has(id)
