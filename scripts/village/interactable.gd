class_name Interactable
extends Node3D
## Something the player can use with "E" (talk to a shopkeeper, open a chest...).
## The world's InteractHub shows the prompt for the nearest one in range.

var action := "話す"
var radius := 2.6
var on_use: Callable

static func make(p_action: String, p_radius: float, cb: Callable) -> Interactable:
	var i := Interactable.new()
	i.action = p_action
	i.radius = p_radius
	i.on_use = cb
	return i

func _ready() -> void:
	add_to_group("interactable")
