class_name BaseData
extends RefCounted
## Numbers and tables for the base (4-3): keeping creatures, the research desk, the observation
## tower and the transfer stones. The rules that need no world (tests read them) are here too.
## All names and texts are original.

const DAY := 1200.0 ## s of play: one in-game day (DayCycle.DAY_LENGTH)

# --- keeping creatures --------------------------------------------------------------
const PENS_MAX := 3
const BOND_START := 10.0
const BOND_TAME_START := 25.0 ## 4-4: one used to people
const BOND_MEAL := 10.0
const BOND_HUNGRY := -8.0
const BOND_USED := 30.0 ## なれた
const BOND_BEST := 70.0 ## なかよし
const PET_GAIN := 3.0
const PET_GAP := 30.0 ## s between pats of one creature
const PET_DAY_MAX := 15.0 ## bond from pats per creature per day
const FEED_MAX := 12
const STOCK_MAX := 10 ## gifts waiting in one pen
const MEAL_EVERY := 1200.0
const MEAL_RETRY := 60.0
const FIRST_MEAL := 8.0 ## s after taming: the first meal
const HUNGER_GRACE := MEAL_RETRY ## s after taming before an empty box costs bond
const MAKE_EVERY := 600.0
const MAKE_RARE := 400.0
const BEST_EXTRA := 0.30 ## なかよし: chance of one more, +0.10 per tier above 1
const BEST_EXTRA_BIG := 0.45 ## 4-4: a big one (or a 主)
const RARE_CHANCE := 0.06
const FOOD := &"moss_tuft"

# --- taming ---------------------------------------------------------------------------
const TAME_HP := 0.4 ## the monster's HP must be at most this share
const TAME_LOW_HP := 0.2 ## at most this: +0.20
const TAME_COST := 2 ## favourite food used per try
const TAME_TIME := 1.0
const TAME_MIN := 0.2
const TAME_MAX := 0.9
const FIRST_TAME_XP := 15.0
const FIRST_BEST_XP := 25.0
const OBSERVE_XP := 1.0
const OBSERVE_CAP := 30.0 ## per species
const PEN_VIEW := 60.0 ## m: pen creatures farther than this stop and hide

# --- the research desk ------------------------------------------------------------------
const RECIPES := [
	{"out": &"heal_herb", "n": 2, "in": {&"moss_tuft": 3}},
	{"out": &"forest_elixir", "n": 1, "in": {&"heal_herb": 3, &"glow_spore": 2}},
	{"out": &"return_feather", "n": 1, "in": {&"dusk_feather": 2, &"moss_tuft": 2}},
]
const CRAFT_XP := 1.0
const CRAFTS_PER_DAY := 10 ## crafts that give experience each day
const ANALYZE_RATE := 0.25 ## experience per item = sell price × this
const ANALYZE_PER_DAY := 30.0
const ANALYZE_ITEMS := [&"moss_tuft", &"thorn", &"glow_spore", &"dusk_feather", &"rock_shell", &"wisp_ember", &"moth_dust"]

# --- tower and transfer ---------------------------------------------------------------
const TOWER_REVEAL := 100.0 ## m of map cleared the first time a tower is climbed
const XFER_COOL := 20.0
const XFER_MONSTER := 12.0 ## no transfer with a live monster this close
const MARKER_SAFE := 8.0 ## the marker stone's ward
const MARKER_NAMES := ["A", "B", "C"]
const XFER_OFFSET := Vector3(1.2, 0, 1.2) ## 1.7m: inside the stones' ［E］ reach (BuildSystem.USE_REACH)

## What each species is like (shown with 生態の観察).
const NOTES := {
	&"mossling": "湿った木陰を好み、日が高いと丸くなって眠る。",
	&"thornback": "縄張りの見回りを欠かさない。背の棘は年ごとに生え変わる。",
	&"sporelamp": "夜になると胞子の灯りを高く揚げ、仲間に居場所を知らせる。",
	&"evemoth": "灯りに寄る夜の虫。胞子灯が多い土地に集まる。",
	&"duskwing": "暗がりを好み、決まった風の道ばかりを飛ぶ。",
	&"shellcrab": "岩の割れ目を行き来し、殻にその土地の色を写す。",
	&"wisp": "冷たい火のかたまり。人の少ない所へふらりと寄ってくる。",
}
const STAGE_NAMES := ["警戒", "なれた", "なかよし"]

static func species_name(sp: StringName) -> String:
	return MonsterDB.BASE[sp]["name"] if MonsterDB.BASE.has(sp) else ""

## A kept creature's name: its wild form's name when it had one (4-4: 「古苔玉」「苔の翁」).
static func creature_name(c: Dictionary) -> String:
	var t = c.get("traits", {})
	var form := StringName(str(t.get("form", "base"))) if t is Dictionary else &"base"
	var n := EcoData.form_name(c.get("sp", &""), form) if form != &"base" else ""
	return n if n != "" else species_name(c.get("sp", &""))

## A 主 is known at a glance (no need for 見分ける目).
static func is_nushi(c: Dictionary) -> bool:
	var t = c.get("traits", {})
	return t is Dictionary and t.get("nushi", false) == true

## The favourite food (and what it gives back): the species' own drop.
static func favorite(sp: StringName) -> StringName:
	return MonsterDB.BASE[sp]["drop"] if MonsterDB.BASE.has(sp) else &""

## 0 警戒 / 1 なれた / 2 なかよし
static func stage(bond: float) -> int:
	return 2 if bond >= BOND_BEST else (1 if bond >= BOND_USED else 0)

## Chance that calming works: 0.5, +0.10 / +0.20 for ★2 / ★3, −0.1 per tier above 1, +0.20 at
## HP 20% or less; kept within 0.2..0.9.
static func tame_chance(stars: int, tier: int, hp_ratio: float) -> float:
	var c := 0.5 + (0.20 if stars >= 3 else (0.10 if stars >= 2 else 0.0)) - 0.1 * (tier - 1)
	if hp_ratio <= TAME_LOW_HP:
		c += 0.20
	return clampf(c, TAME_MIN, TAME_MAX)

## Why calming cannot be tried ("" = it can). ctx: {"boss", "hp_ratio", "have" (favourite food
## carried), "free" (empty places in the pens), "sp"}.
static func tame_block(ctx: Dictionary) -> String:
	if ctx.get("boss", false):
		return "主はなだめられない"
	if float(ctx.get("hp_ratio", 1.0)) > TAME_HP:
		return "もう少し弱らせよう"
	if int(ctx.get("have", 0)) < TAME_COST:
		return "好物が足りない（%s×%d）" % [ItemDB.get_item(favorite(ctx.get("sp", &"mossling"))).name, TAME_COST]
	if int(ctx.get("free", 0)) <= 0:
		return "飼育小屋に空きがない"
	return ""

## Why a transfer cannot happen now ("" = it can). ctx: {"in_dungeon", "in_realm", "monster_near", "cool", "busy"}.
static func transfer_block(ctx: Dictionary) -> String:
	if ctx.get("busy", false):
		return "いまは使えない"
	if ctx.get("in_realm", false): # 4-5: no stones lead into or out of a far realm
		return "この地では転送石の声が届かない"
	if ctx.get("in_dungeon", false):
		return "ダンジョンの中では使えない"
	if ctx.get("monster_near", false):
		return "魔物が近い。離れてから"
	var cool := float(ctx.get("cool", 0.0))
	if cool > 0.0:
		return "まだ使えない（あと %d 秒）" % ceili(cool)
	return ""

## The first free marker letter ("" when all are used).
static func marker_letter(used: Array) -> String:
	for n in MARKER_NAMES:
		if not n in used:
			return n
	return ""

static func mmss(sec: float) -> String:
	var s := maxi(ceili(sec), 0)
	return "%d分%02d秒" % [s / 60, s % 60] if s >= 60 else "%d秒" % s
