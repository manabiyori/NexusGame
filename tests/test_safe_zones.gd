extends TestCase
## 4-3 魔物よけの整理：里・拠点・休憩所・標の石を一つの関数で集める。

func test_all_four_sources() -> void:
	var z := MonsterSpawner.all_zones(Vector3(100, 0, 0), 40.0, [[Vector3(300, 0, 0), 14.0]], [Vector3(500, 0, 0), Vector3(600, 0, 0)])
	assert_eq(z.size(), 5)
	assert_true(MonsterSpawner.in_safe_zone(TerrainGen.SPAWN_POS, z), "village")
	assert_true(MonsterSpawner.in_safe_zone(Vector3(139, 0, 0), z), "base 40 m")
	assert_true(MonsterSpawner.in_safe_zone(Vector3(313, 0, 0), z), "rest hut 14 m")
	assert_true(MonsterSpawner.in_safe_zone(Vector3(507, 0, 0), z), "marker 8 m")
	assert_true(not MonsterSpawner.in_safe_zone(Vector3(509, 0, 0), z))

func test_removing_one_keeps_the_others() -> void:
	var no_base := MonsterSpawner.all_zones(Vector3.INF, 40.0, [[Vector3(300, 0, 0), 14.0]], [Vector3(500, 0, 0)])
	assert_eq(no_base.size(), 3)
	assert_true(MonsterSpawner.in_safe_zone(Vector3(300, 0, 0), no_base))
	assert_true(MonsterSpawner.in_safe_zone(Vector3(500, 0, 0), no_base))
	var no_marker := MonsterSpawner.all_zones(Vector3(100, 0, 0), 32.0, [], [])
	assert_eq(no_marker.size(), 2)
	assert_true(MonsterSpawner.in_safe_zone(Vector3(120, 0, 0), no_marker))

func test_overlaps_do_not_add_up() -> void:
	var z := MonsterSpawner.all_zones(Vector3(500, 0, 0), 32.0, [], [Vector3(500, 0, 0)])
	assert_true(not MonsterSpawner.in_safe_zone(Vector3(533, 0, 0), z), "32 + 8 is not 40")

func test_devices_need_the_campfire() -> void:
	assert_eq(BaseDevices.use_block(&"pen_hut", false), "拠点の焚き火がない")
	assert_eq(BaseDevices.use_block(&"study_desk", false), "拠点の焚き火がない")
	assert_eq(BaseDevices.use_block(&"transfer_stone", false), "拠点の焚き火がない")
	assert_eq(BaseDevices.use_block(&"obs_tower", false), "")
	assert_eq(BaseDevices.use_block(&"pen_hut", true), "")
	assert_true(BuildSystem.device_reason(&"pen_hut", Vector3.ZERO, {"base": Vector3.INF}) != "", "and cannot be placed")
