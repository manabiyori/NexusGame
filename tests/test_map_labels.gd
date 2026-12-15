extends TestCase
## 地図の名前：近い印どうしの名前が重ならないように置く。

func _overlap(a: Rect2, b: Rect2) -> bool:
	return a.grow(-0.5).intersects(b.grow(-0.5))

func test_far_apart_keep_their_spot() -> void:
	var out := MapLabels.place([[Vector2(100, 100), Vector2(60, 18)], [Vector2(300, 300), Vector2(60, 18)]])
	assert_eq(out[0], Vector2(100, 100))
	assert_eq(out[1], Vector2(300, 300))

func test_close_names_do_not_overlap() -> void:
	var size := Vector2(90, 18)
	var items := [[Vector2(100, 100), size], [Vector2(103, 102), size], [Vector2(98, 104), size]]
	var out := MapLabels.place(items)
	var rects := []
	for i in out.size():
		assert_true(out[i] != null, "shown")
		rects.append(Rect2(out[i], size))
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			assert_true(not _overlap(rects[i], rects[j]), "%d / %d overlap" % [i, j])
	assert_true(out[1].distance_to(items[1][0]) < 50.0, "stays near its mark")

func test_hidden_when_no_room() -> void:
	var size := Vector2(90, 18)
	var items := []
	for i in 30:
		items.append([Vector2(100, 100), size])
	var out := MapLabels.place(items)
	assert_true(out.has(null), "some are left out instead of piling up")
	assert_eq(out[0], Vector2(100, 100), "the first keeps its place")

func test_names_avoid_icons() -> void:
	var size := Vector2(40, 18)
	var icon := Rect2(Vector2(110, 100), Vector2(16, 16))
	var out := MapLabels.place([[Vector2(100, 100), size]], [icon])
	assert_true(out[0] != null)
	assert_true(not Rect2(out[0], size).intersects(icon), "moved off the icon")
