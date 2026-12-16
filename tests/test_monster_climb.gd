extends TestCase
## Monsters and guardians do not walk up walls or cliffs steeper than they may stand on.

## A 70° face (too steep: floor_max_angle is 55°) facing −x, the monster walking +x into it.
func _steep_n() -> Vector3:
	return Vector3(-sin(deg_to_rad(70.0)), cos(deg_to_rad(70.0)), 0).normalized()

## What move_and_slide does to a velocity against a face: slides it along the face.
func _slide(v: Vector3, n: Vector3) -> Vector3:
	var into := v.dot(n)
	return v - n * into if into < 0.0 else v

func test_sliding_into_a_steep_face_would_climb_without_the_guard() -> void:
	var v := Vector3(4.0, -0.3, 0)
	assert_true(_slide(v, _steep_n()).y > 0.0, "the bug: a slide along a steep face goes up")

func test_walking_into_a_steep_wall_does_not_raise_height() -> void:
	var n := _steep_n()
	var y := 0.0
	var v := Vector3.ZERO
	for i in 120: # 2 s of walking into the wall, off the floor (as on a cliff foot)
		v.x = lerpf(v.x, 4.0, 8.0 / 60.0)
		v.y -= Monster.GRAVITY / 60.0
		v = Monster.no_climb(v, false, true, n)
		var moved := _slide(v, n)
		var y_after := y + moved.y / 60.0
		y = Monster.keep_height(y, y_after, v.y, false, false)
		assert_true(y <= 0.0 + 1e-5, "frame %d: height %f" % [i, y])
		v = moved

func test_guard_keeps_walking_on_floor_and_falling() -> void:
	var v := Vector3(3, 0, 1)
	assert_eq(Monster.no_climb(v, true, true, _steep_n()), v, "on the floor nothing changes")
	assert_eq(Monster.no_climb(v, false, false, Vector3.ZERO), v, "not at a wall nothing changes")
	var away := Monster.no_climb(Vector3(-3, 0, 0), false, true, _steep_n())
	assert_near(away.x, -3.0, 1e-5, "walking away from the wall is kept")
	assert_near(Monster.keep_height(0.0, 0.4, 0.0, true, true), 0.4, 1e-5, "walking up a gentle slope")
	assert_near(Monster.keep_height(0.0, 0.4, 2.0, false, false), 0.4, 1e-5, "rising on purpose")
	assert_near(Monster.keep_height(0.0, -0.4, -2.0, false, false), -0.4, 1e-5, "falling")
	assert_near(Monster.keep_height(0.0, 0.3, 0.0, true, false), 0.0, 1e-5, "left the floor going up a face")

func test_monsters_stop_at_slopes_the_hero_can_still_climb() -> void:
	assert_true(Monster.MAX_SLOPE_DEG <= 50.0, "cliffs stay a refuge")
	assert_true(Monster.MAX_SLOPE_DEG >= 47.0, "a 44° rise (its triangles a little steeper) is still walked up when chasing")
	assert_true(Player.MAX_CLIMB_DEG - Monster.MAX_SLOPE_DEG >= 10.0, "steep faces are a refuge")
