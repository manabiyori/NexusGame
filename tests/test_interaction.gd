extends TestCase

var svc: LocalDiscoveryService
var nodes: Array = []

func before_each() -> void:
	svc = LocalDiscoveryService.new("user://test_interaction.json")
	nodes = []

func after_each() -> void:
	for n in nodes:
		n.free()
	svc.free()

func _d(id_index: int, pos: Vector3, radius := 3.0) -> Discoverable:
	var d := Discoverable.new()
	d.def = svc.all_defs()[id_index]
	d.world_pos = pos
	d.radius = radius
	nodes.append(d)
	return d

func test_nearest_target_selected() -> void:
	var far := _d(5, Vector3(2, 0, 0))
	var near := _d(6, Vector3(0, 0, 1))
	assert_eq(InteractionPicker.pick(Vector3.ZERO, [far, near], svc), near)

func test_out_of_range_ignored() -> void:
	var a := _d(5, Vector3(4, 0, 0))
	assert_eq(InteractionPicker.pick(Vector3.ZERO, [a], svc), null)

func test_already_discovered_skipped() -> void:
	var near := _d(5, Vector3(1, 0, 0))
	var far := _d(6, Vector3(2.5, 0, 0))
	svc.register(near.def.id)
	assert_eq(InteractionPicker.pick(Vector3.ZERO, [near, far], svc), far)

func test_landmark_radius_larger() -> void:
	var lm := _d(0, Vector3(10, 0, 0), 12.0)
	assert_eq(InteractionPicker.pick(Vector3.ZERO, [lm], svc), lm)
