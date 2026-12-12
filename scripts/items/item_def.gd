class_name ItemDef
extends RefCounted
## One kind of item. kind: weapon, armor, consumable, material.

var id: StringName
var name := ""
var kind: StringName
var desc := ""
var price := 0 ## shop price (0 = not sold)
var sell := 0 ## what a shop pays
var attack := 0
var defense := 0
var heal := 0
var effect: StringName = &"" ## consumable special effect, e.g. &"return"
