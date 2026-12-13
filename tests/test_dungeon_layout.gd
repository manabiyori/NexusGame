extends TestCase

func _bfs(fl: Dictionary) -> Dictionary:
	var rooms: Array = fl["rooms"]
	var depth := {0: 0}
	var q := [0]
	while not q.is_empty():
		var a: int = q.pop_front()
		for l in fl["links"]:
			var b := -1
			if l.x == a: b = l.y
			elif l.y == a: b = l.x
			if b >= 0 and not depth.has(b):
				depth[b] = depth[a] + 1
				q.append(b)
	return depth

func test_small_dungeon_shape() -> void:
	var d := DungeonLayout.generate(7, 6, 1)
	assert_eq(d.floors.size(), 1)
	var fl: Dictionary = d.floors[0]
	assert_eq(fl["rooms"].size(), 6)
	assert_eq(fl["rooms"][0]["kind"], &"start")
	var depth := _bfs(fl)
	assert_eq(depth.size(), 6, "every room reachable")
	var goal := d.find(0, &"goal")
	assert_true(goal > 0)
	for i in depth:
		assert_true(depth[i] <= depth[goal], "goal is the farthest room")

func test_links_join_neighbouring_cells_and_cells_are_unique() -> void:
	var d := DungeonLayout.generate(99, 9, 3)
	for fl in d.floors:
		var seen := {}
		for r in fl["rooms"]:
			assert_true(not seen.has(r["cell"]), "unique cell")
			seen[r["cell"]] = true
		for l in fl["links"]:
			var a: Vector2i = fl["rooms"][l.x]["cell"]
			var b: Vector2i = fl["rooms"][l.y]["cell"]
			assert_eq(absi(a.x - b.x) + absi(a.y - b.y), 1)

func test_floors_chain_by_stairs() -> void:
	var d := DungeonLayout.generate(3, 8, 3)
	assert_eq(d.floors.size(), 3)
	assert_true(d.find(0, &"stairs") > 0)
	assert_true(d.find(1, &"stairs") > 0)
	assert_eq(d.find(2, &"stairs"), -1)
	assert_eq(d.floors[1]["rooms"][0]["kind"], &"entry")
	assert_true(d.find(2, &"goal") > 0)
	assert_eq(d.find(0, &"goal"), -1)

func test_treasure_room_when_big_enough() -> void:
	var d := DungeonLayout.generate(5, 7, 1)
	assert_true(d.find(0, &"treasure") > 0)

func test_deterministic() -> void:
	var a := DungeonLayout.generate(42, 8, 2)
	var b := DungeonLayout.generate(42, 8, 2)
	assert_eq(str(a.floors), str(b.floors))
	var c := DungeonLayout.generate(43, 8, 2)
	assert_true(str(a.floors) != str(c.floors))
