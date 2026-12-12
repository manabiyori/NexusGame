class_name InteractHub
extends Node
## Picks the nearest Interactable in range, shows "［E］ <action>", and runs it on E.
## Discoveries ("調べる") keep priority when one is in range.

var player: Player
var discoveries: DiscoveryWorld
var _prompt: CanvasLayer
var current: Interactable

func setup(p: Player, d: DiscoveryWorld) -> void:
	player = p
	discoveries = d
	_prompt = load("res://scenes/ui/interact_prompt.tscn").instantiate()
	add_child(_prompt)

static func pick(pos: Vector3, items: Array) -> Interactable:
	var best: Interactable = null
	var best_d := INF
	for it in items:
		var d := Vector2(pos.x - it.global_position.x, pos.z - it.global_position.z).length()
		if d <= it.radius and d < best_d and absf(pos.y - it.global_position.y) < 3.0:
			best = it
			best_d = d
	return best

func _physics_process(_delta: float) -> void:
	if player == null:
		return
	var blocked: bool = not player.input_enabled or UiState.any_open() or player.combat.stats.is_dead() \
			or (discoveries and discoveries._target != null)
	current = null if blocked else pick(player.global_position, get_tree().get_nodes_in_group("interactable"))
	if current:
		_prompt.show_text(current.action)
		if Input.is_action_just_pressed("interact"):
			current.on_use.call()
	else:
		_prompt.visible = false
