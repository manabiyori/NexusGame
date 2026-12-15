class_name Story
extends RefCounted
## The thread through the game: the elder of 風見の里 asks the hero to win back the four
## powers so the wind pillar turns again. Also tracks the beginner hints. Saved with the hero.

## Beginner hints, in order. Each ends when the world reports its id done.
const TUTORIAL := [
	{"id": &"move", "text": "［W A S D］で歩く　［Shift］で走る　マウスで見回す"},
	{"id": &"jump", "text": "［Space］で跳ぶ"},
	{"id": &"attack", "text": "［左クリック］で剣を振る　［右クリック］で前転してかわす"},
	{"id": &"elder", "text": "広場の風見の柱のそばにいる長老に［E］で話しかけよう"},
	{"id": &"menus", "text": "［M］地図　［Tab］手帳　［I］持ち物　［K］スキル　［J］旅の目的　［L］学問"},
	{"id": &"dungeon", "text": "地図の印を目指して、ダンジョンの入口を探そう"},
]
## The big dungeons in the order the elder suggests, with the power each guardian holds.
const ORDER := [[&"big_forest", &"root_climb"], [&"big_meadow", &"wind_ride"],
	[&"big_river", &"water_breath"], [&"big_highland", &"crystal_guard"]]

var intro_seen := false
var talked_elder := false
var finale_seen := false
var horse_given := false ## the elder's horse, given after the first guardian falls
var tutorial_step := 0
var hints_on := true

func tutorial_active() -> bool:
	return tutorial_step < TUTORIAL.size()

func hint() -> String:
	if not hints_on or not tutorial_active():
		return ""
	return TUTORIAL[tutorial_step]["text"]

## Marks a hint done; only the current one advances (they are a sequence).
func complete_step(id: StringName) -> bool:
	if tutorial_active() and TUTORIAL[tutorial_step]["id"] == id:
		tutorial_step += 1
		return true
	return false

func current_step() -> StringName:
	return TUTORIAL[tutorial_step]["id"] if tutorial_active() else &""

## The elder has a horse waiting: after the first guardian, once.
func horse_ready(powers: int) -> bool:
	return talked_elder and powers >= 1 and not horse_given

## One line for the HUD. `realms_left`: far realms whose guardian still stands (4-5).
func objective(powers: int, realms_left := 0) -> String:
	if not talked_elder:
		return "風見の里の長老に話を聞く"
	if horse_ready(powers) and powers < 4:
		return "里へ戻り、長老に報告する"
	if powers < 4:
		return "大ダンジョンの主を倒し、力を集める（%d/4）" % powers
	if not finale_seen:
		return "四つの力を長老に見せる"
	if realms_left > 0:
		return "ほかの地を旅しよう（残り %d）" % realms_left
	return "自由に島を旅しよう"

## The next big dungeon to aim for, or &"" when all four powers are held.
static func next_site(owned: Dictionary) -> StringName:
	for o in ORDER:
		if not owned.has(o[1]):
			return o[0]
	return &""

func to_dict() -> Dictionary:
	return {"intro": intro_seen, "elder": talked_elder, "finale": finale_seen, "step": tutorial_step, "hints": hints_on, "horse": horse_given}

## `legacy`: a save from before the story existed — show the story, skip the beginner hints.
func from_dict(d: Dictionary, legacy: bool) -> void:
	intro_seen = bool(d.get("intro", false))
	talked_elder = bool(d.get("elder", false))
	finale_seen = bool(d.get("finale", false))
	horse_given = bool(d.get("horse", false))
	hints_on = bool(d.get("hints", true))
	tutorial_step = clampi(int(d.get("step", TUTORIAL.size() if legacy else 0)), 0, TUTORIAL.size())
