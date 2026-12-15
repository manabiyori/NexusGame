class_name RealmData
extends RefCounted
## The three far realms (4-5〜4-7): where each one is built (far outside the map, like the
## dungeons), names, colours, strength and which ones can be played now. Pure data.

const KINDS := [&"sky", &"deep", &"city"]
## Built here in the same scene (past the camera's far plane from the map). Only the deep realm is
## raised (its floor stays above PlayerSafety.KILL_HEIGHT).
const ORIGIN := {&"sky": Vector3(0, 0, 3000), &"deep": Vector3(0, 150, 4000), &"city": Vector3(0, 0, 5000)}
## Realms that have an entrance in this version (4-6 adds city, 4-7 deep).
const ENABLED := [&"sky", &"city"]
const SITE_IDS := {&"sky": &"realm_sky", &"deep": &"realm_deep", &"city": &"realm_city"}
const NAMES := {&"sky": "浮遊大陸", &"deep": "深海領域", &"city": "忘却都市"}
const GATE_NAMES := {&"sky": "風の環", &"deep": "水底の渦", &"city": "名のない門"}
const NEEDS := {&"sky": &"wind_ride", &"deep": &"water_breath", &"city": &""}
const MARK_NAMES := {&"sky": "空の灯", &"deep": "水底の記憶", &"city": "都の名"}
const MAP_COLORS := {&"sky": Color(0.7, 0.9, 1.0), &"deep": Color(0.4, 0.9, 0.9), &"city": Color(0.8, 0.75, 0.95)}
## Strength of each part (QA tunes these in one place).
const TIER_SKY := {&"A": 4, &"B": 5, &"C": 5, &"M": 5}
## 忘却都市: the plaza and the four quarters, and the hall of the pillar under the plaza.
const TIER_CITY := {&"quarter": 6, &"hall": 7}
## 忘却都市: an arrow of light from a turret (6-3), blocked by 晶護 and a roll.
const TRAP_ATTACK := 36
## 忘却都市: below this (relative y) the hero has fallen into 忘却の淵.
const CITY_FALL_Y := -25.0
## Falling off an island: below origin.y − FALL_DEPTH → back to the last ground, HP − FALL_HP.
const FALL_DEPTH := 40.0
const FALL_HP := 0.08
const MAX_ALIVE := 14 ## monsters alive at once in a realm
const SPAWN_NEAR := 90.0
const DESPAWN_FAR := 140.0
const HIDE_FAR := 250.0 ## islands farther than this are hidden and stopped
const SHRINE_COOL := 60.0 ## s between rests at a shrine
const SHRINE_SAFE := 14.0 ## no monster within this of a shrine

## First time inside: banner title and line (Appendix B-2).
const ENTER_BANNER := {
	&"sky": ["浮遊大陸", "［Space］二回で高く跳び、押し続けて滑空する\n上昇気流に入ると、高く昇れる"],
	&"deep": ["深海領域", "［Space］で上昇　［前転］で下降\n息のゲージが減ったら、泡の柱へ"],
	&"city": ["忘却都市", "碑に近づいて［E］で読むと、忘れられた道が思い出される"],
}

static func kind_of(site_id: StringName) -> StringName:
	for k in SITE_IDS:
		if SITE_IDS[k] == site_id:
			return k
	return &""

static func origin(kind: StringName) -> Vector3:
	return ORIGIN.get(kind, Vector3.ZERO)
