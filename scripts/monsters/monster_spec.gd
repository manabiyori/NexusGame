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
