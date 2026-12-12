extends TestCase

const PATH := "user://test_save.json"

var svc: LocalDiscoveryService
var emitted: Array = []

func before_each() -> void:
	_cleanup()
	svc = LocalDiscoveryService.new(PATH)
	emitted = []
	svc.discovered.connect(func(d): emitted.append(d))

func after_each() -> void:
	if is_instance_valid(svc):
		svc.free()
	_cleanup()

func _cleanup() -> void:
	for p in [PATH, PATH + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

func _first_id() -> StringName:
	return svc.all_defs()[0].id

func test_register_new_returns_true_and_emits() -> void:
	var id := _first_id()
	assert_true(svc.register(id))
	assert_eq(emitted.size(), 1)
	assert_eq(emitted[0].id, id)
	assert_true(svc.is_discovered(id))

func test_register_twice_counts_once() -> void:
	var id := _first_id()
	svc.register(id)
	assert_true(not svc.register(id), "second register returns false")
	assert_eq(svc.count(), 1)
	assert_eq(emitted.size(), 1)

func test_unknown_id_rejected() -> void:
	assert_true(not svc.register(&"no_such_thing"))
	assert_eq(svc.count(), 0)

func test_persistence_roundtrip() -> void:
	var id := _first_id()
	svc.register(id)
	svc.extra["map"] = "abc"
	svc.save_state()
	var b := LocalDiscoveryService.new(PATH)
	b.load_state()
	assert_true(b.is_discovered(id))
	assert_eq(b.count(), 1)
	assert_eq(b.extra.get("map"), "abc")
	assert_eq(b.discovered_ids(), [id] as Array[StringName])
	b.free()

func test_corrupt_save_starts_fresh() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("{ this is not json")
	f.close()
	svc.load_state()
	assert_eq(svc.count(), 0)
	assert_true(FileAccess.file_exists(PATH + ".bak"), "corrupt file backed up")

func test_missing_save_starts_fresh() -> void:
	svc.load_state()
	assert_eq(svc.count(), 0)
	assert_eq(svc.total(), 30)
