class_name MonsterSpec
extends RefCounted
## Numbers for one monster species at one strength tier.

var id: StringName
var name := ""
var tier := 1
var hp := 1
var attack := 1
var defense := 0
var xp := 1
var coins := Vector2i(1, 1)
var drop: StringName
var drop_chance := 0.5
var speed := 3.0
var notice := 14.0 ## m, starts chasing inside this
var leash := 32.0 ## m from home, gives up beyond this
var attack_range := 1.8
var windup := 0.6 ## s telegraph before the hit lands
var recover := 0.9 ## s after a hit
var ranged := false
var charge := false ## lunges forward during the windup
var swim := false ## 4-7: moves in 3D in water, no gravity
var tameable := true ## false for realm species (no PenData)
var shot_color := Color(0.4, 1.0, 0.85) ## colour of a ranged shot
# --- the ecosystem (4-4; EcoRules.apply fills these; dungeon monsters keep the defaults) ---
var scale := 1.0 ## body size (looks and hit size)
var vv := 0.0 ## build after the ring cap: − small, + big
var m := 0.0 ## used to people
var region := -1 ## the camp's region (-1: not from the ecosystem)
var nushi := false ## a region's 主
var form: StringName = &"base" ## base / small / big / tame / nushi
var prefix := "" ## 「大・なれ・」
