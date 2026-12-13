class_name HeroLook
extends RefCounted
## What the player chose at character creation. Saved in Discovery.extra["look"].

const SEXES: Array[StringName] = [&"male", &"female"]
const HAIR := {
	&"male": ["Hair_SimpleParted", "Hair_Buzzed", "Hair_Long"],
	&"female": ["Hair_Long", "Hair_Buns", "Hair_SimpleParted"],
}
const HAIR_COLORS: Array[Color] = [
	Color(0.32, 0.20, 0.12), # 栗色
	Color(0.08, 0.07, 0.07), # 黒
	Color(0.85, 0.68, 0.38), # 金
	Color(0.78, 0.80, 0.84), # 銀
	Color(0.55, 0.17, 0.10), # 赤
]
const HAIR_COLOR_NAMES := ["栗色", "黒", "金", "銀", "赤"]

var sex: StringName = &"male"
var hair := 0
var hair_color := 0

static func hair_options(s: StringName) -> Array:
	return HAIR.get(s, HAIR[&"male"])

func hair_file() -> String:
	return "res://assets/characters/hero/hair/%s.gltf" % hair_options(sex)[hair]

func to_dict() -> Dictionary:
	return {"sex": String(sex), "hair": hair, "hair_color": hair_color}

func from_dict(d: Dictionary) -> void:
	var s := StringName(str(d.get("sex", "male")))
	sex = s if s in SEXES else &"male"
	var h = d.get("hair", 0)
	hair = int(h) if (h is int or h is float) and int(h) >= 0 and int(h) < hair_options(sex).size() else 0
	var c = d.get("hair_color", 0)
	hair_color = int(c) if (c is int or c is float) and int(c) >= 0 and int(c) < HAIR_COLORS.size() else 0
